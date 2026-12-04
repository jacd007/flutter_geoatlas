import 'dart:math' as math;

import 'geo_distance_unit.dart';
import 'geo_lat_lng.dart';
import 'vincenty_formula.dart';

/// Geographic calculations: distances, bearings, destinations and midpoints.
///
/// ```dart
/// final meters = GeoCalculator.distanceBetween(madrid, paris);
/// final km = GeoCalculator.distanceBetween(
///   madrid,
///   paris,
///   unit: GeoDistanceUnit.kilometers,
/// );
/// final heading = GeoCalculator.initialBearing(madrid, paris);
/// ```
///
/// [distanceBetween] uses the ellipsoidal Vincenty formula (sub-millimeter
/// accuracy) and falls back to [haversine] for nearly antipodal points,
/// where Vincenty does not converge. Bearings, destinations and midpoints
/// use a spherical Earth model: positions and distances within about 0.5 %.
abstract final class GeoCalculator {
  /// Mean Earth radius in meters (IUGG), used by the spherical formulas.
  static const double earthRadiusMeters = 6371008.8;

  /// Distance between [from] and [to] in [unit] (meters by default).
  ///
  /// Uses [vincenty], falling back to [haversine] when it does not converge.
  static double distanceBetween(
    GeoLatLng from,
    GeoLatLng to, {
    GeoDistanceUnit unit = GeoDistanceUnit.meters,
  }) {
    final meters = VincentyFormula.distance(from, to) ?? haversine(from, to);
    return unit.fromMeters(meters);
  }

  /// Great-circle distance in meters on a sphere of [earthRadiusMeters].
  ///
  /// Faster than [vincenty] and always defined, with up to ~0.5 % error.
  static double haversine(GeoLatLng from, GeoLatLng to) {
    final lat1 = from.latitudeInRadians;
    final lat2 = to.latitudeInRadians;
    final halfLat = (lat2 - lat1) / 2;
    final halfLon = (to.longitudeInRadians - from.longitudeInRadians) / 2;
    final h =
        math.sin(halfLat) * math.sin(halfLat) +
        math.cos(lat1) * math.cos(lat2) * math.sin(halfLon) * math.sin(halfLon);
    return 2 * earthRadiusMeters * math.asin(math.sqrt(math.min(1, h)));
  }

  /// Ellipsoidal (WGS84) distance in meters, or `null` when the formula does
  /// not converge (nearly antipodal points).
  static double? vincenty(GeoLatLng from, GeoLatLng to) =>
      VincentyFormula.distance(from, to);

  /// Total length of the path through [points], in [unit].
  ///
  /// Returns `0` for fewer than two points.
  static double pathLength(
    List<GeoLatLng> points, {
    GeoDistanceUnit unit = GeoDistanceUnit.meters,
  }) {
    var meters = 0.0;
    for (var i = 1; i < points.length; i++) {
      meters += distanceBetween(points[i - 1], points[i]);
    }
    return unit.fromMeters(meters);
  }

  /// Compass direction in degrees `[0, 360)` to travel from [from] towards
  /// [to] along the great circle (0 = north, 90 = east).
  static double initialBearing(GeoLatLng from, GeoLatLng to) {
    final lat1 = from.latitudeInRadians;
    final lat2 = to.latitudeInRadians;
    final lonDelta = to.longitudeInRadians - from.longitudeInRadians;
    final y = math.sin(lonDelta) * math.cos(lat2);
    final x =
        math.cos(lat1) * math.sin(lat2) -
        math.sin(lat1) * math.cos(lat2) * math.cos(lonDelta);
    return _normalizeDegrees(_toDegrees(math.atan2(y, x)));
  }

  /// Compass direction in degrees `[0, 360)` on arrival at [to] when
  /// travelling from [from] along the great circle.
  static double finalBearing(GeoLatLng from, GeoLatLng to) =>
      _normalizeDegrees(initialBearing(to, from) + 180);

  /// Point reached after travelling [distanceMeters] from [from] with an
  /// initial compass [bearingDegrees] along the great circle.
  static GeoLatLng destination(
    GeoLatLng from,
    double distanceMeters,
    double bearingDegrees,
  ) {
    final angular = distanceMeters / earthRadiusMeters;
    final bearing = _toRadians(bearingDegrees);
    final lat1 = from.latitudeInRadians;
    final lon1 = from.longitudeInRadians;
    final sinLat2 =
        math.sin(lat1) * math.cos(angular) +
        math.cos(lat1) * math.sin(angular) * math.cos(bearing);
    final lat2 = math.asin(sinLat2.clamp(-1.0, 1.0));
    final lon2 =
        lon1 +
        math.atan2(
          math.sin(bearing) * math.sin(angular) * math.cos(lat1),
          math.cos(angular) - math.sin(lat1) * sinLat2,
        );
    return GeoLatLng.wrapped(_toDegrees(lat2), _toDegrees(lon2));
  }

  /// Point halfway between [from] and [to] along the great circle.
  static GeoLatLng midpoint(GeoLatLng from, GeoLatLng to) {
    final lat1 = from.latitudeInRadians;
    final lat2 = to.latitudeInRadians;
    final lon1 = from.longitudeInRadians;
    final lonDelta = to.longitudeInRadians - lon1;
    final bx = math.cos(lat2) * math.cos(lonDelta);
    final by = math.cos(lat2) * math.sin(lonDelta);
    final lat = math.atan2(
      math.sin(lat1) + math.sin(lat2),
      math.sqrt((math.cos(lat1) + bx) * (math.cos(lat1) + bx) + by * by),
    );
    final lon = lon1 + math.atan2(by, math.cos(lat1) + bx);
    return GeoLatLng.wrapped(_toDegrees(lat), _toDegrees(lon));
  }

  static double _toRadians(double degrees) => degrees * math.pi / 180;

  static double _toDegrees(double radians) => radians * 180 / math.pi;

  static double _normalizeDegrees(double degrees) =>
      (degrees % 360 + 360) % 360;
}
