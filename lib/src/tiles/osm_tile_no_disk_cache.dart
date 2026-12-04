import 'dart:typed_data';

import 'osm_tile_disk_cache.dart';
import 'osm_tile_response.dart';

/// [OsmTileDiskCache] that stores nothing. Used on the web, where the
/// browser's HTTP cache does the job, and when disk caching is turned off.
final class OsmTileNoDiskCache implements OsmTileDiskCache {
  /// Creates the cache.
  const OsmTileNoDiskCache();

  @override
  Future<OsmTileResponse?> read(String key) async => null;

  @override
  Future<void> write(String key, Uint8List bytes, DateTime expiresAt) async {}

  @override
  Future<void> clear() async {}
}
