import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_geoatlas/src/gps/platform/gps_method_channel_platform.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const methods = MethodChannel(GpsMethodChannelPlatform.methodChannelName);
  const updates = EventChannel(GpsMethodChannelPlatform.eventChannelName);

  tearDown(() {
    messenger.setMockMethodCallHandler(methods, null);
    messenger.setMockStreamHandler(updates, null);
  });

  test(
    'G1 cancelling while a stream error is decoded does not throw',
    () async {
      messenger.setMockMethodCallHandler(methods, (call) async {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        return 'denied';
      });
      messenger.setMockStreamHandler(
        updates,
        MockStreamHandler.inline(
          onListen: (arguments, sink) {
            sink.error(code: 'PERMISSION_DENIED');
          },
        ),
      );
      final platform = GpsMethodChannelPlatform();
      final errors = <Object>[];
      await runZonedGuarded(() async {
        final sub = platform
            .positionUpdates(const GpsSettings())
            .listen((_) {});
        // The listener goes away while the error is being decoded
        // (checkPermission round trip), e.g. the map is closed.
        await Future<void>.delayed(const Duration(milliseconds: 2));
        await sub.cancel();
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }, (error, _) => errors.add(error));
      expect(errors, isEmpty);
    },
  );

  test('G2 an error result keeps its place before the next position', () async {
    messenger.setMockMethodCallHandler(methods, (call) async {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      return 'denied';
    });
    messenger.setMockStreamHandler(
      updates,
      MockStreamHandler.inline(
        onListen: (arguments, sink) {
          sink
            ..error(code: 'PERMISSION_DENIED')
            ..success({'latitude': 1.0, 'longitude': 2.0});
        },
      ),
    );
    final platform = GpsMethodChannelPlatform();
    final received = <GpsPositionResult>[];
    final sub = platform
        .positionUpdates(const GpsSettings())
        .listen(received.add);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await sub.cancel();
    expect(received.map((r) => r.runtimeType).toList(), [
      GpsPositionPermissionDenied,
      GpsPositionFound,
    ]);
  });

  test('R2 a failing error decode does not stop later positions', () async {
    messenger.setMockMethodCallHandler(methods, (call) async {
      throw PlatformException(code: 'BROKEN');
    });
    messenger.setMockStreamHandler(
      updates,
      MockStreamHandler.inline(
        onListen: (arguments, sink) {
          sink
            ..error(code: 'PERMISSION_DENIED')
            ..success({'latitude': 1.0, 'longitude': 2.0});
        },
      ),
    );
    final received = <GpsPositionResult>[];
    final sub = GpsMethodChannelPlatform()
        .positionUpdates(const GpsSettings())
        .listen(received.add);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await sub.cancel();
    expect(received.map((r) => r.runtimeType).toList(), [
      GpsPositionUnavailable,
      GpsPositionFound,
    ]);
  });
}
