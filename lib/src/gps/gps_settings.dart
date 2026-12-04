import 'package:flutter/foundation.dart' show immutable;

import 'gps_accuracy.dart';

/// How a location stream should behave: precision, minimum movement and
/// minimum time between updates.
///
/// ```dart
/// GpsLocator.instance.watchPosition(
///   settings: const GpsSettings(
///     accuracy: GpsAccuracy.best,
///     distanceFilterMeters: 5,
///     interval: Duration(seconds: 2),
///   ),
/// );
/// ```
@immutable
final class GpsSettings {
  /// Creates stream settings.
  const GpsSettings({
    this.accuracy = GpsAccuracy.high,
    this.distanceFilterMeters = 0,
    this.interval = const Duration(seconds: 1),
  }) : assert(
         distanceFilterMeters >= 0,
         'distanceFilterMeters must not be negative',
       );

  /// Requested precision.
  final GpsAccuracy accuracy;

  /// Minimum movement in meters before a new position is delivered.
  /// `0` delivers every update.
  final double distanceFilterMeters;

  /// Minimum time between two delivered positions.
  final Duration interval;

  /// Settings that satisfy both this and [other]: the higher accuracy, the
  /// smaller distance filter and the shorter interval.
  GpsSettings mostDemanding(GpsSettings other) => GpsSettings(
    accuracy: accuracy.index >= other.accuracy.index
        ? accuracy
        : other.accuracy,
    distanceFilterMeters: distanceFilterMeters < other.distanceFilterMeters
        ? distanceFilterMeters
        : other.distanceFilterMeters,
    interval: interval < other.interval ? interval : other.interval,
  );

  @override
  bool operator ==(Object other) =>
      other is GpsSettings &&
      other.accuracy == accuracy &&
      other.distanceFilterMeters == distanceFilterMeters &&
      other.interval == interval;

  @override
  int get hashCode => Object.hash(accuracy, distanceFilterMeters, interval);

  @override
  String toString() =>
      'GpsSettings(accuracy: ${accuracy.name}, '
      'distanceFilterMeters: $distanceFilterMeters, interval: $interval)';
}
