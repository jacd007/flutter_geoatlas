import 'dart:typed_data';

import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_tile_downloader.dart';
import '../support/memory_disk_cache.dart';
import '../support/test_images.dart';

void main() {
  final server = OsmTileServer(
    urlTemplate: 'https://t.example.com/{z}/{x}/{y}.png',
    userAgent: 'test',
  );
  const a = OsmTileCoordinates(3, 1, 1);
  const b = OsmTileCoordinates(3, 2, 1);
  const c = OsmTileCoordinates(3, 3, 1);
  final now = DateTime.utc(2026, 12, 3);

  late FakeTileDownloader downloader;
  late MemoryDiskCache disk;
  late OsmTileMemoryCache memory;
  late OsmTileLoader loader;
  late Uint8List png;

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 20));

  /// Waits (real time) until [done] holds, for slow CI machines.
  Future<void> waitUntil(bool Function() done) async {
    for (var i = 0; i < 250 && !done(); i++) {
      await settle();
    }
  }

  Future<void> setUpLoader(WidgetTester tester, {int concurrency = 4}) async {
    png = (await tester.runAsync(TestImages.png))!;
    downloader = FakeTileDownloader();
    disk = MemoryDiskCache();
    memory = OsmTileMemoryCache();
    loader = OsmTileLoader(
      server: server,
      downloader: downloader,
      memoryCache: memory,
      diskCache: disk,
      maxConcurrentDownloads: concurrency,
      clock: () => now,
    );
    addTearDown(() {
      loader.dispose();
      memory.clear();
    });
  }

  testWidgets('loads in priority order within the concurrency limit', (
    tester,
  ) async {
    await setUpLoader(tester, concurrency: 2);
    await tester.runAsync(() async {
      var notifications = 0;
      loader
        ..addListener(() => notifications++)
        ..setNeeded(const [a, b, c]);
      await settle();
      expect(downloader.requested, [server.urlFor(a), server.urlFor(b)]);

      downloader.succeed(server.urlFor(a), png);
      await waitUntil(() => loader.imageFor(a) != null);
      await settle();
      expect(downloader.requested.last, server.urlFor(c));
      expect(loader.imageFor(a), isNotNull);
      expect(loader.statusOf(a), const OsmTileLoaded());
      expect(loader.statusOf(b), const OsmTileLoading());
      expect(notifications, greaterThan(0));
      // Stored on disk for next time.
      expect(disk.entries.containsKey(loader.keyOf(a)), isTrue);
    });
  });

  testWidgets('cancels downloads that are no longer needed', (tester) async {
    await setUpLoader(tester);
    await tester.runAsync(() async {
      loader.setNeeded(const [a, b]);
      await settle();
      loader.setNeeded(const [c]);
      await settle();
      expect(downloader.cancelled, [server.urlFor(a), server.urlFor(b)]);
      expect(downloader.requested.last, server.urlFor(c));
      expect(loader.activeLoads, 1);
    });
  });

  testWidgets('uses a fresh disk tile without downloading', (tester) async {
    await setUpLoader(tester);
    await tester.runAsync(() async {
      await disk.write(loader.keyOf(a), png, now.add(const Duration(days: 1)));
      loader.setNeeded(const [a]);
      await waitUntil(() => loader.imageFor(a) != null);
      expect(loader.imageFor(a), isNotNull);
      expect(downloader.requested, isEmpty);
    });
  });

  testWidgets('shows a stale disk tile and refreshes it', (tester) async {
    await setUpLoader(tester);
    await tester.runAsync(() async {
      await disk.write(
        loader.keyOf(a),
        png,
        now.subtract(const Duration(days: 1)),
      );
      loader.setNeeded(const [a]);
      await waitUntil(() => loader.imageFor(a) != null);
      expect(loader.imageFor(a), isNotNull);
      expect(downloader.requested, [server.urlFor(a)]);
    });
  });

  testWidgets('a 404 waits the long cooldown; a 500 retries soon', (
    tester,
  ) async {
    await setUpLoader(tester);
    await tester.runAsync(() async {
      loader.setNeeded(const [a, b]);
      await settle();
      downloader
        ..fail(
          server.urlFor(a),
          const OsmTileDownloadException('missing', statusCode: 404),
        )
        ..fail(
          server.urlFor(b),
          const OsmTileDownloadException('busy', statusCode: 503),
        );
      await settle();
      expect(
        loader.statusOf(a),
        isA<OsmTileError>().having(
          (e) => e.retryAt,
          'retryAt',
          now.add(OsmTileLoader.permanentErrorCooldown),
        ),
      );
      expect(
        loader.statusOf(b),
        isA<OsmTileError>().having(
          (e) => e.retryAt,
          'retryAt',
          now.add(const Duration(seconds: 2)),
        ),
      );
      // Asking again does not hammer the server.
      final before = downloader.requested.length;
      loader.setNeeded(const [a, b]);
      await settle();
      expect(downloader.requested.length, before);
    });
  });

  testWidgets('wrapped tiles share one download', (tester) async {
    await setUpLoader(tester);
    await tester.runAsync(() async {
      loader.setNeeded(const [
        OsmTileCoordinates(3, 1, 1),
        OsmTileCoordinates(3, 9, 1), // Same tile, next world copy.
      ]);
      await settle();
      expect(downloader.requested, [server.urlFor(a)]);
    });
  });

  testWidgets('a corrupt image waits the long cooldown', (tester) async {
    await setUpLoader(tester);
    await tester.runAsync(() async {
      loader.setNeeded(const [a]);
      await settle();
      downloader.succeed(server.urlFor(a), Uint8List.fromList([1, 2, 3]));
      await waitUntil(() => loader.statusOf(a) is! OsmTileLoading);
      expect(
        loader.statusOf(a),
        isA<OsmTileError>().having(
          (e) => e.retryAt,
          'retryAt',
          now.add(OsmTileLoader.permanentErrorCooldown),
        ),
      );
    });
  });

  testWidgets('rejects images too large to decode safely', (tester) async {
    await setUpLoader(tester);
    final bomb = (await tester.runAsync(() => TestImages.png(size: 2048)))!;
    await tester.runAsync(() async {
      loader.setNeeded(const [a]);
      await settle();
      downloader.succeed(server.urlFor(a), bomb);
      // Decoding the header of a large PNG can take a while on CI.
      await waitUntil(() => loader.statusOf(a) is! OsmTileLoading);
      expect(loader.imageFor(a), isNull);
      expect(
        loader.statusOf(a),
        isA<OsmTileError>().having(
          (e) => e.error.toString(),
          'error',
          contains('larger than allowed'),
        ),
      );
    });
  });

  testWidgets('when the network comes back, waiting tiles retry at once', (
    tester,
  ) async {
    await setUpLoader(tester, concurrency: 1);
    await tester.runAsync(() async {
      loader.setNeeded(const [a, b]);
      await settle();
      downloader.fail(
        server.urlFor(a),
        const OsmTileDownloadException('offline', isNetworkFailure: true),
      );
      await settle();
      expect(loader.networkUnavailable.value, isTrue);
      // b gets the free slot and succeeds: the network is back.
      downloader.succeed(server.urlFor(b), png);
      await waitUntil(() => !loader.networkUnavailable.value);
      await settle();
      expect(loader.networkUnavailable.value, isFalse);
      // a is requested again right away, without waiting its backoff.
      expect(
        downloader.requested.where((u) => u == server.urlFor(a)).length,
        2,
      );
    });
  });

  testWidgets('an unchanged tile set does no work', (tester) async {
    await setUpLoader(tester, concurrency: 1);
    await tester.runAsync(() async {
      loader.setNeeded(const [a, b]);
      await settle();
      final requests = downloader.requested.length;
      for (var i = 0; i < 10; i++) {
        loader.setNeeded(const [a, b]);
      }
      await settle();
      expect(downloader.requested.length, requests);
    });
  });
}
