import 'dart:async';

import '../geo/geo_calculator.dart';
import 'gps_position.dart';
import 'gps_position_result.dart';
import 'gps_settings.dart';

/// One subscriber of `GpsLocator.watchPosition`. Internal.
///
/// The platform runs a single location stream with the most demanding
/// settings of all subscribers; each watcher then drops the positions its
/// own [settings] do not need.
final class GpsPositionWatcher {
  /// Creates a watcher that delivers into [controller].
  GpsPositionWatcher({required this.settings, required this.controller});

  /// What this subscriber asked for.
  final GpsSettings settings;

  /// Stream returned to the subscriber.
  final StreamController<GpsPositionResult> controller;

  /// Set when the subscriber cancels, even before it was registered.
  bool isCancelled = false;

  GpsPosition? _lastDelivered;

  /// Delivers [position] if it is far enough in time and distance from the
  /// previous one.
  void deliverPosition(GpsPosition position) {
    if (!_accepts(position)) return;
    _lastDelivered = position;
    controller.add(GpsPositionFound(position));
  }

  /// Delivers a non-position result (errors, service changes) unfiltered.
  void deliverResult(GpsPositionResult result) => controller.add(result);

  bool _accepts(GpsPosition position) {
    final last = _lastDelivered;
    if (last == null) return true;
    final elapsed = position.timestamp.difference(last.timestamp);
    // 10 % tolerance: platforms deliver at roughly, not exactly, the
    // requested interval.
    if (elapsed < settings.interval * 0.9) return false;
    if (settings.distanceFilterMeters <= 0) return true;
    return GeoCalculator.haversine(last.coordinate, position.coordinate) >=
        settings.distanceFilterMeters;
  }
}
