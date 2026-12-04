import 'dart:math' as math;
import 'dart:ui' show Offset;

import '../geo/geo_lat_lng.dart';

/// Web Mercator projection (EPSG:3857), the projection used by
/// OpenStreetMap and most web map tiles.
///
/// Converts between coordinates and two flat systems:
///
/// * **World pixels**: at zoom `z` the whole world is a square of
///   `tileSize * 2^z` pixels, with `(0, 0)` at the north-west corner
///   (latitude [maxLatitude], longitude -180).
/// * **Projected meters**: EPSG:3857 x/y in meters, with `(0, 0)` at
///   latitude 0, longitude 0.
///
/// Latitudes beyond ±[maxLatitude] are clamped, because the projection
/// stretches to infinity at the poles.
abstract final class GeoWebMercatorProjection {
  /// Default tile edge in pixels for OpenStreetMap tiles.
  static const int defaultTileSize = 256;

  /// Highest latitude the projection can show (about ±85.0511°), the value
  /// at which the projected world becomes a square.
  static const double maxLatitude = 85.05112877980659;

  /// Sphere radius used by EPSG:3857, in meters.
  static const double earthRadiusMeters = 6378137;

  /// Edge of the square world at [zoom], in pixels.
  static double worldSize(double zoom, {int tileSize = defaultTileSize}) =>
      tileSize * math.pow(2, zoom).toDouble();

  /// Position of [coordinate] in world pixels at [zoom].
  static Offset toWorldPixel(
    GeoLatLng coordinate,
    double zoom, {
    int tileSize = defaultTileSize,
  }) {
    final size = worldSize(zoom, tileSize: tileSize);
    return Offset(
      _normalizedX(coordinate.longitude) * size,
      _normalizedY(coordinate.latitude) * size,
    );
  }

  /// Coordinate at world [pixel] for [zoom].
  ///
  /// Pixels above or below the world are clamped to ±[maxLatitude];
  /// pixels left or right of it wrap around to the other side.
  static GeoLatLng fromWorldPixel(
    Offset pixel,
    double zoom, {
    int tileSize = defaultTileSize,
  }) {
    final size = worldSize(zoom, tileSize: tileSize);
    final x = pixel.dx / size;
    final y = (pixel.dy / size).clamp(0.0, 1.0);
    final longitude = x * 360 - 180;
    final latitude = _latitudeFromNormalizedY(y);
    return GeoLatLng.wrapped(latitude, longitude);
  }

  /// EPSG:3857 x/y of [coordinate] in meters.
  static Offset toProjectedMeters(GeoLatLng coordinate) {
    final latitude = _clampLatitude(coordinate.latitude);
    final x = earthRadiusMeters * coordinate.longitudeInRadians;
    final y =
        earthRadiusMeters *
        math.log(math.tan(math.pi / 4 + latitude * math.pi / 360));
    return Offset(x, y);
  }

  /// Coordinate for EPSG:3857 [meters].
  static GeoLatLng fromProjectedMeters(Offset meters) {
    final longitude = meters.dx / earthRadiusMeters * 180 / math.pi;
    final latitude =
        (2 * math.atan(math.exp(meters.dy / earthRadiusMeters)) - math.pi / 2) *
        180 /
        math.pi;
    return GeoLatLng.wrapped(_clampLatitude(latitude), longitude);
  }

  /// Ground distance covered by one screen pixel at [latitude] and [zoom],
  /// in meters. Useful for scale bars and accuracy circles.
  static double metersPerPixel(
    double latitude,
    double zoom, {
    int tileSize = defaultTileSize,
  }) {
    final latitudeRadians = _clampLatitude(latitude) * math.pi / 180;
    return 2 *
        math.pi *
        earthRadiusMeters *
        math.cos(latitudeRadians) /
        worldSize(zoom, tileSize: tileSize);
  }

  static double _normalizedX(double longitude) => (longitude + 180) / 360;

  static double _normalizedY(double latitude) {
    final sinLat = math.sin(_clampLatitude(latitude) * math.pi / 180);
    return 0.5 - math.log((1 + sinLat) / (1 - sinLat)) / (4 * math.pi);
  }

  static double _latitudeFromNormalizedY(double y) {
    final n = math.pi * (1 - 2 * y);
    return (2 * math.atan(math.exp(n)) - math.pi / 2) * 180 / math.pi;
  }

  static double _clampLatitude(double latitude) =>
      latitude.clamp(-maxLatitude, maxLatitude);
}
