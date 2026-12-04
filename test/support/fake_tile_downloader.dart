import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_geoatlas/flutter_geoatlas.dart';

/// [OsmTileDownloader] whose downloads complete when the test says so, or
/// immediately with [autoRespond].
class FakeTileDownloader implements OsmTileDownloader {
  FakeTileDownloader({this.autoRespond});

  /// When set, every download completes at once with this result
  /// (an [OsmTileResponse] or an exception to throw).
  final Object? Function(Uri url)? autoRespond;

  final List<Uri> requested = [];
  final Map<Uri, Completer<OsmTileResponse>> pending = {};
  final List<Uri> cancelled = [];

  @override
  Future<OsmTileResponse> download(Uri url, OsmTileCancelToken cancelToken) {
    requested.add(url);
    final auto = autoRespond;
    if (auto != null) {
      final result = auto(url);
      if (result is OsmTileResponse) return Future.value(result);
      return Future.error(
        result ?? const OsmTileDownloadException('404', statusCode: 404),
      );
    }
    final completer = Completer<OsmTileResponse>();
    pending[url] = completer;
    cancelToken.onCancel(() {
      cancelled.add(url);
      if (!completer.isCompleted) {
        completer.completeError(const OsmTileDownloadException('Cancelled'));
      }
    });
    return completer.future;
  }

  /// Completes the pending download of [url] with [bytes].
  void succeed(Uri url, Uint8List bytes, {DateTime? expiresAt}) => pending
      .remove(url)!
      .complete(
        OsmTileResponse(
          bytes: bytes,
          expiresAt: expiresAt ?? DateTime.utc(2100),
        ),
      );

  /// Fails the pending download of [url] with [error].
  void fail(Uri url, OsmTileDownloadException error) =>
      pending.remove(url)!.completeError(error);

  @override
  void close() {}
}
