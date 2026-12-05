import 'dart:math' as math;

import 'package:flutter/rendering.dart';

import 'osm_icon_shape.dart';

/// Draws an [OsmIconShape] on a 24-unit grid scaled to the canvas, with
/// round caps and a 2-unit stroke, the proportions of common icon sets.
final class OsmIconPainter extends CustomPainter {
  /// Creates the painter.
  const OsmIconPainter({required this.shape, required this.color});

  /// Shape to draw.
  final OsmIconShape shape;

  /// Stroke and fill color.
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = math.min(size.width, size.height) / 24;
    canvas
      ..save()
      ..translate((size.width - unit * 24) / 2, (size.height - unit * 24) / 2)
      ..scale(unit);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;
    const center = Offset(12, 12);
    switch (shape) {
      case OsmIconShape.plus:
        canvas
          ..drawLine(const Offset(5, 12), const Offset(19, 12), stroke)
          ..drawLine(const Offset(12, 5), const Offset(12, 19), stroke);
      case OsmIconShape.minus:
        canvas.drawLine(const Offset(5, 12), const Offset(19, 12), stroke);
      case OsmIconShape.locate || OsmIconShape.locateActive:
        canvas
          ..drawCircle(center, 7, stroke)
          ..drawLine(const Offset(12, 1.5), const Offset(12, 5), stroke)
          ..drawLine(const Offset(12, 19), const Offset(12, 22.5), stroke)
          ..drawLine(const Offset(1.5, 12), const Offset(5, 12), stroke)
          ..drawLine(const Offset(19, 12), const Offset(22.5, 12), stroke);
        if (shape == OsmIconShape.locateActive) {
          canvas.drawCircle(center, 3.5, Paint()..color = color);
        }
      case OsmIconShape.locateHeading:
        final arrow = Path()
          ..moveTo(12, 2.5)
          ..lineTo(19.5, 20.5)
          ..lineTo(12, 16.5)
          ..lineTo(4.5, 20.5)
          ..close();
        canvas.drawPath(
          arrow,
          Paint()
            ..color = color
            ..strokeJoin = StrokeJoin.round,
        );
      case OsmIconShape.compass:
        final north = Path()
          ..moveTo(12, 2)
          ..lineTo(16.5, 12)
          ..lineTo(7.5, 12)
          ..close();
        final south = Path()
          ..moveTo(12, 22)
          ..lineTo(16.5, 12)
          ..lineTo(7.5, 12)
          ..close();
        canvas
          ..drawPath(north, Paint()..color = color)
          ..drawPath(
            south,
            Paint()
              ..color = color
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5
              ..strokeJoin = StrokeJoin.round,
          );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(OsmIconPainter oldDelegate) =>
      oldDelegate.shape != shape || oldDelegate.color != color;
}
