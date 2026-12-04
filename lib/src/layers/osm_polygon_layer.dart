import 'dart:async';

import 'package:flutter/widgets.dart';

import '../geo/geo_lat_lng.dart';
import '../map/events/osm_map_event.dart';
import '../map/osm_map_controller.dart';
import '../map/osm_map_scope.dart';
import 'osm_polygon.dart';
import 'osm_polygon_painter.dart';
import 'osm_shape_hit_tester.dart';
import 'osm_shape_projector.dart';

/// Map layer drawing [OsmPolygon]s, bottom to top.
///
/// ```dart
/// OsmPolygonLayer(
///   polygons: [OsmPolygon(points: zone)],
///   onTap: (polygon, position) => print(polygon.id),
/// )
/// ```
class OsmPolygonLayer extends StatefulWidget {
  /// Creates the layer.
  const OsmPolygonLayer({super.key, required this.polygons, this.onTap});

  /// Areas to draw.
  final List<OsmPolygon> polygons;

  /// Called with the topmost area containing a map tap (taps in holes do
  /// not count).
  final void Function(OsmPolygon polygon, GeoLatLng position)? onTap;

  @override
  State<OsmPolygonLayer> createState() => _OsmPolygonLayerState();
}

class _OsmPolygonLayerState extends State<OsmPolygonLayer> {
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
    List<Offset> project(List<GeoLatLng> ring) => OsmShapeProjector.toScreen(
      OsmShapeProjector.normalized(ring),
      camera,
      size,
      simplify: false,
    );
    for (final polygon in widget.polygons.reversed) {
      if (polygon.points.length < 3) continue;
      final hit = OsmShapeHitTester.polygonContains(project(polygon.points), [
        for (final hole in polygon.holes) project(hole),
      ], event.screenPosition);
      if (hit) {
        onTap(polygon, event.position);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: OsmPolygonPainter(
        controller: OsmMapScope.of(context).controller,
        polygons: widget.polygons,
      ),
    ),
  );
}
