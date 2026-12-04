import 'dart:math' as math;

import 'package:flutter/foundation.dart' show immutable;

/// A geographic coordinate in decimal degrees (WGS84).
///
/// Equivalent to `LatLng` in other map packages, but with a distinct name so
/// both can be imported in the same file while migrating.
///
/// ```dart
/// const madrid = GeoLatLng(40.4168, -3.7038);
/// ```
///
/// The default constructor asserts that [latitude] is in `[-90, 90]` and
/// [longitude] in `[-180, 180]`. Use [GeoLatLng.wrapped] to clamp and wrap
/// arbitrary input instead.
@immutable
final class GeoLatLng {
  /// Creates a coordinate from [latitude] and [longitude] in degrees.
  const GeoLatLng(this.latitude, this.longitude)
    : assert(
        latitude >= -90 && latitude <= 90,
        'latitude must be within [-90, 90]',
      ),
      assert(
        longitude >= -180 && longitude <= 180,
        'longitude must be within [-180, 180]',
      );

  /// Creates a coordinate from any finite values: [latitude] is clamped to
  /// `[-90, 90]` and [longitude] is wrapped into `[-180, 180]`.
  ///
  /// Throws an [ArgumentError] when either value is NaN or infinite.
  factory GeoLatLng.wrapped(double latitude, double longitude) {
    if (!latitude.isFinite || !longitude.isFinite) {
      throw ArgumentError('Coordinates must be finite numbers.');
    }
    return GeoLatLng(
      latitude.clamp(-90.0, 90.0),
      normalizeLongitude(longitude),
    );
  }

  /// Latitude in degrees, positive north of the equator.
  final double latitude;

  /// Longitude in degrees, positive east of Greenwich.
  final double longitude;

  /// [latitude] in radians.
  double get latitudeInRadians => latitude * math.pi / 180;

  /// [longitude] in radians.
  double get longitudeInRadians => longitude * math.pi / 180;

  /// Wraps any finite [longitude] into `[-180, 180]`.
  ///
  /// Values already inside the range are returned unchanged, so `180` stays
  /// `180` instead of becoming `-180`.
  static double normalizeLongitude(double longitude) {
    if (longitude >= -180 && longitude <= 180) return longitude;
    return (longitude + 180) % 360 - 180;
  }

  /// Returns a copy with the given fields replaced.
  GeoLatLng copyWith({double? latitude, double? longitude}) =>
      GeoLatLng(latitude ?? this.latitude, longitude ?? this.longitude);

  @override
  bool operator ==(Object other) =>
      other is GeoLatLng &&
      other.latitude == latitude &&
      other.longitude == longitude;

  @override
  int get hashCode => Object.hash(latitude, longitude);

  @override
  String toString() => 'GeoLatLng($latitude, $longitude)';
}
