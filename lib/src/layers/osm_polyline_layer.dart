import 'dart:async';

import 'package:flutter/widgets.dart';

import '../geo/geo_lat_lng.dart';
import '../map/events/osm_map_event.dart';
import '../map/osm_map_controller.dart';
import '../map/osm_map_scope.dart';
import 'osm_polyline.dart';
import 'osm_polyline_painter.dart';
import 'osm_shape_hit_tester.dart';
import 'osm_shape_projector.dart';

/// Map layer drawing [OsmPolyline]s, bottom to top.
///
/// ```dart
/// OsmPolylineLayer(
///   polylines: [OsmPolyline(points: route, width: 5)],
///   onTap: (polyline, position) => print(polyline.id),
/// )
/// ```
class OsmPolylineLayer extends StatefulWidget {
  /// Creates the layer.
  const OsmPolylineLayer({
    super.key,
    required this.polylines,
    this.onTap,
    this.hitTolerance = 12,
  });

  /// Lines to draw.
  final List<OsmPolyline> polylines;

  /// Called with the topmost line within [hitTolerance] pixels of a map tap.
  final void Function(OsmPolyline polyline, GeoLatLng position)? onTap;

  /// How close to a line (in logical pixels, beyond its half width and
  /// border) a tap still counts as hitting it.
  final double hitTolerance;

  @override
  State<OsmPolylineLayer> createState() => _OsmPolylineLayerState();
}

class _OsmPolylineLayerState extends State<OsmPolylineLayer> {
  OsmMapController? _controller;
  StreamSubscription<OsmMapEvent>? _events;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = OsmMapScope.of(context).controller;
    if (controller != _controller) {
      _controller = controller;
      unawaited(_events?.cancel());
      _events = controller.events.listen(_onEvent);
    }
  }

  @override
  void dispose() {
    unawaited(_events?.cancel());
    super.dispose();
  }

  void _onEvent(OsmMapEvent event) {
    final onTap = widget.onTap;
    final controller = _controller;
    if (onTap == null || controller == null || event is! OsmMapTapEvent) {
      return;
    }
    final camera = controller.camera;
    final size = controller.viewportSize;
    for (final polyline in widget.polylines.reversed) {
      // Not drawn, so not tappable.
      if (polyline.points.length < 2) continue;
      final points = OsmShapeProjector.toScreen(
        OsmShapeProjector.normalized(polyline.points),
        camera,
        size,
        simplify: false,
      );
      final reach =
          polyline.width / 2 + polyline.borderWidth + widget.hitTolerance;
      if (OsmShapeHitTester.distanceToPolyline(event.screenPosition, points) <=
          reach) {
        onTap(polyline, event.position);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: OsmPolylinePainter(
        controller: OsmMapScope.of(context).controller,
        polylines: widget.polylines,
      ),
    ),
  );
}
