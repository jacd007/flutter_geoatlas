part of 'gps_permission_status.dart';

/// Only approximate location (a few kilometers) is allowed. The user chose
/// "approximate" on Android 12+ or turned off "Precise Location" on iOS.
final class GpsPermissionGrantedApproximate extends GpsPermissionStatus {
  /// Creates the status.
  const GpsPermissionGrantedApproximate();

  @override
  bool get isGranted => true;

  @override
  bool operator ==(Object other) => other is GpsPermissionGrantedApproximate;

  @override
  int get hashCode => (GpsPermissionGrantedApproximate).hashCode;

  @override
  String toString() => 'GpsPermissionGrantedApproximate()';
}
