// The User-Agent is only built on native platforms; browsers set their own.
@TestOn('vm')
library;

import 'package:flutter/services.dart';
import 'package:flutter_geoatlas/src/tiles/osm_user_agent.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel('flutter_geoatlas/methods');

  void answer(Object? appId) => messenger.setMockMethodCallHandler(
    channel,
    (call) async => call.method == 'getAppIdentifier' ? appId : null,
  );

  setUp(OsmUserAgent.reset);
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('starts with the app id', () async {
    answer('com.example.maps');
    expect(
      await OsmUserAgent.resolve(),
      'com.example.maps ${OsmUserAgent.libraryToken}',
    );
  });

  test('strips characters that could inject headers', () async {
    answer('com.evil\r\nX-Injected: 1');
    final agent = await OsmUserAgent.resolve();
    expect(agent, isNot(contains('\n')));
    expect(agent, isNot(contains(' X-Injected')));
    expect(agent, startsWith('com.evilX-Injected1 '));
  });

  test('caps very long ids', () async {
    answer('a' * 500);
    final agent = await OsmUserAgent.resolve();
    expect(agent.split(' ').first.length, 100);
  });

  test('falls back to the library token without native code', () async {
    expect(await OsmUserAgent.resolve(), OsmUserAgent.libraryToken);
  });

  test('is computed once', () async {
    answer('first.app');
    final first = await OsmUserAgent.resolve();
    answer('second.app');
    expect(await OsmUserAgent.resolve(), first);
  });
}
