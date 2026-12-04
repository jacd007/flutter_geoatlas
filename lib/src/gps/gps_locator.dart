import 'dart:async';

import 'package:flutter/foundation.dart' show visibleForTesting;

import 'gps_accuracy.dart';
import 'gps_permission.dart';
import 'gps_permission_status.dart';
import 'gps_position.dart';
import 'gps_position_result.dart';
import 'gps_position_watcher.dart';
import 'gps_settings.dart';
import 'platform/gps_platform.dart';

/// Reads the device location: one fix, the cached last fix, or a
/// continuous stream.
///
/// ```dart
/// // One position, asking for permission if needed:
/// final result = await GpsLocator.instance.getCurrentPosition();
///
/// // Continuous updates; cancel the subscription to stop the GPS:
/// final subscription = GpsLocator.instance.watchPosition().listen((result) {
///   if (result case GpsPositionFound(:final position)) {
///     print(position.accuracyMeters);
///   }
/// });
/// ```
///
/// Any number of [watchPosition] streams can be open at once. They share a
/// single platform stream running with the most demanding settings, and
/// each stream only receives the positions its own [GpsSettings] ask for.
/// The location hardware stops as soon as the last stream is cancelled.
final class GpsLocator {
  GpsLocator._();

  /// The shared locator.
  static final GpsLocator instance = GpsLocator._();

  final Set<GpsPositionWatcher> _watchers = {};
  StreamSubscription<GpsPositionResult>? _platformSubscription;
  GpsSettings? _activeSettings;
  GpsPosition? _lastPosition;

  /// Most recent position received by this locator in this session, or
  /// `null`. Synchronous; unlike [getLastKnownPosition] it never asks the
  /// platform.
  GpsPosition? get lastPosition => _lastPosition;

  /// Whether the location hardware is running for a [watchPosition] stream.
  bool get isWatching => _platformSubscription != null;

  /// One fresh position.
  ///
  /// When [requestPermission] is `true` (the default) and the app has not
  /// been allowed yet, the system dialog is shown first. Every outcome,
  /// including a missing permission or a timeout, is a [GpsPositionResult];
  /// only setup mistakes throw (see [GpsPermission.request]).
  Future<GpsPositionResult> getCurrentPosition({
    GpsAccuracy accuracy = GpsAccuracy.high,
    Duration timeout = const Duration(seconds: 20),
    bool requestPermission = true,
  }) async {
    final blocked = await _permissionBlock(requestPermission);
    if (blocked != null) return blocked;
    final result = await GpsPlatform.instance.getCurrentPosition(
      accuracy: accuracy,
      timeout: timeout,
    );
    if (result case GpsPositionFound(:final position)) {
      _lastPosition = position;
    }
    return result;
  }

  /// The fix the system already has cached, returned immediately. It may
  /// be minutes or hours old: check [GpsPosition.timestamp]. Returns `null`
  /// when there is none or location is not allowed. Never shows a dialog.
  Future<GpsPosition?> getLastKnownPosition() async {
    final status = await GpsPermission.check();
    if (!status.isGranted) return null;
    return GpsPlatform.instance.getLastKnownPosition();
  }

  /// Continuous position updates following [settings].
  ///
  /// The location hardware starts when the stream is listened to and stops
  /// when the subscription is cancelled. When permission is missing (after
  /// asking, if [requestPermission] is `true`) the stream emits one
  /// [GpsPositionPermissionDenied] or [GpsPositionServiceDisabled] and
  /// closes. Errors while running (for example location turned off) are
  /// emitted as results and the stream stays open, resuming when the
  /// problem is fixed.
  Stream<GpsPositionResult> watchPosition({
    GpsSettings settings = const GpsSettings(),
    bool requestPermission = true,
  }) {
    late final GpsPositionWatcher watcher;
    late final StreamController<GpsPositionResult> controller;
    controller = StreamController<GpsPositionResult>(
      onListen: () => _start(watcher, requestPermission),
      onCancel: () {
        _stop(watcher);
        // Not awaited: the done future only completes after onCancel returns.
        unawaited(controller.close());
      },
    );
    watcher = GpsPositionWatcher(settings: settings, controller: controller);
    return controller.stream;
  }

  /// Stops every stream and forgets [lastPosition]. For tests.
  @visibleForTesting
  Future<void> reset() async {
    for (final watcher in _watchers) {
      watcher.isCancelled = true;
      unawaited(watcher.controller.close());
    }
    _watchers.clear();
    await _platformSubscription?.cancel();
    _platformSubscription = null;
    _activeSettings = null;
    _lastPosition = null;
  }

  Future<void> _start(
    GpsPositionWatcher watcher,
    bool requestPermission,
  ) async {
    final blocked = await _permissionBlock(requestPermission);
    if (watcher.isCancelled) return;
    if (blocked != null) {
      watcher.deliverResult(blocked);
      await watcher.controller.close();
      return;
    }
    _watchers.add(watcher);
    _syncPlatformStream();
  }

  void _stop(GpsPositionWatcher watcher) {
    watcher.isCancelled = true;
    if (_watchers.remove(watcher)) _syncPlatformStream();
  }

  /// Starts, restarts or stops the platform stream so it matches the most
  /// demanding settings of the current watchers.
  void _syncPlatformStream() {
    if (_watchers.isEmpty) {
      unawaited(_platformSubscription?.cancel());
      _platformSubscription = null;
      _activeSettings = null;
      return;
    }
    final wanted = _watchers
        .map((watcher) => watcher.settings)
        .reduce((a, b) => a.mostDemanding(b));
    if (wanted == _activeSettings && _platformSubscription != null) return;
    unawaited(_platformSubscription?.cancel());
    _activeSettings = wanted;
    _platformSubscription = GpsPlatform.instance
        .positionUpdates(wanted)
        .listen(_onPlatformResult);
  }

  void _onPlatformResult(GpsPositionResult result) {
    final watchers = List.of(_watchers);
    if (result case GpsPositionFound(:final position)) {
      _lastPosition = position;
      for (final watcher in watchers) {
        watcher.deliverPosition(position);
      }
    } else {
      for (final watcher in watchers) {
        watcher.deliverResult(result);
      }
    }
  }

  /// Result that blocks location access, or `null` when it is allowed.
  Future<GpsPositionResult?> _permissionBlock(bool requestPermission) async {
    final status = requestPermission
        ? await GpsPermission.ensureGranted()
        : await GpsPermission.check();
    return switch (status) {
      GpsPermissionGranted() || GpsPermissionGrantedApproximate() => null,
      GpsServiceDisabled() => const GpsPositionServiceDisabled(),
      GpsPermissionDenied() ||
      GpsPermissionDeniedForever() => GpsPositionPermissionDenied(status),
    };
  }
}
