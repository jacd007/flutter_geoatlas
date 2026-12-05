import '../gps_accuracy.dart';
import '../gps_heading.dart';
import '../gps_permission_status.dart';
import '../gps_position.dart';
import '../gps_position_result.dart';
import '../gps_settings.dart';
import 'gps_default_platform.dart'
    if (dart.library.js_interop) 'gps_default_platform_web.dart';

/// Bridge between the Dart API and each platform's location system.
///
/// Apps normally never touch this class: `GpsPermission` and `GpsLocator`
/// use it. Replace [instance] in tests to simulate locations without a
/// device:
///
/// ```dart
/// // GpsFakePlatform comes from package:flutter_geoatlas/testing.dart.
/// setUp(() => GpsPlatform.instance = GpsFakePlatform());
/// ```
abstract class GpsPlatform {
  /// Constructor for subclasses.
  GpsPlatform();

  static GpsPlatform? _instance;

  /// The implementation in use: native channels on Android, iOS and macOS,
  /// the browser Geolocation API on the web.
  static GpsPlatform get instance => _instance ??= GpsDefaultPlatform.create();

  /// Replaces the implementation, typically with a fake in tests.
  static set instance(GpsPlatform platform) => _instance = platform;

  /// Whether location is turned on for the whole device.
  Future<bool> isLocationServiceEnabled();

  /// Current app permission, without asking the user.
  ///
  /// Returns one of [GpsPermissionGranted], [GpsPermissionGrantedApproximate],
  /// [GpsPermissionDenied] or [GpsPermissionDeniedForever].
  Future<GpsPermissionStatus> checkPermission();

  /// Shows the system permission dialog when the platform allows it and
  /// returns the resulting status.
  Future<GpsPermissionStatus> requestPermission();

  /// One fresh location fix, waiting at most [timeout].
  Future<GpsPositionResult> getCurrentPosition({
    required GpsAccuracy accuracy,
    required Duration timeout,
  });

  /// Most recent fix the system has cached, or `null` when there is none or
  /// location is not allowed. Returns immediately but may be stale.
  Future<GpsPosition?> getLastKnownPosition();

  /// Continuous updates with [settings]. Listening starts the location
  /// hardware; cancelling stops it. Only one stream is active at a time.
  Stream<GpsPositionResult> positionUpdates(GpsSettings settings);

  /// Whether the device has a compass. Defaults to `false`, so fakes and
  /// custom platforms need not implement the compass.
  Future<bool> isCompassAvailable() async => false;

  /// Asks for compass access where needed (Safari on iOS). Defaults to
  /// `true`.
  Future<bool> requestCompassPermission() async => true;

  /// Compass headings while listened to. Defaults to an empty stream.
  Stream<GpsHeading> compassUpdates() => const Stream.empty();

  /// Opens this app's page in the system settings. Returns `false` when the
  /// platform cannot do it.
  Future<bool> openAppSettings();

  /// Opens the system location settings. Returns `false` when the platform
  /// cannot do it.
  Future<bool> openLocationSettings();
}
