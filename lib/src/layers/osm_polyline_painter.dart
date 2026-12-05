import 'dart:math' as math;

import 'package:flutter/rendering.dart';

import '../map/osm_map_controller.dart';
import 'osm_polyline.dart';
import 'osm_shape_projector.dart';

/// Paints the lines of an `OsmPolylineLayer`. Repaints on camera changes
/// without rebuilding widgets; lines outside the screen are skipped.
///
/// Dashed lines are dashed by hand, only along the segments near the
/// screen, keeping the dash phase continuous. The cost depends on what is
/// visible, not on the line length at the current zoom.
final class OsmPolylinePainter extends CustomPainter {
  /// Creates the painter.
  OsmPolylinePainter({required this.controller, required this.polylines})
    : super(repaint: controller);

  /// Source of the camera.
  final OsmMapController controller;

  /// Lines to draw, bottom to top.
  final List<OsmPolyline> polylines;

  @override
  void paint(Canvas canvas, Size size) {
    final camera = controller.camera;
    final visible = Offset.zero & size;
    for (final polyline in polylines) {
      if (polyline.points.length < 2) continue;
      final normalized = OsmShapeProjector.normalized(polyline.points);
      final normalizedBounds = OsmShapeProjector.normalizedBounds(
        polyline.points,
      );
      final outline = polyline.width / 2 + polyline.borderWidth;
      final bounds = OsmShapeProjector.screenBounds(
        normalizedBounds,
        camera,
        size,
      ).inflate(outline);
      if (!bounds.overlaps(visible)) continue;

      final points = OsmShapeProjector.toScreen(
        normalized,
        camera,
        size,
        bounds: normalizedBounds,
      );
      final dashes = polyline.dashPattern;
      final path = dashes != null && dashes.isNotEmpty
          ? _dashedPath(points, dashes, visible.inflate(outline + 1))
          : (Path()..addPolygon(points, false));

      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = polyline.strokeCap
        ..strokeJoin = polyline.strokeJoin
        ..isAntiAlias = true;
      final borderColor = polyline.borderColor;
      if (borderColor != null && polyline.borderWidth > 0) {
        canvas.drawPath(
          path,
          paint
            ..color = borderColor
            ..strokeWidth = polyline.width + polyline.borderWidth * 2,
        );
      }
      canvas.drawPath(
        path,
        paint
          ..color = polyline.color
          ..strokeWidth = polyline.width,
      );
    }
  }

  /// Dashes along [points], emitting only dashes on segments that touch
  /// [clip]. Off-screen segments still advance the pattern, so dashes do
  /// not crawl while panning.
  static Path _dashedPath(
    List<Offset> points,
    List<double> pattern,
    Rect clip,
  ) {
    final lengths = [for (final value in pattern) math.max(value, 0.5)];
    final period = lengths.fold<double>(0, (sum, value) => sum + value);
    final path = Path();
    var index = 0;
    var remaining = lengths[0];
    var drawing = true;
    // Moves the pattern forward by [distance] without drawing; whole
    // periods leave its state unchanged.
    void advance(double distance) {
      var skip = distance % period;
      while (skip > 0) {
        if (skip < remaining) {
          remaining -= skip;
          skip = 0;
        } else {
          skip -= remaining;
          index = (index + 1) % lengths.length;
          remaining = lengths[index];
          drawing = !drawing;
        }
      }
    }

    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1];
      final b = points[i];
      final segment = (b - a).distance;
      if (segment == 0) continue;
      // Dash only the part inside the clip: at high zoom one segment can be
      // millions of pixels long.
      final range = _clipRange(a, b, clip);
      if (range == null) {
        advance(segment);
        continue;
      }
      final from = range.$1 * segment;
      final to = range.$2 * segment;
      advance(from);
      final direction = (b - a) / segment;
      var position = from;
      while (position < to) {
        final step = math.min(remaining, to - position);
        if (drawing) {
          final start = a + direction * position;
          final end = a + direction * (position + step);
          path
            ..moveTo(start.dx, start.dy)
            ..lineTo(end.dx, end.dy);
        }
        position += step;
        remaining -= step;
        if (remaining <= 1e-9) {
          index = (index + 1) % lengths.length;
          remaining = lengths[index];
          drawing = !drawing;
        }
      }
      advance(segment - to);
    }
    return path;
  }

  /// Part of the segment from [a] to [b] inside [clip], as fractions
  /// `(from, to)` of its length, or `null` when it misses the clip
  /// (Liang-Barsky).
  static (double, double)? _clipRange(Offset a, Offset b, Rect clip) {
    final dx = b.dx - a.dx;
    final dy = b.dy - a.dy;
    var from = 0.0;
    var to = 1.0;
    for (final (p, q) in [
      (-dx, a.dx - clip.left),
      (dx, clip.right - a.dx),
      (-dy, a.dy - clip.top),
      (dy, clip.bottom - a.dy),
    ]) {
      if (p == 0) {
        if (q < 0) return null;
        continue;
      }
      final t = q / p;
      if (p < 0) {
        if (t > to) return null;
        if (t > from) from = t;
      } else {
        if (t < from) return null;
        if (t < to) to = t;
      }
    }
    return (from, to);
  }

  /// Lets taps through to the layers below and the map.
  @override
  bool? hitTest(Offset position) => false;

  @override
  bool shouldRepaint(OsmPolylinePainter oldDelegate) =>
      oldDelegate.controller != controller ||
      oldDelegate.polylines != polylines;
}
