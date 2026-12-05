import 'dart:math' as math;

import 'package:flutter/foundation.dart' show Listenable, ValueListenable;
import 'package:flutter/rendering.dart';

import '../map/osm_map_controller.dart';
import '../projection/geo_web_mercator_projection.dart';
import 'osm_user_location_fix.dart';
import 'osm_user_location_style.dart';

/// Paints the user position: accuracy circle, heading sector and, unless a
/// custom widget replaces it, the dot.
final class OsmUserLocationPainter extends CustomPainter {
  /// Creates the painter.
  OsmUserLocationPainter({
    required this.controller,
    required this.fix,
    required this.style,
    required this.paintDot,
  }) : super(repaint: Listenable.merge([controller, fix]));

  /// Source of the camera.
  final OsmMapController controller;

  /// Current (animated) fix, or `null` before the first one.
  final ValueListenable<OsmUserLocationFix?> fix;

  /// Look.
  final OsmUserLocationStyle style;

  /// Whether to paint the dot (false when a custom widget is shown).
  final bool paintDot;

  @override
  void paint(Canvas canvas, Size size) {
    final current = fix.value;
    if (current == null) return;
    final camera = controller.camera;
    final center = camera.toScreen(current.coordinate, size);

    if (style.showAccuracyCircle && current.accuracyMeters > 0) {
      final radius =
          current.accuracyMeters /
          GeoWebMercatorProjection.metersPerPixel(
            current.coordinate.latitude,
            camera.zoom,
          );
      if (radius > style.dotRadius + style.borderWidth) {
        canvas
          ..drawCircle(
            center,
            radius,
            Paint()..color = style.effectiveAccuracyFillColor,
          )
          ..drawCircle(
            center,
            radius,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1
              ..color = style.effectiveAccuracyBorderColor,
          );
      }
    }

    final heading = current.headingDegrees;
    if (style.showHeading && heading != null) {
      final radius = style.headingSectorRadius;
      final sweep = style.headingSectorDegrees * math.pi / 180;
      // Compass 0° is north (up on an unrotated map); canvas angle 0 is
      // east (right). The sector turns with the map.
      final start =
          (heading + camera.rotation - 90) * math.pi / 180 - sweep / 2;
      final rect = Rect.fromCircle(center: center, radius: radius);
      final color = style.effectiveHeadingColor;
      canvas.drawArc(
        rect,
        start,
        sweep,
        true,
        Paint()
          ..shader = RadialGradient(
            colors: [color.withValues(alpha: 0.75), color.withValues(alpha: 0)],
          ).createShader(rect),
      );
    }

    if (!paintDot) return;
    final outer = style.dotRadius + style.borderWidth;
    if (style.showShadow) {
      canvas.drawCircle(
        center.translate(0, 1),
        outer,
        Paint()
          ..color = const Color(0x4D000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
      );
    }
    canvas
      ..drawCircle(center, outer, Paint()..color = style.borderColor)
      ..drawCircle(center, style.dotRadius, Paint()..color = style.dotColor);
  }

  /// Lets taps through to the layers below and the map.
  @override
  bool? hitTest(Offset position) => false;

  @override
  bool shouldRepaint(OsmUserLocationPainter oldDelegate) =>
      oldDelegate.controller != controller ||
      oldDelegate.fix != fix ||
      oldDelegate.style != style ||
      oldDelegate.paintDot != paintDot;
}
