import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

import '../geo/geo_lat_lng_bounds.dart';
import '../projection/osm_tile_coordinates.dart';
import 'osm_offline_progress.dart';
import 'osm_offline_region.dart';
import 'osm_tile_cancel_token.dart';
import 'osm_tile_defaults.dart';
import 'osm_tile_disk_cache.dart';
import 'osm_tile_downloader.dart';
import 'osm_tile_io_disk_cache.dart';
import 'osm_tile_loader.dart';
import 'osm_tile_response.dart';
import 'osm_tile_server.dart';

/// Tiles kept on the device so the map works without a connection.
///
/// Plug it into a tile layer and every tile the user sees is also saved in
/// the app's private storage (Android's no-backup files folder, Application
/// Support on Apple platforms; excluded from backups, never emptied by the
/// system). Without a connection the map shows what was saved:
///
/// ```dart
/// final offline = OsmOfflineTiles();
///
/// OsmTileLayer(server: OsmTileServer.openStreetMap(), offline: offline);
/// // or: OsmMap.simple(offline: offline)
/// ```
///
/// Saved tiles show at once; expired ones are refreshed in the background
/// while there is a connection, as tile servers require, and stay on screen
/// without one. Viewed tiles use at most [maxViewedBytes]; the least
/// recently used are deleted first. It replaces the layer's regular disk
/// cache. Tiles sent with `Cache-Control: no-store` are never saved.
///
/// [downloadRegion] saves a whole area in advance, for servers that allow
/// it. Downloaded regions are never deleted automatically.
///
/// Android, iOS and macOS only: elsewhere [isSupported] is `false` and the
/// layer keeps its regular cache (the browser cache on the web).
class OsmOfflineTiles implements OsmTileDiskCache {
  /// Creates a store named [name] (stores with different names are
  /// separate folders). [directory] replaces the app storage folder, for
  /// example in tests.
  OsmOfflineTiles({
    this.name = 'default',
    this.maxViewedBytes = 200 * 1024 * 1024,
    Directory? directory,
  }) : assert(
         RegExp(r'^[A-Za-z0-9_-]{1,64}$').hasMatch(name),
         'name must be 1-64 letters, digits, "_" or "-"',
       ),
       _directory = directory;

  /// Name of the store.
  final String name;

  /// Space for tiles saved while browsing. Downloaded regions do not count.
  final int maxViewedBytes;

  final Directory? _directory;
  Future<(OsmTileIoDiskCache, OsmTileIoDiskCache)?>? _stores;

  /// Whether offline tiles work on this platform: Android, iOS and macOS.
  /// `false` on the web, Windows and Linux, where the layer keeps its
  /// regular cache.
  static bool get isSupported =>
      Platform.isAndroid || Platform.isIOS || Platform.isMacOS;

  static const MethodChannel _channel = MethodChannel(
    'flutter_geoatlas/methods',
  );

  /// Most tiles [downloadRegion] accepts at once by default.
  static const int defaultMaxTiles = 20000;

  /// Expiry stored with downloaded region tiles: they never expire.
  static final DateTime _never = DateTime.utc(2200);

  /// The region and viewed stores, or `null` when the folder is not
  /// available. A failure is not remembered, so a later call retries (for
  /// example once the Flutter binding is initialized).
  Future<(OsmTileIoDiskCache, OsmTileIoDiskCache)?> _open() async {
    final stores = await (_stores ??= _resolve());
    if (stores == null) _stores = null;
    return stores;
  }

  Future<(OsmTileIoDiskCache, OsmTileIoDiskCache)?> _resolve() async {
    var base = _directory;
    if (base == null && !isSupported) return null;
    if (base == null) {
      String? path;
      try {
        path = await _channel.invokeMethod<String>('getOfflineDirectory');
      } on Object {
        path = null;
      }
      if (path == null) return null;
      base = Directory(path);
    }
    final root = '${base.path}/$name';
    return (
      OsmTileIoDiskCache(directory: Directory('$root/regions'), trims: false),
      OsmTileIoDiskCache(
        directory: Directory('$root/viewed'),
        maxBytes: maxViewedBytes,
      ),
    );
  }

  @override
  Future<OsmTileResponse?> read(String key) async {
    final stores = await _open();
    if (stores == null) return null;
    final (regions, viewed) = stores;
    return await regions.read(key) ?? await viewed.read(key);
  }

  @override
  Future<void> write(String key, Uint8List bytes, DateTime expiresAt) async {
    final stores = await _open();
    if (stores == null) return;
    final (regions, viewed) = stores;
    // A tile of a downloaded region stays there; refresh it in place.
    if (await regions.contains(key)) {
      await regions.write(key, bytes, _never);
    } else {
      await viewed.write(key, bytes, expiresAt);
    }
  }

  /// Deletes every saved tile, viewed and downloaded.
  @override
  Future<void> clear() async {
    final stores = await _open();
    if (stores == null) return;
    await stores.$1.clear();
    await stores.$2.clear();
  }

  /// Deletes the tiles saved while browsing, keeping downloaded regions.
  Future<void> clearViewed() async => (await _open())?.$2.clear();

  /// Space used on the device, in bytes.
  Future<int> sizeInBytes() async {
    final stores = await _open();
    if (stores == null) return 0;
    return await stores.$1.sizeInBytes() + await stores.$2.sizeInBytes();
  }

  /// Number of tiles covering [bounds] from [minZoom] to [maxZoom], to
  /// estimate a download before starting it (about 15-30 KB per tile).
  static int tileCount(GeoLatLngBounds bounds, int minZoom, int maxZoom) =>
      OsmOfflineRegion.tileCount(bounds, minZoom, maxZoom);

  /// Downloads every tile of [bounds] from [minZoom] to [maxZoom] into the
  /// store, reporting progress (at most every 1 % of the region). Tiles of
  /// earlier region downloads are skipped, so calling it again resumes or
  /// retries; tiles only saved while browsing are downloaded again. Region
  /// tiles never expire: to update a region, [clear] the store and download
  /// it again. Cancel the subscription to stop.
  ///
  /// ```dart
  /// offline
  ///     .downloadRegion(server: myServer, bounds: city, minZoom: 10, maxZoom: 16)
  ///     .listen((progress) => print('${(progress.fraction * 100).round()} %'));
  /// ```
  ///
  /// Throws a [StateError] for OpenStreetMap's own servers (hosts ending in
  /// `openstreetmap.org`), whose usage policy forbids bulk downloads: use a
  /// provider that allows offline use. When the device storage is not
  /// available the stream ends with a [StateError] instead.
  /// Throws an [ArgumentError] when the region has more than [maxTiles]
  /// tiles (see [tileCount]) or the zoom range is invalid.
  Stream<OsmOfflineProgress> downloadRegion({
    required OsmTileServer server,
    required GeoLatLngBounds bounds,
    required int minZoom,
    required int maxZoom,
    OsmTileDownloader? downloader,
    int maxTiles = defaultMaxTiles,
    int concurrency = 4,
  }) {
    final host = server.urlFor(const OsmTileCoordinates(0, 0, 0)).host;
    if (host == 'openstreetmap.org' || host.endsWith('.openstreetmap.org')) {
      throw StateError(
        "OpenStreetMap's tile usage policy forbids bulk downloads "
        '(https://operations.osmfoundation.org/policies/tiles/). Use a tile '
        'provider that allows offline use.',
      );
    }
    if (minZoom < server.minZoom ||
        maxZoom > server.maxZoom ||
        minZoom > maxZoom) {
      throw ArgumentError(
        'Zoom range must be within the server range '
        '${server.minZoom}..${server.maxZoom} with minZoom <= maxZoom',
      );
    }
    final total = OsmOfflineRegion.tileCount(bounds, minZoom, maxZoom);
    if (total > maxTiles) {
      throw ArgumentError(
        'The region has $total tiles, more than maxTiles ($maxTiles)',
      );
    }
    late final StreamController<OsmOfflineProgress> controller;
    final cancel = OsmTileCancelToken();
    controller = StreamController<OsmOfflineProgress>(
      onListen: () => unawaited(
        _download(
          server: server,
          bounds: bounds,
          minZoom: minZoom,
          maxZoom: maxZoom,
          total: total,
          downloader: downloader,
          concurrency: concurrency.clamp(1, 8),
          cancel: cancel,
          report: (progress) {
            if (!controller.isClosed) controller.add(progress);
          },
        ).then(
          (_) => controller.close(),
          onError: (Object error, StackTrace stack) {
            if (!controller.isClosed) controller.addError(error, stack);
            return controller.close();
          },
        ),
      ),
      onCancel: cancel.cancel,
    );
    return controller.stream;
  }

  Future<void> _download({
    required OsmTileServer server,
    required GeoLatLngBounds bounds,
    required int minZoom,
    required int maxZoom,
    required int total,
    required OsmTileDownloader? downloader,
    required int concurrency,
    required OsmTileCancelToken cancel,
    required void Function(OsmOfflineProgress progress) report,
  }) async {
    final stores = await _open();
    if (stores == null) {
      throw StateError('Offline storage is not available on this device');
    }
    final regions = stores.$1;
    final own = downloader == null
        ? OsmTileDefaults.createDownloader(userAgent: server.userAgent)
        : null;
    final source = downloader ?? own!;
    var saved = 0;
    var skipped = 0;
    var failed = 0;
    void progress() => report(
      OsmOfflineProgress(
        total: total,
        saved: saved,
        skipped: skipped,
        failed: failed,
      ),
    );

    // Progress at most every 1 % of the region (and at the end), so a
    // resumed download of thousands of saved tiles does not flood the
    // listener.
    final step = total ~/ 100 < 1 ? 1 : total ~/ 100;
    var lastReported = 0;
    void maybeReport() {
      final done = saved + skipped + failed;
      if (done - lastReported >= step || done == total) {
        lastReported = done;
        progress();
      }
    }

    // One token per tile, linked to the region's: the downloader registers
    // a callback on its token, which must not pile up over thousands of
    // tiles.
    final active = <OsmTileCancelToken>{};
    cancel.onCancel(() {
      for (final token in active.toList()) {
        token.cancel();
      }
    });

    final tiles = OsmOfflineRegion.tiles(bounds, minZoom, maxZoom).iterator;
    Future<void> worker() async {
      while (!cancel.isCancelled && tiles.moveNext()) {
        final tile = tiles.current;
        final key = OsmTileLoader.keyFor(server, tile);
        if (await regions.contains(key)) {
          skipped++;
          maybeReport();
          continue;
        }
        final token = OsmTileCancelToken();
        active.add(token);
        try {
          final response = await source.download(server.urlFor(tile), token);
          if (cancel.isCancelled) return;
          await regions.writeOrThrow(key, response.bytes, _never);
          saved++;
        } on Object {
          if (cancel.isCancelled) return;
          failed++; // Download or storage failure: retried next time.
        } finally {
          active.remove(token);
        }
        maybeReport();
      }
    }

    try {
      progress();
      await Future.wait([for (var i = 0; i < concurrency; i++) worker()]);
    } finally {
      own?.close();
    }
  }
}
