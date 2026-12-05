@TestOn('vm')
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_geoatlas/testing.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/memory_disk_cache.dart';
import '../support/test_images.dart';

void main() {
  final server = OsmTileServer(
    urlTemplate: 'https://t.example.com/{z}/{x}/{y}.png',
    userAgent: 'test',
    maxZoom: 18,
  );
  // About 3 x 3 km around central Madrid.
  const madrid = GeoLatLngBounds(
    south: 40.40,
    west: -3.72,
    north: 40.43,
    east: -3.68,
  );
  final bytes = Uint8List.fromList([1, 2, 3]);
  late Directory folder;
  late OsmOfflineTiles store;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('geoatlas_offline_test');
    store = OsmOfflineTiles(name: 'test', directory: folder);
  });
  tearDown(() => folder.deleteSync(recursive: true));

  test('keeps viewed tiles and reads them back', () async {
    await store.write('k', bytes, DateTime.utc(2000));
    final read = await store.read('k');
    expect(read!.bytes, bytes);
    // Expired: the layer still shows it and refreshes it when online.
    expect(read.isExpiredAt(DateTime.utc(2026)), isTrue);
    expect(await store.sizeInBytes(), greaterThan(0));
    await store.clear();
    expect(await store.read('k'), isNull);
  });

  test('tileCount covers each zoom and the antimeridian', () {
    expect(OsmOfflineTiles.tileCount(madrid, 0, 0), 1);
    // Each zoom adds its own tiles: at least one per level.
    final count = OsmOfflineTiles.tileCount(madrid, 10, 14);
    expect(count, greaterThan(OsmOfflineTiles.tileCount(madrid, 10, 13)));
    expect(count, greaterThanOrEqualTo(5));
    const fiji = GeoLatLngBounds(south: -19, west: 178, north: -16, east: -179);
    // Zoom 2 has 90° tiles: one column each side of 180°, one row.
    expect(OsmOfflineTiles.tileCount(fiji, 2, 2), 2);
  });

  test('downloads a region, then resumes without downloading again', () async {
    final downloader = OsmFakeTileDownloader.image(bytes);
    final total = OsmOfflineTiles.tileCount(madrid, 12, 14);
    final progress = await store
        .downloadRegion(
          server: server,
          bounds: madrid,
          minZoom: 12,
          maxZoom: 14,
          downloader: downloader,
        )
        .toList();
    expect(progress.last.total, total);
    expect(progress.last.saved, total);
    expect(progress.last.isComplete, isTrue);
    expect(downloader.requested, hasLength(total));

    final again = await store
        .downloadRegion(
          server: server,
          bounds: madrid,
          minZoom: 12,
          maxZoom: 14,
          downloader: downloader,
        )
        .last;
    expect(again.skipped, total);
    expect(downloader.requested, hasLength(total)); // Nothing new.

    // Region tiles survive clearing the viewed tiles, and never expire.
    await store.clearViewed();
    final key = OsmTileLoader.keyFor(
      server,
      OsmTileCalculator.tileAt(madrid.center, 13),
    );
    final tile = await store.read(key);
    expect(tile, isNotNull);
    expect(tile!.isExpiredAt(DateTime.utc(2100)), isFalse);
  });

  test('failed tiles are counted and retried by the next download', () async {
    final progress = await store
        .downloadRegion(
          server: server,
          bounds: madrid,
          minZoom: 12,
          maxZoom: 12,
          downloader: OsmFakeTileDownloader.failing(),
        )
        .last;
    expect(progress.failed, progress.total);
    final retry = await store
        .downloadRegion(
          server: server,
          bounds: madrid,
          minZoom: 12,
          maxZoom: 12,
          downloader: OsmFakeTileDownloader.image(bytes),
        )
        .last;
    expect(retry.saved, retry.total);
  });

  test('cancelling stops the download', () async {
    final downloader = OsmFakeTileDownloader.image(bytes);
    final done = Completer<void>();
    late StreamSubscription<OsmOfflineProgress> subscription;
    subscription = store
        .downloadRegion(
          server: server,
          bounds: madrid,
          minZoom: 10,
          maxZoom: 16,
          downloader: downloader,
        )
        .listen((progress) {
          if (progress.done >= 5 && !done.isCompleted) {
            unawaited(subscription.cancel());
            done.complete();
          }
        });
    await done.future;
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(
      downloader.requested.length,
      lessThan(OsmOfflineTiles.tileCount(madrid, 10, 16)),
    );
  });

  test('refuses OpenStreetMap servers, huge regions and bad zooms', () {
    expect(
      () => store.downloadRegion(
        server: OsmTileServer.openStreetMap(userAgent: 'test'),
        bounds: madrid,
        minZoom: 10,
        maxZoom: 12,
      ),
      throwsStateError,
    );
    expect(
      () => store.downloadRegion(
        server: server,
        bounds: madrid,
        minZoom: 10,
        maxZoom: 18,
        maxTiles: 100,
      ),
      throwsArgumentError,
    );
    expect(
      () => store.downloadRegion(
        server: server,
        bounds: madrid,
        minZoom: 12,
        maxZoom: 19,
      ),
      throwsArgumentError,
    );
  });

  testWidgets('without a connection the nearest saved ancestor is shown', (
    tester,
  ) async {
    final png = (await tester.runAsync(TestImages.png))!;
    final disk = MemoryDiskCache();
    const tile = OsmTileCoordinates(5, 10, 12);
    final grandparent = tile.parent!.parent!;
    await disk.write(
      OsmTileLoader.keyFor(server, grandparent),
      png,
      DateTime.utc(2000),
    );
    final memory = OsmTileMemoryCache();
    final loader = OsmTileLoader(
      server: server,
      downloader: OsmFakeTileDownloader.failing(
        const OsmTileDownloadException('offline', isNetworkFailure: true),
      ),
      memoryCache: memory,
      diskCache: disk,
    );
    addTearDown(() {
      loader.dispose();
      memory.clear();
    });
    await tester.runAsync(() async {
      loader.setNeeded(const [tile]);
      for (var i = 0; i < 100 && loader.imageFor(grandparent) == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    expect(loader.imageFor(tile), isNull);
    expect(loader.imageFor(grandparent), isNotNull);
  });

  test('tiles that cannot be stored count as failed', () async {
    // A file where the regions folder should be: every write fails.
    Directory('${folder.path}/broken').createSync();
    File('${folder.path}/broken/regions').writeAsStringSync('not a folder');
    final broken = OsmOfflineTiles(name: 'broken', directory: folder);
    final progress = await broken
        .downloadRegion(
          server: server,
          bounds: madrid,
          minZoom: 12,
          maxZoom: 12,
          downloader: OsmFakeTileDownloader.image(bytes),
        )
        .last;
    expect(progress.saved, 0);
    expect(progress.failed, progress.total);
  });

  test('progress is reported at most every 1 % plus the end', () async {
    final reports = await store
        .downloadRegion(
          server: server,
          bounds: madrid,
          minZoom: 10,
          maxZoom: 18,
          downloader: OsmFakeTileDownloader.image(bytes),
        )
        .toList();
    final total = reports.last.total;
    final step = total ~/ 100 < 1 ? 1 : total ~/ 100;
    // The first report, one per step, and the last.
    expect(reports.length, lessThanOrEqualTo(total ~/ step + 2));
    expect(total, greaterThan(200)); // Big enough for a step above one.
    expect(reports.last.isComplete, isTrue);
  });
}
