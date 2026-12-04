import 'osm_tile_cancel_token.dart';
import 'osm_tile_response.dart';

/// Downloads encoded tile images.
///
/// The default implementation uses `dart:io` on Android, iOS and macOS and
/// `fetch` on the web. Implement it to add authentication headers, use
/// another HTTP stack, or serve tiles in tests.
abstract interface class OsmTileDownloader {
  /// Downloads [url]. Throws an `OsmTileDownloadException` on failure.
  /// Should stop early when [cancelToken] is cancelled.
  Future<OsmTileResponse> download(Uri url, OsmTileCancelToken cancelToken);

  /// Releases network resources.
  void close();
}
