import 'osm_tile_disk_cache.dart';
import 'osm_tile_downloader.dart';
import 'osm_tile_io_disk_cache.dart';
import 'osm_tile_io_downloader.dart';

/// Default tile downloader and disk cache on native platforms. The web
/// build uses `osm_tile_defaults_web.dart` instead.
abstract final class OsmTileDefaults {
  static OsmTileDiskCache? _diskCache;

  /// A new downloader sending [userAgent] (or one built from the app id).
  static OsmTileDownloader createDownloader({String? userAgent}) =>
      OsmTileIoDownloader(userAgent: userAgent);

  /// The disk cache shared by every tile layer.
  static OsmTileDiskCache get diskCache => _diskCache ??= OsmTileIoDiskCache();
}
