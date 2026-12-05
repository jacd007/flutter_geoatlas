import 'dart:async';
import 'dart:typed_data';

import '../geo/geo_lat_lng_bounds.dart';
import 'osm_offline_progress.dart';
import 'osm_offline_region.dart';
import 'osm_tile_disk_cache.dart';
import 'osm_tile_downloader.dart';
import 'osm_tile_response.dart';
import 'osm_tile_server.dart';

/// Web version of the offline tile store: not supported. The browser cache
/// keeps viewed tiles; [isSupported] is `false`, reads find nothing and
/// [downloadRegion] throws an [UnsupportedError]. See the native version
/// for the documentation of each member.
class OsmOfflineTiles implements OsmTileDiskCache {
  /// Creates the (inactive) store.
  OsmOfflineTiles({
    this.name = 'default',
    this.maxViewedBytes = 200 * 1024 * 1024,
    // Same signature as the native store; there is no folder on the web.
    // ignore: avoid_unused_constructor_parameters
    Object? directory,
  });

  /// Name of the store.
  final String name;

  /// Space for tiles saved while browsing.
  final int maxViewedBytes;

  /// Always `false` on the web.
  static bool get isSupported => false;

  /// Most tiles a region download accepts at once by default.
  static const int defaultMaxTiles = 20000;

  @override
  Future<OsmTileResponse?> read(String key) async => null;

  @override
  Future<void> write(String key, Uint8List bytes, DateTime expiresAt) async {}

  @override
  Future<void> clear() async {}

  /// Does nothing on the web.
  Future<void> clearViewed() async {}

  /// Always 0 on the web.
  Future<int> sizeInBytes() async => 0;

  /// Number of tiles covering [bounds] from [minZoom] to [maxZoom].
  static int tileCount(GeoLatLngBounds bounds, int minZoom, int maxZoom) =>
      OsmOfflineRegion.tileCount(bounds, minZoom, maxZoom);

  /// Throws an [UnsupportedError] on the web.
  Stream<OsmOfflineProgress> downloadRegion({
    required OsmTileServer server,
    required GeoLatLngBounds bounds,
    required int minZoom,
    required int maxZoom,
    OsmTileDownloader? downloader,
    int maxTiles = defaultMaxTiles,
    int concurrency = 4,
  }) => throw UnsupportedError('Offline tiles are not supported on the web');
}
