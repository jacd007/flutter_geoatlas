import 'osm_tile_disk_cache.dart';
import 'osm_tile_downloader.dart';
import 'osm_tile_no_disk_cache.dart';
import 'osm_tile_web_downloader.dart';

/// Default tile downloader and disk cache on the web.
abstract final class OsmTileDefaults {
  /// A new `fetch`-based downloader. Browsers set the User-Agent
  /// themselves, so [userAgent] is ignored.
  static OsmTileDownloader createDownloader({String? userAgent}) =>
      OsmTileWebDownloader();

  /// No disk cache: the browser's HTTP cache stores tiles.
  static OsmTileDiskCache get diskCache => const OsmTileNoDiskCache();
}
