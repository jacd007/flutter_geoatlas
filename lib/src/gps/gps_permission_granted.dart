part of 'gps_permission_status.dart';

/// Precise location is allowed.
final class GpsPermissionGranted extends GpsPermissionStatus {
  /// Creates the status.
  const GpsPermissionGranted();

  @override
  bool get isGranted => true;

  @override
  bool operator ==(Object other) => other is GpsPermissionGranted;

  @override
  int get hashCode => (GpsPermissionGranted).hashCode;

  @override
  String toString() => 'GpsPermissionGranted()';
}
