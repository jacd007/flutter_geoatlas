part 'gps_permission_granted.dart';
part 'gps_permission_granted_approximate.dart';
part 'gps_permission_denied.dart';
part 'gps_permission_denied_forever.dart';
part 'gps_service_disabled.dart';

/// Whether the app can read the device location. Sealed, so a `switch` must
/// handle every case:
///
/// ```dart
/// switch (await GpsPermission.ensureGranted()) {
///   case GpsPermissionGranted():
///   case GpsPermissionGrantedApproximate():
///     startTracking();
///   case GpsPermissionDenied():
///     showWhyWeNeedIt();
///   case GpsPermissionDeniedForever():
///     GpsPermission.openAppSettings();
///   case GpsServiceDisabled():
///     GpsPermission.openLocationSettings();
/// }
/// ```
sealed class GpsPermissionStatus {
  const GpsPermissionStatus();

  /// Whether location can be read, precise or approximate.
  bool get isGranted;
}
