import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'osm_tile_cancel_token.dart';
import 'osm_tile_download_exception.dart';
import 'osm_tile_downloader.dart';
import 'osm_tile_response.dart';

/// [OsmTileDownloader] using the browser `fetch` API. Used on the web.
///
/// The browser manages TLS, caching (HTTP cache) and the User-Agent; the
/// tile server must allow cross-origin requests (CORS), which
/// tile.openstreetmap.org does. Requests are sent without cookies.
final class OsmTileWebDownloader implements OsmTileDownloader {
  /// Creates a downloader.
  OsmTileWebDownloader({this.maxBytes = 2 * 1024 * 1024});

  /// Largest accepted tile, in bytes.
  final int maxBytes;

  /// Browsers cache tiles themselves; this only limits in-memory reuse.
  static const Duration _memoryLifetime = Duration(hours: 1);

  @override
  Future<OsmTileResponse> download(
    Uri url,
    OsmTileCancelToken cancelToken,
  ) async {
    if (cancelToken.isCancelled) {
      throw const OsmTileDownloadException('Cancelled');
    }
    final abortConstructor = globalContext.getProperty<JSFunction?>(
      'AbortController'.toJS,
    );
    final abort = abortConstructor?.callAsConstructor<JSObject>();
    if (abort != null) {
      cancelToken.onCancel(() => abort.callMethod<JSAny?>('abort'.toJS));
    }
    final init = JSObject()
      ..setProperty('mode'.toJS, 'cors'.toJS)
      ..setProperty('credentials'.toJS, 'omit'.toJS)
      ..setProperty('redirect'.toJS, 'follow'.toJS);
    if (abort != null) {
      init.setProperty('signal'.toJS, abort.getProperty<JSAny?>('signal'.toJS));
    }

    final JSObject response;
    try {
      response = await globalContext
          .callMethod<JSPromise<JSObject>>(
            'fetch'.toJS,
            url.toString().toJS,
            init,
          )
          .toDart;
    } on Object {
      throw OsmTileDownloadException(
        cancelToken.isCancelled ? 'Cancelled' : 'Network or CORS error',
        // The browser does not say which; both mean no usable answer.
        isNetworkFailure: !cancelToken.isCancelled,
      );
    }
    // Redirects are followed by the browser; only accept a final URL on the
    // same origin, like the native downloader.
    final finalUrl = Uri.tryParse(
      response.getProperty<JSString?>('url'.toJS)?.toDart ?? '',
    );
    if (finalUrl == null ||
        (finalUrl.hasAuthority &&
            (finalUrl.scheme != url.scheme ||
                finalUrl.host != url.host ||
                finalUrl.port != url.port))) {
      throw const OsmTileDownloadException('Redirect to another host refused');
    }
    final status = response.getProperty<JSNumber>('status'.toJS).toDartInt;
    if (status != 200) {
      throw OsmTileDownloadException(
        'Server answered $status',
        statusCode: status,
      );
    }
    final headers = response.getProperty<JSObject>('headers'.toJS);
    final contentType =
        headers
            .callMethod<JSString?>('get'.toJS, 'content-type'.toJS)
            ?.toDart ??
        '';
    if (!contentType.toLowerCase().startsWith('image/')) {
      throw const OsmTileDownloadException('Response is not an image');
    }
    final declaredLength = int.tryParse(
      headers
              .callMethod<JSString?>('get'.toJS, 'content-length'.toJS)
              ?.toDart ??
          '',
    );
    if (declaredLength != null && declaredLength > maxBytes) {
      throw const OsmTileDownloadException('Tile too large');
    }
    final Uint8List bytes;
    try {
      final buffer = await response
          .callMethod<JSPromise<JSArrayBuffer>>('arrayBuffer'.toJS)
          .toDart;
      bytes = buffer.toDart.asUint8List();
    } on Object {
      throw const OsmTileDownloadException(
        'Download interrupted',
        isNetworkFailure: true,
      );
    }
    if (bytes.length > maxBytes) {
      throw const OsmTileDownloadException('Tile too large');
    }
    return OsmTileResponse(
      bytes: bytes,
      expiresAt: DateTime.now().toUtc().add(_memoryLifetime),
    );
  }

  @override
  void close() {}
}
