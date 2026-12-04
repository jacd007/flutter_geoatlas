import 'package:flutter/foundation.dart' show immutable;

/// Which way the device is pointing, from its compass.
@immutable
final class GpsHeading {
  /// Creates a heading.
  const GpsHeading({
    required this.degrees,
    this.accuracyDegrees,
    this.isTrueNorth = false,
  });

  /// Direction the top of the device points to, in degrees `[0, 360)`
  /// clockwise from north.
  final double degrees;

  /// Possible error in degrees, or `null` when the platform does not say.
  final double? accuracyDegrees;

  /// Whether [degrees] is relative to geographic (true) north rather than
  /// magnetic north. True north needs a recent location fix.
  final bool isTrueNorth;

  @override
  bool operator ==(Object other) =>
      other is GpsHeading &&
      other.degrees == degrees &&
      other.accuracyDegrees == accuracyDegrees &&
      other.isTrueNorth == isTrueNorth;

  @override
  int get hashCode => Object.hash(degrees, accuracyDegrees, isTrueNorth);

  @override
  String toString() =>
      'GpsHeading(${degrees.toStringAsFixed(1)}°'
      '${isTrueNorth ? ' true' : ' magnetic'})';
}
