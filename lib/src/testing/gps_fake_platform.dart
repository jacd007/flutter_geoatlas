import 'dart:async';

import '../geo/geo_lat_lng.dart';
import '../gps/gps_accuracy.dart';
import '../gps/gps_heading.dart';
import '../gps/gps_permission_status.dart';
import '../gps/gps_position.dart';
import '../gps/gps_position_result.dart';
import '../gps/gps_settings.dart';
import '../gps/platform/gps_platform.dart';

/// A [GpsPlatform] for tests: no device, no channels, full control.
///
/// ```dart
/// late GpsFakePlatform gps;
/// setUp(() => GpsPlatform.instance = gps = GpsFakePlatform(
///   position: const GeoLatLng(40.4168, -3.7038),
/// ));
///
/// // Later in a test: move the user, deny permission, turn location off.
/// gps.moveTo(const GeoLatLng(40.42, -3.70));
/// gps.permission = const GpsPermissionDenied();
/// ```
///
/// Streams opened with `GpsLocator.watchPosition` (and the map's
/// `OsmUserLocationLayer`) receive the current position when they start and
/// every later [moveTo] or [emit]. Each [moveTo] is timestamped at least
/// one second after the previous fix.
class GpsFakePlatform extends GpsPlatform {
  /// Creates the fake at [position] (none when `null`) with [permission]
  /// and location [serviceEnabled].
  GpsFakePlatform({
    GeoLatLng? position,
    this.accuracyMeters = 5,
    this.permission = const GpsPermissionGranted(),
    this.permissionAfterRequest,
    this.serviceEnabled = true,
    this.compassAvailable = false,
  }) : _position = position == null ? null : _fix(position, accuracyMeters);

  /// Accuracy of the positions created by [moveTo].
  double accuracyMeters;

  /// Status returned by `checkPermission`.
  GpsPermissionStatus permission;

  /// Status the permission becomes after `requestPermission` (the user's
  /// answer to the dialog); `null` keeps [permission] unchanged.
  GpsPermissionStatus? permissionAfterRequest;

  /// Whether location is turned on for the device.
  bool serviceEnabled;

  /// Whether the fake device has a compass ([emitHeading] sends headings).
  bool compassAvailable;

  /// How many times the permission dialog was requested.
  int permissionRequests = 0;

  /// How many times the app settings were opened.
  int appSettingsOpened = 0;

  /// How many times the location settings were opened.
  int locationSettingsOpened = 0;

  GpsPosition? _position;
  final StreamController<GpsPositionResult> _positions =
      StreamController<GpsPositionResult>.broadcast();
  final StreamController<GpsHeading> _headings =
      StreamController<GpsHeading>.broadcast();

  /// Current position, or `null` before the first one.
  GpsPosition? get position => _position;

  /// Whether a position stream is being listened to.
  bool get isWatching => _positions.hasListener;

  /// Moves the device to [coordinate] and sends it to open streams, unless
  /// permission is missing or location is off (as on a real device; the
  /// position still becomes current).
  void moveTo(
    GeoLatLng coordinate, {
    double? headingDegrees,
    double? speedMetersPerSecond,
  }) {
    final position = _fix(
      coordinate,
      accuracyMeters,
      heading: headingDegrees,
      speed: speedMetersPerSecond,
      after: _position?.timestamp,
    );
    if (_allowed && serviceEnabled) {
      emit(GpsPositionFound(position));
    } else {
      _position = position;
    }
  }

  /// Sends [result] to open streams as is, whatever the permission (to
  /// simulate errors or odd platforms); a [GpsPositionFound] also becomes
  /// the current position.
  void emit(GpsPositionResult result) {
    if (result case GpsPositionFound(:final position)) _position = position;
    _positions.add(result);
  }

  /// Sends a compass heading (degrees clockwise from north).
  void emitHeading(double degrees) =>
      _headings.add(GpsHeading(degrees: degrees));

  /// Timestamps advance at least one second per fix, so `GpsLocator`'s
  /// interval filter (one second by default) lets quick [moveTo] calls in a
  /// test through.
  static GpsPosition _fix(
    GeoLatLng coordinate,
    double accuracy, {
    double? heading,
    double? speed,
    DateTime? after,
  }) {
    final now = DateTime.now().toUtc();
    final earliest = after?.add(const Duration(seconds: 1));
    return GpsPosition(
      coordinate: coordinate,
      accuracyMeters: accuracy,
      timestamp: earliest != null && now.isBefore(earliest) ? earliest : now,
      headingDegrees: heading,
      speedMetersPerSecond: speed,
    );
  }

  bool get _allowed =>
      permission is GpsPermissionGranted ||
      permission is GpsPermissionGrantedApproximate;

  GpsPositionResult _currentResult() {
    if (!_allowed) return GpsPositionPermissionDenied(permission);
    if (!serviceEnabled) return const GpsPositionServiceDisabled();
    final position = _position;
    return position == null
        ? const GpsPositionTimeout()
        : GpsPositionFound(position);
  }

  @override
  Future<bool> isLocationServiceEnabled() async => serviceEnabled;

  @override
  Future<GpsPermissionStatus> checkPermission() async => permission;

  @override
  Future<GpsPermissionStatus> requestPermission() async {
    permissionRequests++;
    permission = permissionAfterRequest ?? permission;
    return permission;
  }

  @override
  Future<GpsPositionResult> getCurrentPosition({
    required GpsAccuracy accuracy,
    required Duration timeout,
  }) async => _currentResult();

  @override
  Future<GpsPosition?> getLastKnownPosition() async =>
      _allowed ? _position : null;

  @override
  Stream<GpsPositionResult> positionUpdates(GpsSettings settings) {
    // Subscribes synchronously on listen, so a moveTo right after listen()
    // is delivered.
    late final StreamController<GpsPositionResult> controller;
    StreamSubscription<GpsPositionResult>? subscription;
    controller = StreamController<GpsPositionResult>(
      onListen: () {
        final current = _currentResult();
        if (current is! GpsPositionTimeout) controller.add(current);
        subscription = _positions.stream.listen(controller.add);
      },
      onCancel: () async {
        await subscription?.cancel();
        // Not awaited: the done future only completes after onCancel returns.
        unawaited(controller.close());
      },
    );
    return controller.stream;
  }

  @override
  Future<bool> isCompassAvailable() async => compassAvailable;

  @override
  Stream<GpsHeading> compassUpdates() => _headings.stream;

  @override
  Future<bool> openAppSettings() async {
    appSettingsOpened++;
    return true;
  }

  @override
  Future<bool> openLocationSettings() async {
    locationSettingsOpened++;
    return true;
  }
}
