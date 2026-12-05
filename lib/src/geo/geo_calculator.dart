import 'dart:math' as math;

import 'geo_distance_unit.dart';
import 'geo_lat_lng.dart';
import 'vincenty_formula.dart';

/// Geographic calculations: distances, bearings, destinations, midpoints,
/// point in polygon and distance to a path.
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

  /// Whether [point] is inside the [polygon] (and outside every ring in
  /// [holes]), for geofencing. The rings close by themselves.
  ///
  /// Edges are straight lines in latitude and longitude, which matches how
  /// `OsmPolygonLayer` draws them closely for areas up to a few hundred
  /// kilometers. Rings crossing the antimeridian are handled.
  static bool containsPoint(
    List<GeoLatLng> polygon,
    GeoLatLng point, {
    List<List<GeoLatLng>> holes = const [],
  }) {
    if (!_ringContains(polygon, point)) return false;
    return !holes.any((hole) => _ringContains(hole, point));
  }

  static bool _ringContains(List<GeoLatLng> ring, GeoLatLng point) {
    if (ring.length < 3) return false;
    // Longitudes relative to the point, taken the short way round, so a
    // ring crossing the antimeridian stays continuous.
    double x(GeoLatLng p) {
      var dx = p.longitude - point.longitude;
      if (dx > 180) dx -= 360;
      if (dx < -180) dx += 360;
      return dx;
    }

    var inside = false;
    for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
      final ax = x(ring[i]);
      final ay = ring[i].latitude;
      final bx = x(ring[j]);
      final by = ring[j].latitude;
      final crosses = (ay > point.latitude) != (by > point.latitude);
      if (crosses && 0 < (bx - ax) * (point.latitude - ay) / (by - ay) + ax) {
        inside = !inside;
      }
    }
    return inside;
  }

  /// Shortest distance in meters from [point] to the line through [path],
  /// for example to detect that a user left a route. A single-point path
  /// gives the distance to that point; an empty one, infinity.
  ///
  /// Uses a flat projection around [point]: within about 0.5 % for
  /// distances and segments up to 100 km.
  static double distanceToPath(GeoLatLng point, List<GeoLatLng> path) {
    final nearest = nearestPointOnPath(point, path);
    return nearest == null ? double.infinity : haversine(point, nearest);
  }

  /// Point of the line through [path] closest to [point] (snapping a GPS
  /// fix to a route), or `null` for an empty path. Same approximation as
  /// [distanceToPath].
  static GeoLatLng? nearestPointOnPath(GeoLatLng point, List<GeoLatLng> path) {
    if (path.isEmpty) return null;
    if (path.length == 1) return path.first;
    // Local plane in meters around the point.
    final cosLat = math.cos(point.latitudeInRadians);
    const metersPerDegree = earthRadiusMeters * math.pi / 180;
    (double, double) toPlane(GeoLatLng p) {
      var dx = p.longitude - point.longitude;
      if (dx > 180) dx -= 360;
      if (dx < -180) dx += 360;
      return (
        dx * cosLat * metersPerDegree,
        (p.latitude - point.latitude) * metersPerDegree,
      );
    }

    var bestDistance = double.infinity;
    var best = path.first;
    var previous = toPlane(path.first);
    for (var i = 1; i < path.length; i++) {
      final current = toPlane(path[i]);
      final (ax, ay) = previous;
      final (bx, by) = current;
      final abx = bx - ax;
      final aby = by - ay;
      final lengthSquared = abx * abx + aby * aby;
      final t = lengthSquared == 0
          ? 0.0
          : ((-ax * abx - ay * aby) / lengthSquared).clamp(0.0, 1.0);
      final px = ax + abx * t;
      final py = ay + aby * t;
      final distance = px * px + py * py;
      if (distance < bestDistance) {
        bestDistance = distance;
        final from = path[i - 1];
        final to = path[i];
        var lonDelta = to.longitude - from.longitude;
        if (lonDelta > 180) lonDelta -= 360;
        if (lonDelta < -180) lonDelta += 360;
        best = GeoLatLng.wrapped(
          from.latitude + (to.latitude - from.latitude) * t,
          from.longitude + lonDelta * t,
        );
      }
      previous = current;
    }
    return best;
  }

  static double _toRadians(double degrees) => degrees * math.pi / 180;

  static double _toDegrees(double radians) => radians * 180 / math.pi;

  static double _normalizeDegrees(double degrees) =>
      (degrees % 360 + 360) % 360;
}
