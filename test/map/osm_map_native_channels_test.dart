// Native channels are not used on the web.
@TestOn('vm')
library;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_geoatlas/src/gps/platform/gps_method_channel_platform.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/test_map.dart';

/// The whole stack against simulated native code: binary messages on the
/// real channel names, as the Kotlin and Swift sides send them.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const methods = MethodChannel(GpsMethodChannelPlatform.methodChannelName);
  const codec = StandardMethodCodec();
  late OsmMapController controller;
  late List<String> calls;
  var permission = 'granted';

  Future<void> sendPosition(Map<String, Object?> position) =>
      messenger.handlePlatformMessage(
        GpsMethodChannelPlatform.eventChannelName,
        codec.encodeSuccessEnvelope(position),
        (_) {},
      );

  Future<void> sendError(String code) => messenger.handlePlatformMessage(
    GpsMethodChannelPlatform.eventChannelName,
    codec.encodeErrorEnvelope(code: code, message: 'native'),
    (_) {},
  );

  setUp(() {
    controller = OsmMapController();
    calls = [];
    permission = 'granted';
    GpsPlatform.instance = GpsMethodChannelPlatform();
    messenger.setMockMethodCallHandler(methods, (call) async {
      calls.add(call.method);
      return switch (call.method) {
        'isLocationServiceEnabled' => true,
        'checkPermission' || 'requestPermission' => permission,
        'isCompassAvailable' => false,
        'getAppIdentifier' => 'com.example.test',
        _ => null,
      };
    });
    messenger.setMockMessageHandler(GpsMethodChannelPlatform.eventChannelName, (
      message,
    ) async {
      calls.add('gps ${codec.decodeMethodCall(message).method}');
      return codec.encodeSuccessEnvelope(null);
    });
  });

  tearDown(() async {
    await GpsLocator.instance.reset();
    messenger
      ..setMockMethodCallHandler(methods, null)
      ..setMockMessageHandler(GpsMethodChannelPlatform.eventChannelName, null);
    controller.dispose();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  Future<void> pumpSimpleMap(WidgetTester tester) async {
    tester.view
      ..physicalSize = TestMap.size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: OsmMap.simple(
          controller: controller,
          tileServer: OsmTileServer.openStreetMap(userAgent: 'test'),
        ),
      ),
    );
    await settle(tester);
  }

  testWidgets('native positions move the map to the user', (tester) async {
    await pumpSimpleMap(tester);
    expect(calls, containsAll(['checkPermission', 'gps listen']));

    await sendPosition({
      'latitude': 48.8566,
      'longitude': 2.3522,
      'accuracy': 8.0,
      'timestampMs': 1767225600000,
    });
    await settle(tester);
    expect(controller.center.latitude, closeTo(48.8566, 1e-6));
    expect(controller.zoom, 16);
    expect(GpsLocator.instance.lastPosition!.accuracyMeters, 8);
  });

  testWidgets('malformed native data is ignored, not crashing', (tester) async {
    await pumpSimpleMap(tester);
    await sendPosition({'latitude': 'evil', 'longitude': double.nan});
    await settle(tester);
    expect(GpsLocator.instance.lastPosition, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a native "location off" error shows the banner', (tester) async {
    await pumpSimpleMap(tester);
    await sendError('SERVICE_DISABLED');
    await settle(tester);
    expect(controller.issues.value, contains(const OsmMapLocationDisabled()));
    expect(
      find.text(const OsmMapStatusMessages().locationDisabled),
      findsOneWidget,
    );
  });

  testWidgets('a denied permission never starts the native GPS', (
    tester,
  ) async {
    permission = 'deniedForever';
    await pumpSimpleMap(tester);
    expect(calls, isNot(contains('gps listen')));
    expect(
      find.text(const OsmMapStatusMessages().noPermissionForever),
      findsOneWidget,
    );
  });

  testWidgets('removing the map stops the native GPS', (tester) async {
    await pumpSimpleMap(tester);
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
    expect(calls.last, 'gps cancel');
  });
}
