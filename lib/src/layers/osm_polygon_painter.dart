import 'package:flutter/rendering.dart';

import '../map/osm_map_controller.dart';
import 'osm_polygon.dart';
import 'osm_shape_projector.dart';

/// Paints the areas of an `OsmPolygonLayer`. Repaints on camera changes
/// without rebuilding widgets; areas outside the screen are skipped.
final class OsmPolygonPainter extends CustomPainter {
  /// Creates the painter.
  OsmPolygonPainter({required this.controller, required this.polygons})
    : super(repaint: controller);

  /// Source of the camera.
  final OsmMapController controller;

  /// Areas to draw, bottom to top.
  final List<OsmPolygon> polygons;

  @override
  void paint(Canvas canvas, Size size) {
    final camera = controller.camera;
    final visible = Offset.zero & size;
    for (final polygon in polygons) {
      if (polygon.points.length < 3) continue;
      final normalized = OsmShapeProjector.normalized(polygon.points);
      final normalizedBounds = OsmShapeProjector.normalizedBounds(
        polygon.points,
      );
      final bounds = OsmShapeProjector.screenBounds(
        normalizedBounds,
        camera,
        size,
      ).inflate(polygon.borderWidth);
      if (!bounds.overlaps(visible)) continue;

      final path = Path()
        ..fillType = PathFillType.evenOdd
        ..addPolygon(
          OsmShapeProjector.toScreen(
            normalized,
            camera,
            size,
            bounds: normalizedBounds,
          ),
          true,
        );
      for (final hole in polygon.holes) {
        if (hole.length < 3) continue;
        path.addPolygon(
          OsmShapeProjector.toScreen(
            OsmShapeProjector.normalized(hole),
            camera,
            size,
            bounds: OsmShapeProjector.normalizedBounds(hole),
          ),
          true,
        );
      }
      if (polygon.fillColor.a > 0) {
        canvas.drawPath(path, Paint()..color = polygon.fillColor);
      }
      final borderColor = polygon.borderColor;
      if (borderColor != null && polygon.borderWidth > 0) {
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = polygon.borderWidth
            ..strokeJoin = StrokeJoin.round
            ..color = borderColor,
        );
      }
    }
  }

  /// Lets taps through to the layers below and the map.
  @override
  bool? hitTest(Offset position) => false;

  @override
  bool shouldRepaint(OsmPolygonPainter oldDelegate) =>
      oldDelegate.controller != controller || oldDelegate.polygons != polygons;
}
