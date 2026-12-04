import 'package:flutter/services.dart';
import 'package:flutter_geoatlas/flutter_geoatlas.dart';
// Internal classes, tested directly.
import 'package:flutter_geoatlas/src/gps/platform/gps_method_channel_platform.dart';
import 'package:flutter_geoatlas/src/gps/platform/gps_position_codec.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const methods = MethodChannel(GpsMethodChannelPlatform.methodChannelName);
  final platform = GpsMethodChannelPlatform();
  final calls = <MethodCall>[];

  void answer(Object? Function(MethodCall call) handler) {
    messenger.setMockMethodCallHandler(methods, (call) async {
      calls.add(call);
      return handler(call);
    });
  }

  setUp(calls.clear);
  tearDown(() => messenger.setMockMethodCallHandler(methods, null));

  final validMap = <String, Object?>{
    'latitude': 40.4168,
    'longitude': -3.7038,
    'accuracy': 4.5,
    'altitude': 650.0,
    'altitudeAccuracy': 3.0,
    'heading': 370.0,
    'headingAccuracy': 10.0,
    'speed': 1.2,
    'speedAccuracy': 0.5,
    'timestampMs': 1767225600000,
    'isMocked': true,
  };

  group('GpsPositionCodec', () {
    test('decodes every field', () {
      final position = GpsPositionCodec.decode(validMap)!;
      expect(position.coordinate, const GeoLatLng(40.4168, -3.7038));
      expect(position.accuracyMeters, 4.5);
      expect(position.altitudeMeters, 650);
      expect(position.headingDegrees, 10); // wrapped from 370
      expect(position.speedMetersPerSecond, 1.2);
      expect(position.timestamp, DateTime.utc(2026));
      expect(position.isMocked, isTrue);
    });

    test('rejects missing, non-numeric or out-of-range coordinates', () {
      expect(GpsPositionCodec.decode(null), isNull);
      expect(GpsPositionCodec.decode('40,-3'), isNull);
      expect(GpsPositionCodec.decode({'latitude': 40}), isNull);
      expect(
        GpsPositionCodec.decode({'latitude': '40', 'longitude': -3}),
        isNull,
      );
      expect(
        GpsPositionCodec.decode({'latitude': 91.0, 'longitude': 0.0}),
        isNull,
      );
      expect(
        GpsPositionCodec.decode({'latitude': double.nan, 'longitude': 0.0}),
        isNull,
      );
    });

    test('ignores timestamps DateTime cannot represent', () {
      final position = GpsPositionCodec.decode({
        'latitude': 1.0,
        'longitude': 2.0,
        'timestampMs': 1e300,
      });
      expect(position, isNotNull);
      expect(position!.timestamp.year, greaterThan(2000));
    });

    test('drops invalid optional values instead of failing', () {
      final position = GpsPositionCodec.decode({
        'latitude': 1.0,
        'longitude': 2.0,
        'accuracy': -1.0,
        'heading': -1.0,
        'speed': double.infinity,
        'altitudeAccuracy': 0.0,
        'isMocked': 'yes',
      })!;
      expect(position.accuracyMeters, 0);
      expect(position.headingDegrees, isNull);
      expect(position.speedMetersPerSecond, isNull);
      expect(position.altitudeAccuracyMeters, isNull);
      expect(position.isMocked, isFalse);
    });
  });

  group('GpsMethodChannelPlatform', () {
    test('decodes permission names', () async {
      for (final entry in {
        'granted': const GpsPermissionGranted(),
        'grantedApproximate': const GpsPermissionGrantedApproximate(),
        'denied': const GpsPermissionDenied(),
        'deniedForever': const GpsPermissionDeniedForever(),
        'garbage': const GpsPermissionDenied(),
      }.entries) {
        answer((_) => entry.key);
        expect(await platform.checkPermission(), entry.value);
      }
    });

    test('sends accuracy and timeout and decodes the position', () async {
      answer((_) => validMap);
      final result = await platform.getCurrentPosition(
        accuracy: GpsAccuracy.best,
        timeout: const Duration(seconds: 7),
      );
      expect(result, isA<GpsPositionFound>());
      expect(calls.single.method, 'getCurrentPosition');
      expect(calls.single.arguments, {'accuracy': 'best', 'timeoutMs': 7000});
    });

    test('maps platform error codes to results', () async {
      Future<GpsPositionResult> failWith(String code) {
        answer((call) {
          if (call.method == 'checkPermission') return 'deniedForever';
          throw PlatformException(code: code, message: 'detail');
        });
        return platform.getCurrentPosition(
          accuracy: GpsAccuracy.high,
          timeout: const Duration(seconds: 1),
        );
      }

      expect(await failWith('TIMEOUT'), const GpsPositionTimeout());
      expect(
        await failWith('SERVICE_DISABLED'),
        const GpsPositionServiceDisabled(),
      );
      expect(
        await failWith('PERMISSION_DENIED'),
        const GpsPositionPermissionDenied(GpsPermissionDeniedForever()),
      );
      expect(
        await failWith('SOMETHING_ELSE'),
        const GpsPositionUnavailable('detail'),
      );
    });

    test('a malformed position becomes Unavailable', () async {
      answer((_) => {'latitude': 'x'});
      expect(
        await platform.getCurrentPosition(
          accuracy: GpsAccuracy.high,
          timeout: const Duration(seconds: 1),
        ),
        isA<GpsPositionUnavailable>(),
      );
    });

    test('other permission errors return the current status', () async {
      answer((call) {
        if (call.method == 'checkPermission') return 'denied';
        throw PlatformException(code: 'ALREADY_REQUESTING');
      });
      expect(await platform.requestPermission(), const GpsPermissionDenied());
    });

    test('missing Info.plist description becomes a clear StateError', () {
      answer((_) => throw PlatformException(code: 'MISSING_USAGE_DESCRIPTION'));
      expect(platform.requestPermission(), throwsStateError);
    });

    test('streams positions and errors from the event channel', () async {
      const codec = StandardMethodCodec();
      Object? listenArguments;
      messenger.setMockMessageHandler(
        GpsMethodChannelPlatform.eventChannelName,
        (message) async {
          final call = codec.decodeMethodCall(message);
          if (call.method == 'listen') {
            listenArguments = call.arguments;
            Future<void> send(ByteData data) => messenger.handlePlatformMessage(
              GpsMethodChannelPlatform.eventChannelName,
              data,
              (_) {},
            );
            await send(codec.encodeSuccessEnvelope(validMap));
            await send(codec.encodeSuccessEnvelope({'latitude': 'bad'}));
            await send(codec.encodeErrorEnvelope(code: 'SERVICE_DISABLED'));
          }
          return codec.encodeSuccessEnvelope(null);
        },
      );
      addTearDown(
        () => messenger.setMockMessageHandler(
          GpsMethodChannelPlatform.eventChannelName,
          null,
        ),
      );

      final results = <GpsPositionResult>[];
      final subscription = platform
          .positionUpdates(
            const GpsSettings(
              accuracy: GpsAccuracy.medium,
              distanceFilterMeters: 10,
              interval: Duration(seconds: 3),
            ),
          )
          .listen(results.add);
      await pumpEventQueue();

      expect(listenArguments, {
        'accuracy': 'medium',
        'distanceFilterMeters': 10.0,
        'intervalMs': 3000,
      });
      expect(results, [
        GpsPositionFound(GpsPositionCodec.decode(validMap)!),
        const GpsPositionServiceDisabled(),
      ]);
      await subscription.cancel();
    });
  });
}
