import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import '../gps_accuracy.dart';
import '../gps_heading.dart';
import '../gps_permission_status.dart';
import '../gps_position.dart';
import '../gps_position_result.dart';
import '../gps_settings.dart';
import 'gps_platform.dart';
import 'gps_position_codec.dart';

/// [GpsPlatform] backed by the browser Geolocation API
/// (`navigator.geolocation`), called through `dart:js_interop`.
///
/// Browsers only expose location on secure pages (HTTPS or localhost). They
/// cannot open system settings, and most desktop browsers give no heading or
/// speed.
final class GpsWebPlatform extends GpsPlatform {
  /// Creates the platform.
  GpsWebPlatform();

  // W3C GeolocationPositionError codes.
  static const int _permissionDeniedCode = 1;
  static const int _timeoutCode = 3;

  JSObject? get _navigator =>
      globalContext.getProperty<JSObject?>('navigator'.toJS);

  JSObject? get _geolocation =>
      _navigator?.getProperty<JSObject?>('geolocation'.toJS);

  bool get _isSecureContext =>
      globalContext.getProperty<JSBoolean?>('isSecureContext'.toJS)?.toDart ??
      true;

  @override
  Future<bool> isLocationServiceEnabled() async =>
      _isSecureContext && _geolocation != null;

  @override
  Future<GpsPermissionStatus> checkPermission() async =>
      await _queryPermission() ?? const GpsPermissionDenied();

  @override
  Future<GpsPermissionStatus> requestPermission() async {
    final current = await _queryPermission();
    if (current != null && current is! GpsPermissionDenied) return current;
    // Browsers have no "ask" call: requesting a position shows the prompt.
    final result = await getCurrentPosition(
      accuracy: GpsAccuracy.low,
      timeout: const Duration(minutes: 1),
    );
    final after = await _queryPermission();
    if (after != null) return after;
    return switch (result) {
      GpsPositionPermissionDenied() => const GpsPermissionDeniedForever(),
      _ => const GpsPermissionGranted(),
    };
  }

  @override
  Future<GpsPositionResult> getCurrentPosition({
    required GpsAccuracy accuracy,
    required Duration timeout,
  }) => _singleFix(
    accuracy: accuracy,
    timeout: timeout,
    maximumAge: Duration.zero,
  );

  @override
  Future<GpsPosition?> getLastKnownPosition() async {
    // A zero timeout with an unlimited maximum age returns the browser's
    // cached fix immediately, or fails with TIMEOUT when there is none.
    final result = await _singleFix(
      accuracy: GpsAccuracy.low,
      timeout: Duration.zero,
      maximumAge: const Duration(days: 365),
    );
    return result is GpsPositionFound ? result.position : null;
  }

  @override
  Stream<GpsPositionResult> positionUpdates(GpsSettings settings) {
    late final StreamController<GpsPositionResult> controller;
    int? watchId;
    controller = StreamController<GpsPositionResult>(
      onListen: () {
        final geolocation = _geolocation;
        if (geolocation == null || !_isSecureContext) {
          controller.add(const GpsPositionServiceDisabled());
          return;
        }
        watchId = geolocation
            .callMethod<JSNumber>(
              'watchPosition'.toJS,
              ((JSObject position) {
                final decoded = _decodePosition(position);
                if (decoded != null) controller.add(GpsPositionFound(decoded));
              }).toJS,
              ((JSObject error) {
                controller.add(_decodeError(error));
              }).toJS,
              _options(settings.accuracy, null, Duration.zero),
            )
            .toDartInt;
      },
      onCancel: () {
        final id = watchId;
        if (id != null) {
          _geolocation?.callMethod<JSAny?>('clearWatch'.toJS, id.toJS);
        }
        // Not awaited: the done future only completes after onCancel returns.
        unawaited(controller.close());
      },
    );
    return controller.stream;
  }

  @override
  Future<bool> isCompassAvailable() async =>
      globalContext.hasProperty('DeviceOrientationEvent'.toJS).toDart;

  @override
  Future<bool> requestCompassPermission() async {
    final constructor = globalContext.getProperty<JSObject?>(
      'DeviceOrientationEvent'.toJS,
    );
    if (constructor == null) return false;
    // Only Safari on iOS has (and needs) this call.
    if (!constructor.hasProperty('requestPermission'.toJS).toDart) return true;
    try {
      final answer = await constructor
          .callMethod<JSPromise<JSString>>('requestPermission'.toJS)
          .toDart;
      return answer.toDart == 'granted';
    } on Object {
      return false;
    }
  }

  @override
  Stream<GpsHeading> compassUpdates() {
    late final StreamController<GpsHeading> controller;
    JSFunction? handler;
    String? eventName;
    controller = StreamController<GpsHeading>(
      onListen: () {
        // Chrome on Android reports absolute (north-based) angles in
        // deviceorientationabsolute; Safari adds webkitCompassHeading to
        // deviceorientation.
        final absolute = globalContext
            .hasProperty('ondeviceorientationabsolute'.toJS)
            .toDart;
        final name = absolute
            ? 'deviceorientationabsolute'
            : 'deviceorientation';
        eventName = name;
        final listener = ((JSObject event) {
          final heading = _decodeOrientation(event, absolute);
          if (heading != null) controller.add(heading);
        }).toJS;
        handler = listener;
        globalContext.callMethod<JSAny?>(
          'addEventListener'.toJS,
          name.toJS,
          listener,
        );
      },
      onCancel: () {
        final listener = handler;
        final name = eventName;
        if (listener != null && name != null) {
          globalContext.callMethod<JSAny?>(
            'removeEventListener'.toJS,
            name.toJS,
            listener,
          );
        }
        // Not awaited: the done future only completes after onCancel returns.
        unawaited(controller.close());
      },
    );
    return controller.stream;
  }

  GpsHeading? _decodeOrientation(JSObject event, bool absoluteEvent) {
    double? read(String key) {
      final value = event.getProperty<JSNumber?>(key.toJS)?.toDartDouble;
      return value != null && value.isFinite ? value : null;
    }

    double? degrees;
    double? accuracy;
    final webkit = read('webkitCompassHeading');
    if (webkit != null) {
      degrees = webkit;
      final webkitAccuracy = read('webkitCompassAccuracy');
      accuracy = webkitAccuracy != null && webkitAccuracy >= 0
          ? webkitAccuracy
          : null;
    } else {
      final isAbsolute =
          absoluteEvent ||
          (event.getProperty<JSBoolean?>('absolute'.toJS)?.toDart ?? false);
      final alpha = read('alpha');
      // alpha grows counter-clockwise; compass headings grow clockwise.
      if (isAbsolute && alpha != null) degrees = 360 - alpha;
    }
    if (degrees == null) return null;
    return GpsHeading(
      degrees: (degrees + _screenAngle()) % 360,
      accuracyDegrees: accuracy,
    );
  }

  /// Screen rotation in degrees, so the heading follows what is "up" on
  /// screen.
  double _screenAngle() {
    final orientation = globalContext
        .getProperty<JSObject?>('screen'.toJS)
        ?.getProperty<JSObject?>('orientation'.toJS);
    return orientation?.getProperty<JSNumber?>('angle'.toJS)?.toDartDouble ?? 0;
  }

  @override
  Future<bool> openAppSettings() async => false;

  @override
  Future<bool> openLocationSettings() async => false;

  Future<GpsPositionResult> _singleFix({
    required GpsAccuracy accuracy,
    required Duration timeout,
    required Duration maximumAge,
  }) {
    final geolocation = _geolocation;
    if (geolocation == null || !_isSecureContext) {
      return Future.value(const GpsPositionServiceDisabled());
    }
    final completer = Completer<GpsPositionResult>();
    geolocation.callMethod<JSAny?>(
      'getCurrentPosition'.toJS,
      ((JSObject position) {
        if (completer.isCompleted) return;
        final decoded = _decodePosition(position);
        completer.complete(
          decoded == null
              ? const GpsPositionUnavailable('Malformed position from browser')
              : GpsPositionFound(decoded),
        );
      }).toJS,
      ((JSObject error) {
        if (!completer.isCompleted) completer.complete(_decodeError(error));
      }).toJS,
      _options(accuracy, timeout, maximumAge),
    );
    return completer.future;
  }

  Future<GpsPermissionStatus?> _queryPermission() async {
    if (!_isSecureContext || _geolocation == null) {
      return const GpsServiceDisabled();
    }
    final permissions = _navigator?.getProperty<JSObject?>('permissions'.toJS);
    if (permissions == null) return null; // Older Safari.
    try {
      final descriptor = JSObject()
        ..setProperty('name'.toJS, 'geolocation'.toJS);
      final status = await permissions
          .callMethod<JSPromise<JSObject>>('query'.toJS, descriptor)
          .toDart;
      return switch (status.getProperty<JSString?>('state'.toJS)?.toDart) {
        'granted' => const GpsPermissionGranted(),
        // The browser will not prompt again; the user must change it in the
        // site settings.
        'denied' => const GpsPermissionDeniedForever(),
        _ => const GpsPermissionDenied(),
      };
    } on Object {
      return null;
    }
  }

  JSObject _options(
    GpsAccuracy accuracy,
    Duration? timeout,
    Duration maximumAge,
  ) {
    final options = JSObject()
      ..setProperty('enableHighAccuracy'.toJS, accuracy.isPrecise.toJS)
      ..setProperty('maximumAge'.toJS, maximumAge.inMilliseconds.toJS);
    if (timeout != null) {
      options.setProperty('timeout'.toJS, timeout.inMilliseconds.toJS);
    }
    return options;
  }

  GpsPositionResult _decodeError(JSObject error) {
    final code = error.getProperty<JSNumber?>('code'.toJS)?.toDartInt;
    return switch (code) {
      _permissionDeniedCode => const GpsPositionPermissionDenied(
        GpsPermissionDeniedForever(),
      ),
      _timeoutCode => const GpsPositionTimeout(),
      _ => GpsPositionUnavailable(
        error.getProperty<JSString?>('message'.toJS)?.toDart,
      ),
    };
  }

  GpsPosition? _decodePosition(JSObject position) {
    final coords = position.getProperty<JSObject?>('coords'.toJS);
    if (coords == null) return null;
    double? read(String key) =>
        coords.getProperty<JSNumber?>(key.toJS)?.toDartDouble;
    return GpsPositionCodec.decode(<String, Object?>{
      'latitude': read('latitude'),
      'longitude': read('longitude'),
      'accuracy': read('accuracy'),
      'altitude': read('altitude'),
      'altitudeAccuracy': read('altitudeAccuracy'),
      'heading': read('heading'),
      'speed': read('speed'),
      'timestampMs': position
          .getProperty<JSNumber?>('timestamp'.toJS)
          ?.toDartDouble,
    });
  }
}
