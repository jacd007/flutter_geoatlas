import 'dart:async';

import 'package:flutter_geoatlas/flutter_geoatlas.dart';

/// Scriptable [GpsPlatform] for tests.
class FakeGpsPlatform extends GpsPlatform {
  bool serviceEnabled = true;
  GpsPermissionStatus permission = const GpsPermissionGranted();
  GpsPermissionStatus permissionAfterRequest = const GpsPermissionGranted();
  GpsPositionResult currentResult = const GpsPositionTimeout();
  GpsPosition? lastKnown;
  int requestCount = 0;
  bool compassAvailable = false;
  final StreamController<GpsHeading> compass =
      StreamController<GpsHeading>.broadcast();

  /// Settings of every platform stream started, in order.
  final List<GpsSettings> startedStreams = [];
  int cancelledStreams = 0;
  StreamController<GpsPositionResult>? _active;

  bool get hasActiveStream => _active != null;

  void emit(GpsPositionResult result) => _active!.add(result);

  /// Releases the compass stream.
  Future<void> dispose() => compass.close();

  @override
  Future<bool> isLocationServiceEnabled() async => serviceEnabled;

  @override
  Future<GpsPermissionStatus> checkPermission() async => permission;

  @override
  Future<GpsPermissionStatus> requestPermission() async {
    requestCount++;
    permission = permissionAfterRequest;
    return permission;
  }

  @override
  Future<GpsPositionResult> getCurrentPosition({
    required GpsAccuracy accuracy,
    required Duration timeout,
  }) async => currentResult;

  @override
  Future<GpsPosition?> getLastKnownPosition() async => lastKnown;

  @override
  Stream<GpsPositionResult> positionUpdates(GpsSettings settings) {
    late final StreamController<GpsPositionResult> controller;
    controller = StreamController<GpsPositionResult>(
      onListen: () {
        startedStreams.add(settings);
        _active = controller;
      },
      onCancel: () {
        cancelledStreams++;
        if (identical(_active, controller)) _active = null;
      },
    );
    return controller.stream;
  }

  @override
  Future<bool> isCompassAvailable() async => compassAvailable;

  @override
  Stream<GpsHeading> compassUpdates() => compass.stream;

  @override
  Future<bool> openAppSettings() async => true;

  @override
  Future<bool> openLocationSettings() async => true;

  /// Position at [latitude], [longitude] taken [seconds] after a fixed
  /// epoch.
  static GpsPosition position(double latitude, double longitude, int seconds) =>
      GpsPosition(
        coordinate: GeoLatLng(latitude, longitude),
        accuracyMeters: 5,
        timestamp: DateTime.utc(2026).add(Duration(seconds: seconds)),
      );
}
