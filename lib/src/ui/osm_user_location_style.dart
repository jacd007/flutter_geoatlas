import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/painting.dart';

/// Look of the user position marker: a dot with a white border and shadow,
/// a translucent accuracy circle and a heading sector.
///
/// ```dart
/// OsmUserLocationLayer(
///   style: const OsmUserLocationStyle(
///     dotColor: Colors.deepPurple,
///     headingSectorRadius: 70,
///   ),
/// )
/// ```
@immutable
final class OsmUserLocationStyle {
  /// Creates a style. Colors left `null` derive from [dotColor].
  const OsmUserLocationStyle({
    this.dotColor = const Color(0xFF2196F3),
    this.dotRadius = 8,
    this.borderColor = const Color(0xFFFFFFFF),
    this.borderWidth = 3,
    this.showShadow = true,
    this.showAccuracyCircle = true,
    this.accuracyFillColor,
    this.accuracyBorderColor,
    this.showHeading = true,
    this.headingColor,
    this.headingSectorRadius = 56,
    this.headingSectorDegrees = 60,
  }) : assert(dotRadius > 0, 'dotRadius must be positive'),
       assert(headingSectorDegrees > 0 && headingSectorDegrees <= 360);

  /// Color of the center dot.
  final Color dotColor;

  /// Radius of the center dot in logical pixels, without the border.
  final double dotRadius;

  /// Color of the ring around the dot.
  final Color borderColor;

  /// Width of the ring around the dot.
  final double borderWidth;

  /// Whether to draw a soft shadow under the dot.
  final bool showShadow;

  /// Whether to draw the circle showing the position accuracy, scaled to
  /// its real size in meters.
  final bool showAccuracyCircle;

  /// Fill of the accuracy circle; defaults to [dotColor] at 15 % opacity.
  final Color? accuracyFillColor;

  /// Outline of the accuracy circle; defaults to [dotColor] at 35 % opacity.
  final Color? accuracyBorderColor;

  /// Whether to draw the heading sector when a heading is known.
  final bool showHeading;

  /// Color of the heading sector, fading out towards its edge; defaults to
  /// [dotColor].
  final Color? headingColor;

  /// Length of the heading sector in logical pixels.
  final double headingSectorRadius;

  /// Opening angle of the heading sector in degrees.
  final double headingSectorDegrees;

  /// [accuracyFillColor] or its default.
  Color get effectiveAccuracyFillColor =>
      accuracyFillColor ?? dotColor.withValues(alpha: 0.15);

  /// [accuracyBorderColor] or its default.
  Color get effectiveAccuracyBorderColor =>
      accuracyBorderColor ?? dotColor.withValues(alpha: 0.35);

  /// [headingColor] or its default.
  Color get effectiveHeadingColor => headingColor ?? dotColor;

  @override
  bool operator ==(Object other) =>
      other is OsmUserLocationStyle &&
      other.dotColor == dotColor &&
      other.dotRadius == dotRadius &&
      other.borderColor == borderColor &&
      other.borderWidth == borderWidth &&
      other.showShadow == showShadow &&
      other.showAccuracyCircle == showAccuracyCircle &&
      other.accuracyFillColor == accuracyFillColor &&
      other.accuracyBorderColor == accuracyBorderColor &&
      other.showHeading == showHeading &&
      other.headingColor == headingColor &&
      other.headingSectorRadius == headingSectorRadius &&
      other.headingSectorDegrees == headingSectorDegrees;

  @override
  int get hashCode => Object.hash(
    dotColor,
    dotRadius,
    borderColor,
    borderWidth,
    showShadow,
    showAccuracyCircle,
    accuracyFillColor,
    accuracyBorderColor,
    showHeading,
    headingColor,
    headingSectorRadius,
    headingSectorDegrees,
  );
}
