import 'geo_lat_lng.dart';

/// Encoded polyline format, used by OSRM, Valhalla, GraphHopper and the
/// Google Directions API to send routes as compact strings.
///
/// ```dart
/// final route = GeoPolylineCodec.decode(response['geometry'] as String);
/// OsmPolylineLayer(polylines: [OsmPolyline(points: route)]);
/// ```
///
/// [precision] is the number of decimals kept: 5 for Google and OSRM
/// (default), 6 for Valhalla and OSRM with `geometries=polyline6`. Values
/// from 0 to 6 are supported. Polylines with a third value per point
/// (GraphHopper with `elevation=true`) are not.
abstract final class GeoPolylineCodec {
  /// Points of an [encoded] polyline. Throws a [FormatException] when the
  /// text is not a valid encoded polyline.
  static List<GeoLatLng> decode(String encoded, {int precision = 5}) {
    final factor = _factor(precision);
    final points = <GeoLatLng>[];
    var index = 0;
    var latitude = 0;
    var longitude = 0;

    int next() {
      var result = 0;
      var shift = 0;
      while (true) {
        if (index >= encoded.length) {
          throw FormatException('Truncated polyline', encoded, index);
        }
        final byte = encoded.codeUnitAt(index++) - 63;
        if (byte < 0 || byte > 63) {
          throw FormatException('Invalid polyline character', encoded, index);
        }
        // Arithmetic instead of bit shifts: on the web, bit operations
        // work on unsigned 32-bit values.
        result += (byte % 32) * _powerOfTwo(shift);
        shift += 5;
        if (byte < 0x20) break;
        // Longer values are not valid coordinates.
        if (shift > 30) {
          throw FormatException('Polyline value too long', encoded, index);
        }
      }
      return result.isOdd ? -(result ~/ 2) - 1 : result ~/ 2;
    }

    while (index < encoded.length) {
      latitude += next();
      longitude += next();
      final lat = latitude / factor;
      final lon = longitude / factor;
      if (lat.abs() > 90 || lon.abs() > 180) {
        throw FormatException('Coordinate out of range', encoded, index);
      }
      points.add(GeoLatLng(lat, lon));
    }
    return points;
  }

  /// Encoded polyline of [points], rounded to [precision] decimals.
  static String encode(List<GeoLatLng> points, {int precision = 5}) {
    final factor = _factor(precision);
    final buffer = StringBuffer();
    var previousLatitude = 0;
    var previousLongitude = 0;

    void write(int value) {
      var rest = value < 0 ? -value * 2 - 1 : value * 2;
      while (rest >= 32) {
        buffer.writeCharCode(32 + rest % 32 + 63);
        rest ~/= 32;
      }
      buffer.writeCharCode(rest + 63);
    }

    for (final point in points) {
      final latitude = (point.latitude * factor).round();
      final longitude = (point.longitude * factor).round();
      write(latitude - previousLatitude);
      write(longitude - previousLongitude);
      previousLatitude = latitude;
      previousLongitude = longitude;
    }
    return buffer.toString();
  }

  static int _powerOfTwo(int exponent) {
    var value = 1;
    for (var i = 0; i < exponent; i++) {
      value *= 2;
    }
    return value;
  }

  static int _factor(int precision) {
    // Up to 6 decimals keeps every value within 31 bits.
    if (precision < 0 || precision > 6) {
      throw ArgumentError.value(precision, 'precision', 'must be 0..6');
    }
    var factor = 1;
    for (var i = 0; i < precision; i++) {
      factor *= 10;
    }
    return factor;
  }
}
