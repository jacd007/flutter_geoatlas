import 'dart:async';

import 'package:flutter/widgets.dart';

import '../geo/geo_lat_lng.dart';
import '../map/events/osm_map_event.dart';
import '../map/osm_map_controller.dart';
import '../map/osm_map_scope.dart';
import 'osm_circle.dart';
import 'osm_circle_painter.dart';

/// Map layer drawing [OsmCircle]s (radius in meters), bottom to top.
///
/// ```dart
/// OsmCircleLayer(
///   circles: [OsmCircle(center: shop, radiusMeters: 300, id: 'delivery')],
///   onTap: (circle, position) => print(circle.id),
/// )
/// ```
class OsmCircleLayer extends StatefulWidget {
  /// Creates the layer.
  const OsmCircleLayer({super.key, required this.circles, this.onTap});

  /// Circles to draw.
  final List<OsmCircle> circles;

  /// Called with the topmost circle containing a map tap.
  final void Function(OsmCircle circle, GeoLatLng position)? onTap;

  @override
  State<OsmCircleLayer> createState() => _OsmCircleLayerState();
}

class _OsmCircleLayerState extends State<OsmCircleLayer> {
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
    for (final circle in widget.circles.reversed) {
      final (center, radius) = OsmCirclePainter.project(circle, camera, size);
      if ((event.screenPosition - center).distance <=
          radius + circle.borderWidth / 2) {
        onTap(circle, event.position);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: OsmCirclePainter(
        controller: OsmMapScope.of(context).controller,
        circles: widget.circles,
      ),
    ),
  );
}
