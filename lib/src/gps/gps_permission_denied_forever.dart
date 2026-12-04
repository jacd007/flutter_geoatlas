part of 'gps_permission_status.dart';

/// Location is denied and the system will not show the permission dialog
/// again. Only the user can change it, in the system settings; send them
/// there with `GpsPermission.openAppSettings()`.
final class GpsPermissionDeniedForever extends GpsPermissionStatus {
  /// Creates the status.
  const GpsPermissionDeniedForever();

  @override
  bool get isGranted => false;

  @override
  bool operator ==(Object other) => other is GpsPermissionDeniedForever;

  @override
  int get hashCode => (GpsPermissionDeniedForever).hashCode;

  @override
  String toString() => 'GpsPermissionDeniedForever()';
}
