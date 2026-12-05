import 'package:flutter/rendering.dart';

import '../map/osm_map_camera.dart';
import '../map/osm_map_controller.dart';
import '../projection/geo_web_mercator_projection.dart';
import 'osm_circle.dart';

/// Paints the circles of an `OsmCircleLayer`. Repaints on camera changes
/// without rebuilding widgets; circles outside the screen are skipped.
final class OsmCirclePainter extends CustomPainter {
  /// Creates the painter.
  OsmCirclePainter({required this.controller, required this.circles})
    : super(repaint: controller);

  /// Source of the camera.
  final OsmMapController controller;

  /// Circles to draw, bottom to top.
  final List<OsmCircle> circles;

  /// Screen center and radius in pixels of [circle] for [camera].
  static (Offset, double) project(
    OsmCircle circle,
    OsmMapCamera camera,
    Size viewport,
  ) => (
    camera.toScreen(circle.center, viewport),
    circle.radiusMeters /
        GeoWebMercatorProjection.metersPerPixel(
          circle.center.latitude,
          camera.zoom,
        ),
  );

  @override
  void paint(Canvas canvas, Size size) {
    final camera = controller.camera;
    final visible = Offset.zero & size;
    for (final circle in circles) {
      final (center, radius) = project(circle, camera, size);
      if (!radius.isFinite || radius <= 0) continue;
      final bounds = Rect.fromCircle(
        center: center,
        radius: radius + circle.borderWidth,
      );
      if (!bounds.overlaps(visible)) continue;
      if (circle.fillColor.a > 0) {
        canvas.drawCircle(center, radius, Paint()..color = circle.fillColor);
      }
      final borderColor = circle.borderColor;
      if (borderColor != null && circle.borderWidth > 0) {
        canvas.drawCircle(
          center,
          radius,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = circle.borderWidth
            ..color = borderColor,
        );
      }
    }
  }

  /// Lets taps through to the layers below and the map.
  @override
  bool? hitTest(Offset position) => false;

  @override
  bool shouldRepaint(OsmCirclePainter oldDelegate) =>
      oldDelegate.controller != controller || oldDelegate.circles != circles;
}
