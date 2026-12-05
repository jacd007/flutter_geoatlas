import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_tile_downloader.dart';
import '../support/memory_disk_cache.dart';

void main() {
  final server = OsmTileServer(
    urlTemplate: 'https://t.example.com/{z}/{x}/{y}.png',
    userAgent: 'test',
  );
  const a = OsmTileCoordinates(3, 1, 1);

  test('T1 a 404 tile is retried after permanentErrorCooldown', () async {
    var now = DateTime.utc(2026, 12, 3);
    final downloader = FakeTileDownloader(autoRespond: (_) => null); // 404
    final loader = OsmTileLoader(
      server: server,
      downloader: downloader,
      memoryCache: OsmTileMemoryCache(),
      diskCache: MemoryDiskCache(),
      clock: () => now,
    );
    addTearDown(loader.dispose);
    loader.setNeeded(const [a]);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(downloader.requested, hasLength(1));
    expect(loader.statusOf(a), isA<OsmTileError>());

    // The cooldown passes; the map is still showing the tile (the layer
    // calls setNeeded with the same list on every camera frame).
    now = now.add(OsmTileLoader.permanentErrorCooldown * 2);
    loader.setNeeded(const [a]);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(downloader.requested, hasLength(2), reason: 'never retried');
  });
}
