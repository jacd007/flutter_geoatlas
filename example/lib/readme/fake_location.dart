import 'package:flutter_geoatlas/flutter_geoatlas.dart';

// readme:testing
/// Pretends the device is in Madrid. Install it in your tests with
/// `GpsPlatform.instance = FakeLocation();`.
class FakeLocation extends GpsPlatform {
  /// The position it reports.
  static final GpsPosition madrid = GpsPosition(
    coordinate: const GeoLatLng(40.4168, -3.7038),
    accuracyMeters: 5,
    timestamp: DateTime.utc(2026),
  );

  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<GpsPermissionStatus> checkPermission() async =>
      const GpsPermissionGranted();

  @override
  Future<GpsPermissionStatus> requestPermission() async =>
      const GpsPermissionGranted();

  @override
  Future<GpsPositionResult> getCurrentPosition({
    required GpsAccuracy accuracy,
    required Duration timeout,
  }) async => GpsPositionFound(madrid);

  @override
  Future<GpsPosition?> getLastKnownPosition() async => madrid;

  @override
  Stream<GpsPositionResult> positionUpdates(GpsSettings settings) =>
      Stream.value(GpsPositionFound(madrid));

  @override
  Future<bool> openAppSettings() async => false;

  @override
  Future<bool> openLocationSettings() async => false;
}
// readme:end
