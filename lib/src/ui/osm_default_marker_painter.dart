import 'package:flutter/rendering.dart';

/// Draws a classic map pin: a round head with a point at the bottom
/// center, a white inner dot and a soft shadow.
final class OsmDefaultMarkerPainter extends CustomPainter {
  /// Creates the painter.
  const OsmDefaultMarkerPainter({required this.color});

  /// Pin color.
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    final radius = width * 0.34;
    final head = Offset(width / 2, radius + height * 0.04);
    final tip = Offset(width / 2, height);
    final pin = Path()
      ..moveTo(tip.dx, tip.dy)
      ..quadraticBezierTo(
        head.dx - radius * 0.9,
        head.dy + radius * 1.1,
        head.dx - radius,
        head.dy,
      )
      ..arcToPoint(
        Offset(head.dx + radius, head.dy),
        radius: Radius.circular(radius),
      )
      ..quadraticBezierTo(
        head.dx + radius * 0.9,
        head.dy + radius * 1.1,
        tip.dx,
        tip.dy,
      )
      ..close();
    canvas
      ..drawShadow(pin, const Color(0xFF000000), 2, false)
      ..drawPath(pin, Paint()..color = color)
      ..drawCircle(
        head,
        radius * 0.42,
        Paint()..color = const Color(0xFFFFFFFF),
      );
  }

  @override
  bool shouldRepaint(OsmDefaultMarkerPainter oldDelegate) =>
      oldDelegate.color != color;
}
