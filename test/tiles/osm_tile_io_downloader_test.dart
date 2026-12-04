@TestOn('vm')
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_geoatlas/src/tiles/osm_tile_io_downloader.dart';
import 'package:flutter_test/flutter_test.dart';

/// Real HTTP against a loopback server (plain `test`, so no HTTP mocking).
void main() {
  late HttpServer server;
  late OsmTileIoDownloader downloader;
  final requests = <HttpRequest>[];
  late void Function(HttpRequest request) respond;
  // Handlers may be async; errors after the client gave up are ignored.
  final png = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 1, 2, 3]);

  setUp(() async {
    requests.clear();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) {
      requests.add(request);
      respond(request);
    });
    downloader = OsmTileIoDownloader(
      userAgent: 'com.example.test flutter_geoatlas/0.1.0',
      maxBytes: 1000,
      timeout: const Duration(seconds: 5),
    );
  });

  tearDown(() async {
    downloader.close();
    await server.close(force: true);
  });

  Uri url(String path, {String host = '127.0.0.1'}) =>
      Uri.parse('http://$host:${server.port}$path');

  void sendImage(HttpRequest request, {String cacheControl = 'max-age=3600'}) {
    request.response
      ..headers.contentType = ContentType('image', 'png')
      ..headers.set(HttpHeaders.cacheControlHeader, cacheControl)
      ..add(png);
    request.response.close();
  }

  Future<OsmTileResponse> download(String path, {String host = '127.0.0.1'}) =>
      downloader.download(url(path, host: host), OsmTileCancelToken());

  test('downloads an image with the User-Agent and cache headers', () async {
    respond = sendImage;
    final before = DateTime.now().toUtc();
    final response = await download('/1/2/3.png');
    expect(response.bytes, png);
    expect(
      requests.single.headers.value(HttpHeaders.userAgentHeader),
      'com.example.test flutter_geoatlas/0.1.0',
    );
    expect(
      response.expiresAt!.difference(before),
      greaterThanOrEqualTo(const Duration(minutes: 59)),
    );
  });

  test(
    'answers the package rejects are permanent, not network failures',
    () async {
      respond = (request) => request.response
        ..headers.contentType = ContentType.html
        ..write('<html>')
        ..close();
      await expectLater(
        download('/x.png'),
        throwsA(
          isA<OsmTileDownloadException>()
              .having((e) => e.isNetworkFailure, 'isNetworkFailure', isFalse)
              .having((e) => e.isTransient, 'isTransient', isFalse),
        ),
      );
    },
  );

  test('an unreachable server is a transient network failure', () async {
    final port = server.port;
    await server.close(force: true);
    await expectLater(
      downloader.download(
        Uri.parse('http://127.0.0.1:$port/x.png'),
        OsmTileCancelToken(),
      ),
      throwsA(
        isA<OsmTileDownloadException>()
            .having((e) => e.isNetworkFailure, 'isNetworkFailure', isTrue)
            .having((e) => e.isTransient, 'isTransient', isTrue),
      ),
    );
  });

  test('404 is a permanent failure, 500 and 429 are transient', () async {
    for (final (status, transient) in [
      (404, false),
      (500, true),
      (429, true),
    ]) {
      respond = (request) => request.response
        ..statusCode = status
        ..close();
      await expectLater(
        download('/x.png'),
        throwsA(
          isA<OsmTileDownloadException>()
              .having((e) => e.statusCode, 'statusCode', status)
              .having((e) => e.isTransient, 'isTransient', transient),
        ),
      );
    }
  });

  test('rejects responses that are not images', () async {
    respond = (request) => request.response
      ..headers.contentType = ContentType.html
      ..write('<html>')
      ..close();
    await expectLater(
      download('/x.png'),
      throwsA(isA<OsmTileDownloadException>()),
    );
  });

  test('rejects oversized responses, declared or streamed', () async {
    respond = (request) {
      request.response
        ..headers.contentType = ContentType('image', 'png')
        ..add(Uint8List(5000));
      request.response.close();
    };
    await expectLater(
      download('/big.png'),
      throwsA(isA<OsmTileDownloadException>()),
    );

    respond = (request) {
      request.response
        ..headers.contentType = ContentType('image', 'png')
        ..bufferOutput = false
        ..contentLength = -1;
      for (var i = 0; i < 10; i++) {
        request.response.add(Uint8List(500));
      }
      request.response.close();
    };
    await expectLater(
      download('/chunked.png'),
      throwsA(isA<OsmTileDownloadException>()),
    );
  });

  test('follows redirects on the same host only', () async {
    respond = (request) {
      if (request.uri.path == '/old.png') {
        request.response
          ..statusCode = HttpStatus.movedPermanently
          ..headers.set(HttpHeaders.locationHeader, '/new.png')
          ..close();
      } else {
        sendImage(request);
      }
    };
    expect((await download('/old.png')).bytes, png);

    respond = (request) => request.response
      ..statusCode = HttpStatus.found
      ..headers.set(
        HttpHeaders.locationHeader,
        'http://localhost:${server.port}/x.png',
      )
      ..close();
    await expectLater(
      download('/redirect.png'),
      throwsA(
        isA<OsmTileDownloadException>().having(
          (e) => e.message,
          'message',
          contains('another host'),
        ),
      ),
    );
  });

  test('stops at the redirect limit', () async {
    respond = (request) => request.response
      ..statusCode = HttpStatus.found
      ..headers.set(HttpHeaders.locationHeader, '/loop.png')
      ..close();
    await expectLater(
      download('/loop.png'),
      throwsA(isA<OsmTileDownloadException>()),
    );
    expect(requests.length, 4);
  });

  test('a cancelled token aborts the download', () async {
    respond = (_) {}; // Never answers.
    final token = OsmTileCancelToken();
    final future = downloader.download(url('/slow.png'), token);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    token.cancel();
    await expectLater(future, throwsA(isA<OsmTileDownloadException>()));
  });

  test('a server that trickles bytes hits the total deadline', () async {
    final slow = OsmTileIoDownloader(
      userAgent: 'test',
      timeout: const Duration(seconds: 5),
      totalTimeout: const Duration(milliseconds: 300),
    );
    addTearDown(slow.close);
    respond = (request) async {
      request.response
        ..headers.contentType = ContentType('image', 'png')
        ..bufferOutput = false;
      for (var i = 0; i < 20; i++) {
        request.response.add([i]);
        await request.response.flush();
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      await request.response.close();
    };
    await expectLater(
      slow.download(url('/slow.png'), OsmTileCancelToken()),
      throwsA(
        isA<OsmTileDownloadException>()
            .having((e) => e.message, 'message', contains('too long'))
            .having((e) => e.isNetworkFailure, 'isNetworkFailure', isTrue)
            .having((e) => e.isTransient, 'isTransient', isTrue),
      ),
    );
  });

  test('error messages never contain the URL', () async {
    respond = (request) => request.response
      ..statusCode = 404
      ..close();
    try {
      await download('/secret-token-123/1/2/3.png');
      fail('should throw');
    } on OsmTileDownloadException catch (error) {
      expect(error.toString(), isNot(contains('secret-token-123')));
    }
  });
}
