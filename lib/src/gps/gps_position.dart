import 'package:flutter/foundation.dart' show immutable;

import '../geo/geo_lat_lng.dart';

/// One location fix from the device: where it is, how precise the reading
/// is and, when available, altitude, heading and speed.
///
/// Optional values are `null` when the platform did not provide them, for
/// example heading while standing still or speed in most desktop browsers.
@immutable
final class GpsPosition {
  /// Creates a position fix.
  const GpsPosition({
    required this.coordinate,
    required this.accuracyMeters,
    required this.timestamp,
    this.altitudeMeters,
    this.altitudeAccuracyMeters,
    this.headingDegrees,
    this.headingAccuracyDegrees,
    this.speedMetersPerSecond,
    this.speedAccuracyMetersPerSecond,
    this.isMocked = false,
  });

  /// Where the device is.
  final GeoLatLng coordinate;

  /// Radius in meters around [coordinate] where the device is with about
  /// 68 % confidence.
  final double accuracyMeters;

  /// When the fix was taken, in UTC.
  final DateTime timestamp;

  /// Altitude in meters, or `null` when unknown.
  final double? altitudeMeters;

  /// Accuracy of [altitudeMeters] in meters, or `null` when unknown.
  final double? altitudeAccuracyMeters;

  /// Direction of travel in degrees `[0, 360)` clockwise from north, or
  /// `null` when unknown (usually while not moving). This is the course, not
  /// the compass direction the device is facing.
  final double? headingDegrees;

  /// Accuracy of [headingDegrees] in degrees, or `null` when unknown.
  final double? headingAccuracyDegrees;

  /// Ground speed in meters per second, or `null` when unknown.
  final double? speedMetersPerSecond;

  /// Accuracy of [speedMetersPerSecond], or `null` when unknown.
  final double? speedAccuracyMetersPerSecond;

  /// Whether the platform reports the fix as simulated (mock location app,
  /// emulator or Xcode simulation). Always `false` on the web.
  final bool isMocked;

  /// Shortcut for `coordinate.latitude`.
  double get latitude => coordinate.latitude;

  /// Shortcut for `coordinate.longitude`.
  double get longitude => coordinate.longitude;

  @override
  bool operator ==(Object other) =>
      other is GpsPosition &&
      other.coordinate == coordinate &&
      other.accuracyMeters == accuracyMeters &&
      other.timestamp == timestamp &&
      other.altitudeMeters == altitudeMeters &&
      other.altitudeAccuracyMeters == altitudeAccuracyMeters &&
      other.headingDegrees == headingDegrees &&
      other.headingAccuracyDegrees == headingAccuracyDegrees &&
      other.speedMetersPerSecond == speedMetersPerSecond &&
      other.speedAccuracyMetersPerSecond == speedAccuracyMetersPerSecond &&
      other.isMocked == isMocked;

  @override
  int get hashCode => Object.hash(
    coordinate,
    accuracyMeters,
    timestamp,
    altitudeMeters,
    altitudeAccuracyMeters,
    headingDegrees,
    headingAccuracyDegrees,
    speedMetersPerSecond,
    speedAccuracyMetersPerSecond,
    isMocked,
  );

  /// Deliberately omits the coordinate so positions do not leak into logs.
  @override
  String toString() =>
      'GpsPosition(accuracy: ${accuracyMeters}m, at: $timestamp'
      '${isMocked ? ', mocked' : ''})';
}
