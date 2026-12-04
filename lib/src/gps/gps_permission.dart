import 'gps_permission_status.dart';
import 'platform/gps_platform.dart';

/// Location permission: check it, ask for it, or send the user to the
/// settings to change it.
///
/// ```dart
/// final status = await GpsPermission.ensureGranted();
/// if (status.isGranted) {
///   // Safe to read the location.
/// }
/// ```
abstract final class GpsPermission {
  /// Current status without showing any dialog.
  ///
  /// Returns [GpsServiceDisabled] when location is off for the whole device,
  /// whatever the app permission is.
  static Future<GpsPermissionStatus> check() async {
    final platform = GpsPlatform.instance;
    if (!await platform.isLocationServiceEnabled()) {
      return const GpsServiceDisabled();
    }
    return platform.checkPermission();
  }

  /// Shows the system permission dialog when the platform allows it and
  /// returns the resulting status.
  ///
  /// On iOS, macOS and the web the dialog only appears once; after that
  /// this returns [GpsPermissionDeniedForever] without asking. Concurrent
  /// calls share the same dialog and answer. When the dialog cannot be shown
  /// (for example on Android with no visible screen) it returns the current
  /// status. The only error is a setup mistake: on iOS and macOS it throws a
  /// [StateError] when the app's Info.plist lacks the location usage
  /// description.
  static Future<GpsPermissionStatus> request() async {
    final platform = GpsPlatform.instance;
    if (!await platform.isLocationServiceEnabled()) {
      return const GpsServiceDisabled();
    }
    return platform.requestPermission();
  }

  /// Checks the permission and asks for it only when the system still allows
  /// asking ([GpsPermissionDenied]). This is the call most apps need.
  static Future<GpsPermissionStatus> ensureGranted() async {
    final status = await check();
    return status is GpsPermissionDenied ? request() : status;
  }

  /// Opens this app's page in the system settings, where the user can change
  /// a [GpsPermissionDeniedForever]. On macOS it opens Privacy > Location
  /// Services. Returns `false` when the platform cannot open it (for
  /// example on the web).
  static Future<bool> openAppSettings() =>
      GpsPlatform.instance.openAppSettings();

  /// Opens the system location settings, where the user can fix a
  /// [GpsServiceDisabled]. On iOS this opens the app's settings page
  /// instead, the closest the system allows. Returns `false` when the
  /// platform cannot open it.
  static Future<bool> openLocationSettings() =>
      GpsPlatform.instance.openLocationSettings();
}
