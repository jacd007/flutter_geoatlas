import 'dart:async';

import 'package:flutter/services.dart';

import '../gps_accuracy.dart';
import '../gps_heading.dart';
import '../gps_permission_status.dart';
import '../gps_position.dart';
import '../gps_position_result.dart';
import '../gps_settings.dart';
import 'gps_platform.dart';
import 'gps_position_codec.dart';

/// [GpsPlatform] backed by the plugin's own Kotlin and Swift code through a
/// [MethodChannel] and an [EventChannel].
final class GpsMethodChannelPlatform extends GpsPlatform {
  /// Creates the platform. The channels can be replaced in tests.
  GpsMethodChannelPlatform({
    MethodChannel? methods,
    EventChannel? updates,
    EventChannel? compass,
  }) : _methods = methods ?? const MethodChannel(methodChannelName),
       _updates = updates ?? const EventChannel(eventChannelName),
       _compass = compass ?? const EventChannel(compassChannelName);

  /// Name of the method channel.
  static const String methodChannelName = 'flutter_geoatlas/methods';

  /// Name of the event channel that streams positions.
  static const String eventChannelName = 'flutter_geoatlas/gps_updates';

  /// Name of the event channel that streams compass headings.
  static const String compassChannelName = 'flutter_geoatlas/compass';

  final MethodChannel _methods;
  final EventChannel _updates;
  final EventChannel _compass;

  @override
  Future<bool> isLocationServiceEnabled() async =>
      await _methods.invokeMethod<bool>('isLocationServiceEnabled') ?? false;

  @override
  Future<GpsPermissionStatus> checkPermission() async =>
      _decodeStatus(await _methods.invokeMethod<String>('checkPermission'));

  @override
  Future<GpsPermissionStatus> requestPermission() async {
    try {
      return _decodeStatus(
        await _methods.invokeMethod<String>('requestPermission'),
      );
    } on PlatformException catch (error) {
      if (error.code == 'MISSING_USAGE_DESCRIPTION') {
        throw StateError(
          'flutter_geoatlas: add a location usage description to Info.plist '
          '(NSLocationWhenInUseUsageDescription on iOS, '
          'NSLocationUsageDescription on macOS). Without it the system never '
          'shows the permission dialog.',
        );
      }
      // Any other platform problem: report the current state rather than
      // throwing, so callers only ever deal with a status.
      return checkPermission();
    }
  }

  @override
  Future<GpsPositionResult> getCurrentPosition({
    required GpsAccuracy accuracy,
    required Duration timeout,
  }) async {
    try {
      final data = await _methods.invokeMethod<Object?>(
        'getCurrentPosition',
        <String, Object>{
          'accuracy': accuracy.name,
          'timeoutMs': timeout.inMilliseconds,
        },
      );
      final position = GpsPositionCodec.decode(data);
      return position == null
          ? const GpsPositionUnavailable('Malformed position from platform')
          : GpsPositionFound(position);
    } on PlatformException catch (error) {
      return _decodeError(error);
    }
  }

  @override
  Future<GpsPosition?> getLastKnownPosition() async => GpsPositionCodec.decode(
    await _methods.invokeMethod<Object?>('getLastKnownPosition'),
  );

  @override
  Stream<GpsPositionResult> positionUpdates(GpsSettings settings) {
    final arguments = <String, Object>{
      'accuracy': settings.accuracy.name,
      'distanceFilterMeters': settings.distanceFilterMeters,
      'intervalMs': settings.interval.inMilliseconds,
    };
    late final StreamController<GpsPositionResult> controller;
    StreamSubscription<Object?>? subscription;
    // Decoding an error needs a platform call; events wait for the ones
    // before them so results keep their order.
    var queue = Future<void>.value();
    void enqueue(FutureOr<GpsPositionResult?> Function() decode) {
      queue = queue.then((_) async {
        GpsPositionResult? result;
        try {
          result = await decode();
        } on Object catch (error) {
          // A failed decode (for example the permission check during
          // teardown) must not stop the events after it.
          result = GpsPositionUnavailable(error.toString());
        }
        // The listener may have left during the await.
        if (result != null && !controller.isClosed) controller.add(result);
      });
    }

    controller = StreamController<GpsPositionResult>(
      onListen: () {
        subscription = _updates
            .receiveBroadcastStream(arguments)
            .listen(
              (data) => enqueue(() {
                final position = GpsPositionCodec.decode(data);
                // Malformed events are dropped rather than surfaced.
                return position == null ? null : GpsPositionFound(position);
              }),
              onError: (Object error) => enqueue(
                () => error is PlatformException
                    ? _decodeError(error)
                    : GpsPositionUnavailable(error.toString()),
              ),
              onDone: () => queue.whenComplete(controller.close),
            );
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
  Future<bool> isCompassAvailable() async =>
      await _methods.invokeMethod<bool>('isCompassAvailable') ?? false;

  @override
  Stream<GpsHeading> compassUpdates() => _compass
      .receiveBroadcastStream()
      .map(decodeHeading)
      .where((heading) => heading != null)
      .cast<GpsHeading>()
      .handleError((Object _) {});

  /// Decodes a heading map from native code, or `null` when malformed.
  static GpsHeading? decodeHeading(Object? data) {
    if (data is! Map) return null;
    final degrees = data['degrees'];
    if (degrees is! num || !degrees.isFinite) return null;
    final accuracy = data['accuracy'];
    return GpsHeading(
      degrees: degrees.toDouble() % 360,
      accuracyDegrees: accuracy is num && accuracy.isFinite && accuracy >= 0
          ? accuracy.toDouble()
          : null,
      isTrueNorth: data['isTrueNorth'] == true,
    );
  }

  @override
  Future<bool> openAppSettings() async =>
      await _methods.invokeMethod<bool>('openAppSettings') ?? false;

  @override
  Future<bool> openLocationSettings() async =>
      await _methods.invokeMethod<bool>('openLocationSettings') ?? false;

  Future<GpsPositionResult> _decodeError(PlatformException error) async =>
      switch (error.code) {
        'PERMISSION_DENIED' => GpsPositionPermissionDenied(
          await checkPermission(),
        ),
        'SERVICE_DISABLED' => const GpsPositionServiceDisabled(),
        'TIMEOUT' => const GpsPositionTimeout(),
        _ => GpsPositionUnavailable(error.message ?? error.code),
      };

  static GpsPermissionStatus _decodeStatus(String? value) => switch (value) {
    'granted' => const GpsPermissionGranted(),
    'grantedApproximate' => const GpsPermissionGrantedApproximate(),
    'deniedForever' => const GpsPermissionDeniedForever(),
    _ => const GpsPermissionDenied(),
  };
}
