import 'package:flutter/services.dart';
import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_geoatlas/src/gps/platform/gps_method_channel_platform.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_gps_platform.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('no compass: unavailable and an empty stream', () async {
    GpsPlatform.instance = FakeGpsPlatform();
    expect(await GpsCompass.isAvailable(), isFalse);
    expect(await GpsCompass.watchHeading().toList(), isEmpty);
  });

  test('streams headings when available', () async {
    final platform = FakeGpsPlatform()..compassAvailable = true;
    GpsPlatform.instance = platform;
    final first = GpsCompass.watchHeading().first;
    await pumpEventQueue();
    platform.compass.add(const GpsHeading(degrees: 42, isTrueNorth: true));
    expect(await first, const GpsHeading(degrees: 42, isTrueNorth: true));
  });

  test(
    'a missing native plugin means no compass',
    () async {
      GpsPlatform.instance = GpsMethodChannelPlatform();
      expect(await GpsCompass.isAvailable(), isFalse);
    },
    // Native channels are not used on the web.
    testOn: 'vm',
  );

  test('native headings are validated', () {
    expect(
      GpsMethodChannelPlatform.decodeHeading({
        'degrees': 370.0,
        'accuracy': 5.0,
        'isTrueNorth': true,
      }),
      const GpsHeading(degrees: 10, accuracyDegrees: 5, isTrueNorth: true),
    );
    expect(
      GpsMethodChannelPlatform.decodeHeading({'degrees': 'north'}),
      isNull,
    );
    expect(
      GpsMethodChannelPlatform.decodeHeading({'degrees': double.nan}),
      isNull,
    );
    expect(
      GpsMethodChannelPlatform.decodeHeading({
        'degrees': 1.0,
        'accuracy': -1.0,
      })!.accuracyDegrees,
      isNull,
    );
  });

  test('method channel asks the native side', () async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const channel = MethodChannel(GpsMethodChannelPlatform.methodChannelName);
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => call.method == 'isCompassAvailable',
    );
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    GpsPlatform.instance = GpsMethodChannelPlatform();
    expect(await GpsCompass.isAvailable(), isTrue);
  });
}
