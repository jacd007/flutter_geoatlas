part of 'gps_permission_status.dart';

/// Location is not allowed yet, but the app may ask again with
/// `GpsPermission.request()`.
final class GpsPermissionDenied extends GpsPermissionStatus {
  /// Creates the status.
  const GpsPermissionDenied();

  @override
  bool get isGranted => false;

  @override
  bool operator ==(Object other) => other is GpsPermissionDenied;

  @override
  int get hashCode => (GpsPermissionDenied).hashCode;

  @override
  String toString() => 'GpsPermissionDenied()';
}
