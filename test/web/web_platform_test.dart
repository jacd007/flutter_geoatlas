@TestOn('browser')
library;

import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_geoatlas/src/gps/platform/gps_web_platform.dart';
import 'package:flutter_geoatlas/src/tiles/osm_tile_web_downloader.dart';
import 'package:flutter_test/flutter_test.dart';

/// Runs in a real browser (`flutter test --platform chrome`).
void main() {
  group('GpsWebPlatform', () {
    final platform = GpsWebPlatform();

    test('location is available on a secure page with geolocation', () async {
      // The test page is served from localhost, a secure context.
      expect(await platform.isLocationServiceEnabled(), isTrue);
    });

    test('reports a permission without prompting', () async {
      final status = await platform.checkPermission();
      expect(status, isA<GpsPermissionStatus>());
    });

    test('cannot open system settings', () async {
      expect(await platform.openAppSettings(), isFalse);
      expect(await platform.openLocationSettings(), isFalse);
    });

    test('turns absolute orientation events into compass headings', () async {
      expect(await platform.isCompassAvailable(), isTrue);
      final heading = platform.compassUpdates().first;
      // Give the stream time to add its listener.
      await Future<void>.delayed(Duration.zero);
      final init = JSObject()
        ..setProperty('alpha'.toJS, 90.toJS)
        ..setProperty('absolute'.toJS, true.toJS);
      final constructor = globalContext.getProperty<JSFunction>(
        'DeviceOrientationEvent'.toJS,
      );
      final absolute = globalContext
          .hasProperty('ondeviceorientationabsolute'.toJS)
          .toDart;
      final event = constructor.callAsConstructor<JSObject>(
        (absolute ? 'deviceorientationabsolute' : 'deviceorientation').toJS,
        init,
      );
      globalContext.callMethod<JSAny?>('dispatchEvent'.toJS, event);
      // alpha grows counter-clockwise: alpha 90 means facing west (270°).
      expect(
        (await heading.timeout(const Duration(seconds: 5))).degrees,
        closeTo(270, 1e-9),
      );
    });
  });

  group('OsmTileWebDownloader', () {
    final downloader = OsmTileWebDownloader(maxBytes: 64);

    Uri dataUrl(String mime, List<int> bytes) =>
        Uri.parse('data:$mime;base64,${base64Encode(bytes)}');

    test('downloads an image', () async {
      final response = await downloader.download(
        dataUrl('image/png', [1, 2, 3]),
        OsmTileCancelToken(),
      );
      expect(response.bytes, [1, 2, 3]);
      expect(response.expiresAt, isNotNull);
    });

    test('rejects responses that are not images', () async {
      await expectLater(
        downloader.download(dataUrl('text/html', [60]), OsmTileCancelToken()),
        throwsA(isA<OsmTileDownloadException>()),
      );
    });

    test('rejects oversized responses', () async {
      await expectLater(
        downloader.download(
          dataUrl('image/png', List.filled(200, 0)),
          OsmTileCancelToken(),
        ),
        throwsA(isA<OsmTileDownloadException>()),
      );
    });

    test('a cancelled token never starts the request', () async {
      final token = OsmTileCancelToken()..cancel();
      await expectLater(
        downloader.download(dataUrl('image/png', [1]), token),
        throwsA(
          isA<OsmTileDownloadException>().having(
            (e) => e.message,
            'message',
            'Cancelled',
          ),
        ),
      );
    });

    test('network failures become download exceptions', () async {
      await expectLater(
        downloader.download(
          Uri.parse('https://invalid.invalid/0/0/0.png'),
          OsmTileCancelToken(),
        ),
        throwsA(isA<OsmTileDownloadException>()),
      );
    });
  });
}
