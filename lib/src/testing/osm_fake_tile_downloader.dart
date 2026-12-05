import 'dart:typed_data';

import '../tiles/osm_tile_cancel_token.dart';
import '../tiles/osm_tile_download_exception.dart';
import '../tiles/osm_tile_downloader.dart';
import '../tiles/osm_tile_response.dart';

/// An [OsmTileDownloader] for tests: answers at once, never touches the
/// network, and records what was asked.
///
/// ```dart
/// OsmTileLayer(
///   server: OsmTileServer.openStreetMap(),
///   downloader: OsmFakeTileDownloader.blank(),
///   diskCache: const OsmTileNoDiskCache(),
///   memoryCache: OsmTileMemoryCache(),
/// )
/// ```
class OsmFakeTileDownloader implements OsmTileDownloader {
  /// Answers every tile with a tiny transparent image.
  OsmFakeTileDownloader.blank() : _bytes = _transparentPng, _error = null;

  /// Answers every tile with [bytes] (an image file such as a PNG).
  OsmFakeTileDownloader.image(Uint8List bytes) : _bytes = bytes, _error = null;

  /// Fails every tile with a 404, or with [error] (for example a network
  /// failure, to test the "no connection" banner).
  OsmFakeTileDownloader.failing([OsmTileDownloadException? error])
    : _bytes = null,
      _error = error ?? const OsmTileDownloadException('404', statusCode: 404);

  final Uint8List? _bytes;
  final OsmTileDownloadException? _error;

  /// Tile addresses requested so far, in order.
  final List<Uri> requested = [];

  /// Whether [close] was called.
  bool closed = false;

  @override
  Future<OsmTileResponse> download(
    Uri url,
    OsmTileCancelToken cancelToken,
  ) async {
    requested.add(url);
    final error = _error;
    if (error != null) throw error;
    return OsmTileResponse(bytes: _bytes!, expiresAt: DateTime.utc(2100));
  }

  @override
  void close() => closed = true;

  /// A valid 1x1 transparent PNG.
  static final Uint8List _transparentPng = Uint8List.fromList(const [
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, //
    0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01, //
    0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00, //
    0x0D, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00, //
    0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49, //
    0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82, //
  ]);
}
