import 'package:flutter/foundation.dart' show immutable;

import 'geo_lat_lng.dart';

/// A rectangular area on the map, defined by its south, west, north and east
/// edges in degrees.
///
/// When [west] is greater than [east] the box crosses the antimeridian
/// (180°), for example a box around Fiji from 177° to -178°.
///
/// ```dart
/// final bounds = GeoLatLngBounds.fromPoints(route);
/// bounds.contains(const GeoLatLng(40.4, -3.7));
/// ```
@immutable
final class GeoLatLngBounds {
  /// Creates bounds from its four edges in degrees.
  const GeoLatLngBounds({
    required this.south,
    required this.west,
    required this.north,
    required this.east,
  }) : assert(south <= north, 'south must not be greater than north'),
       assert(south >= -90 && north <= 90, 'latitudes must be within ±90'),
       assert(
         west >= -180 && west <= 180 && east >= -180 && east <= 180,
         'longitudes must be within ±180',
       );

  /// Creates bounds from two opposite corners.
  factory GeoLatLngBounds.fromCorners(
    GeoLatLng southWest,
    GeoLatLng northEast,
  ) => GeoLatLngBounds(
    south: southWest.latitude,
    west: southWest.longitude,
    north: northEast.latitude,
    east: northEast.longitude,
  );

  /// Creates the smallest bounds containing every point in [points].
  ///
  /// The result never crosses the antimeridian. Throws an [ArgumentError]
  /// when [points] is empty.
  factory GeoLatLngBounds.fromPoints(Iterable<GeoLatLng> points) {
    final iterator = points.iterator;
    if (!iterator.moveNext()) {
      throw ArgumentError.value(points, 'points', 'must not be empty');
    }
    var south = iterator.current.latitude;
    var north = south;
    var west = iterator.current.longitude;
    var east = west;
    while (iterator.moveNext()) {
      final point = iterator.current;
      if (point.latitude < south) south = point.latitude;
      if (point.latitude > north) north = point.latitude;
      if (point.longitude < west) west = point.longitude;
      if (point.longitude > east) east = point.longitude;
    }
    return GeoLatLngBounds(south: south, west: west, north: north, east: east);
  }

  /// Southern edge (minimum latitude).
  final double south;

  /// Western edge.
  final double west;

  /// Northern edge (maximum latitude).
  final double north;

  /// Eastern edge.
  final double east;

  /// Whether the box crosses the antimeridian (180°).
  bool get crossesAntimeridian => west > east;

  /// South-west corner.
  GeoLatLng get southWest => GeoLatLng(south, west);

  /// North-east corner.
  GeoLatLng get northEast => GeoLatLng(north, east);

  /// North-west corner.
  GeoLatLng get northWest => GeoLatLng(north, west);

  /// South-east corner.
  GeoLatLng get southEast => GeoLatLng(south, east);

  /// Width of the box in degrees of longitude.
  double get longitudeSpan =>
      crossesAntimeridian ? east - west + 360 : east - west;

  /// Height of the box in degrees of latitude.
  double get latitudeSpan => north - south;

  /// Center of the box.
  GeoLatLng get center => GeoLatLng(
    (south + north) / 2,
    GeoLatLng.normalizeLongitude(west + longitudeSpan / 2),
  );

  /// Whether [point] lies inside the box or on its edge.
  bool contains(GeoLatLng point) {
    if (point.latitude < south || point.latitude > north) return false;
    return crossesAntimeridian
        ? point.longitude >= west || point.longitude <= east
        : point.longitude >= west && point.longitude <= east;
  }

  /// Returns bounds grown just enough to include [point].
  ///
  /// Only defined for boxes that do not cross the antimeridian; the result
  /// never crosses it either.
  GeoLatLngBounds extend(GeoLatLng point) =>
      GeoLatLngBounds.fromPoints([southWest, northEast, point]);

  @override
  bool operator ==(Object other) =>
      other is GeoLatLngBounds &&
      other.south == south &&
      other.west == west &&
      other.north == north &&
      other.east == east;

  @override
  int get hashCode => Object.hash(south, west, north, east);

  @override
  String toString() =>
      'GeoLatLngBounds(south: $south, west: $west, north: $north, east: $east)';
}
