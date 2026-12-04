import '../../geo/geo_lat_lng.dart';
import '../gps_position.dart';

/// Turns the untyped maps received from native code or the browser into
/// [GpsPosition], rejecting anything malformed.
///
/// Every field is type- and range-checked, so a buggy or hostile platform
/// implementation cannot inject NaN, infinities or out-of-range values into
/// the app.
abstract final class GpsPositionCodec {
  /// Decodes [data], or returns `null` when it is not a valid position.
  ///
  /// Required keys: `latitude`, `longitude`. Optional: `accuracy`,
  /// `altitude`, `altitudeAccuracy`, `heading`, `headingAccuracy`, `speed`,
  /// `speedAccuracy`, `timestampMs` (milliseconds since epoch), `isMocked`.
  static GpsPosition? decode(Object? data) {
    if (data is! Map) return null;
    final latitude = _finite(data['latitude']);
    final longitude = _finite(data['longitude']);
    if (latitude == null || longitude == null) return null;
    if (latitude.abs() > 90 || longitude.abs() > 180) return null;

    final heading = _finite(data['heading']);
    final timestampMs = _finite(data['timestampMs']);
    return GpsPosition(
      coordinate: GeoLatLng(latitude, longitude),
      accuracyMeters: _nonNegative(data['accuracy']) ?? 0,
      // DateTime only supports ±8.64e15 ms; larger values would throw.
      timestamp: timestampMs == null || timestampMs < 0 || timestampMs > 8.64e15
          ? DateTime.now().toUtc()
          : DateTime.fromMillisecondsSinceEpoch(
              timestampMs.round(),
              isUtc: true,
            ),
      altitudeMeters: _finite(data['altitude']),
      altitudeAccuracyMeters: _positive(data['altitudeAccuracy']),
      headingDegrees: heading == null || heading < 0 ? null : heading % 360,
      headingAccuracyDegrees: _positive(data['headingAccuracy']),
      speedMetersPerSecond: _nonNegative(data['speed']),
      speedAccuracyMetersPerSecond: _positive(data['speedAccuracy']),
      isMocked: data['isMocked'] == true,
    );
  }

  static double? _finite(Object? value) {
    if (value is! num) return null;
    final number = value.toDouble();
    return number.isFinite ? number : null;
  }

  static double? _nonNegative(Object? value) {
    final number = _finite(value);
    return number == null || number < 0 ? null : number;
  }

  static double? _positive(Object? value) {
    final number = _finite(value);
    return number == null || number <= 0 ? null : number;
  }
}
