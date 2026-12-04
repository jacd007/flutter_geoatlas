import 'dart:async';

import 'gps_heading.dart';
import 'platform/gps_platform.dart';

/// The device compass: which way the phone is pointing.
///
/// ```dart
/// if (await GpsCompass.isAvailable()) {
///   GpsCompass.watchHeading().listen((heading) => print(heading.degrees));
/// }
/// ```
///
/// Available on Android and iOS devices with a magnetometer and in mobile
/// browsers. Not available on macOS or simulators. Readings follow the
/// screen orientation, so "up" on screen is the heading.
abstract final class GpsCompass {
  /// Whether this device has a compass. On the web it only says whether the
  /// browser supports orientation events: desktop browsers usually return
  /// `true` but never send readings.
  static Future<bool> isAvailable() async {
    try {
      return await GpsPlatform.instance.isCompassAvailable();
    } on Object {
      return false;
    }
  }

  /// Asks the browser for motion sensor access. Only Safari on iOS needs
  /// it, and only from a user gesture (a button tap). Elsewhere it returns
  /// `true` at once.
  static Future<bool> requestPermission() async {
    try {
      return await GpsPlatform.instance.requestCompassPermission();
    } on Object {
      return false;
    }
  }

  /// Heading updates while listened to; the sensor stops when the
  /// subscription is cancelled. Emits nothing (and closes) when there is no
  /// compass.
  static Stream<GpsHeading> watchHeading() async* {
    if (!await isAvailable()) return;
    yield* GpsPlatform.instance.compassUpdates();
  }
}
