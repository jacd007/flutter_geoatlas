part of 'gps_permission_status.dart';

/// Location is turned off for the whole device (or, on the web, the page is
/// not served over HTTPS or the browser has no geolocation). The app's own
/// permission is irrelevant until it is turned back on; send the user there
/// with `GpsPermission.openLocationSettings()`.
final class GpsServiceDisabled extends GpsPermissionStatus {
  /// Creates the status.
  const GpsServiceDisabled();

  @override
  bool get isGranted => false;

  @override
  bool operator ==(Object other) => other is GpsServiceDisabled;

  @override
  int get hashCode => (GpsServiceDisabled).hashCode;

  @override
  String toString() => 'GpsServiceDisabled()';
}
