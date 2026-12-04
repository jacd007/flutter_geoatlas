import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'osm_tile_cache_policy.dart';
import 'osm_tile_cancel_token.dart';
import 'osm_tile_download_exception.dart';
import 'osm_tile_downloader.dart';
import 'osm_tile_response.dart';
import 'osm_user_agent.dart';

/// [OsmTileDownloader] using `dart:io` [HttpClient]. Used on Android, iOS
/// and macOS.
///
/// Security measures: TLS certificates are always validated, redirects are
/// followed only to the same scheme and host, responses must be images and
/// may not exceed [maxBytes].
final class OsmTileIoDownloader implements OsmTileDownloader {
  /// Creates a downloader. When [userAgent] is `null`, one is built from the
  /// app id with `OsmUserAgent.resolve()`.
  OsmTileIoDownloader({
    String? userAgent,
    HttpClient? client,
    this.timeout = const Duration(seconds: 15),
    this.maxBytes = 2 * 1024 * 1024,
    this.maxRedirects = 3,
    this.totalTimeout = const Duration(seconds: 30),
  }) : _userAgent = userAgent,
       _client = client ?? HttpClient() {
    _client
      ..connectionTimeout = timeout
      ..idleTimeout = const Duration(seconds: 30)
      ..maxConnectionsPerHost = 4;
  }

  final HttpClient _client;
  final String? _userAgent;

  /// Time limit for connecting and for each response.
  final Duration timeout;

  /// Largest accepted tile, in bytes.
  final int maxBytes;

  /// How many same-host redirects are followed.
  final int maxRedirects;

  /// Limit for a whole download, so a server sending a trickle of bytes
  /// cannot hold a download slot indefinitely.
  final Duration totalTimeout;

  @override
  Future<OsmTileResponse> download(
    Uri url,
    OsmTileCancelToken cancelToken,
  ) async {
    // A private token aborts the request on the caller's cancellation or on
    // the deadline; the caller's token stays untouched, so a timeout is
    // reported as a (retryable) failure rather than a cancellation.
    final inner = OsmTileCancelToken();
    cancelToken.onCancel(inner.cancel);
    var timedOut = false;
    final deadline = Timer(totalTimeout, () {
      timedOut = true;
      inner.cancel();
    });
    try {
      return await _download(url, inner);
    } on OsmTileDownloadException {
      if (timedOut) {
        throw const OsmTileDownloadException(
          'Download took too long',
          isNetworkFailure: true,
        );
      }
      rethrow;
    } finally {
      deadline.cancel();
    }
  }

  Future<OsmTileResponse> _download(
    Uri url,
    OsmTileCancelToken cancelToken,
  ) async {
    final userAgent = _userAgent ?? await OsmUserAgent.resolve();
    var current = url;
    for (var redirects = 0; ; redirects++) {
      _throwIfCancelled(cancelToken);
      final HttpClientRequest request;
      try {
        request = await _client.getUrl(current).timeout(timeout);
      } on TimeoutException {
        throw const OsmTileDownloadException(
          'Connection timed out',
          isNetworkFailure: true,
        );
      } on IOException catch (error) {
        throw OsmTileDownloadException(
          'Network error: ${error.runtimeType}',
          isNetworkFailure: true,
        );
      }
      cancelToken.onCancel(() => request.abort());
      request
        ..followRedirects = false
        ..headers.set(HttpHeaders.userAgentHeader, userAgent)
        ..headers.set(
          HttpHeaders.acceptHeader,
          'image/png,image/jpeg,image/webp,image/*;q=0.8',
        );

      final HttpClientResponse response;
      try {
        response = await request.close().timeout(timeout);
      } on TimeoutException {
        request.abort();
        throw const OsmTileDownloadException(
          'Response timed out',
          isNetworkFailure: true,
        );
      } on IOException catch (error) {
        _throwIfCancelled(cancelToken);
        throw OsmTileDownloadException(
          'Network error: ${error.runtimeType}',
          isNetworkFailure: true,
        );
      }

      if (response.isRedirect) {
        await _discard(response);
        if (redirects >= maxRedirects) {
          throw const OsmTileDownloadException('Too many redirects');
        }
        current = _redirectTarget(current, response);
        continue;
      }
      if (response.statusCode != HttpStatus.ok) {
        await _discard(response);
        throw OsmTileDownloadException(
          'Server answered ${response.statusCode}',
          statusCode: response.statusCode,
        );
      }
      final contentType = response.headers.contentType;
      if (contentType == null || contentType.primaryType != 'image') {
        await _discard(response);
        throw const OsmTileDownloadException('Response is not an image');
      }
      if (response.contentLength > maxBytes) {
        await _discard(response);
        throw const OsmTileDownloadException('Tile too large');
      }
      final bytes = await _readLimited(response, cancelToken);
      return OsmTileResponse(
        bytes: bytes,
        expiresAt: OsmTileCachePolicy.expiresAt(
          now: DateTime.now().toUtc(),
          cacheControl: response.headers.value(HttpHeaders.cacheControlHeader),
          expires: response.headers.value(HttpHeaders.expiresHeader),
        ),
      );
    }
  }

  @override
  void close() => _client.close(force: true);

  Uri _redirectTarget(Uri from, HttpClientResponse response) {
    final location = response.headers.value(HttpHeaders.locationHeader);
    final target = location == null ? null : from.resolve(location);
    if (target == null ||
        target.scheme != from.scheme ||
        target.host != from.host ||
        target.port != from.port) {
      throw const OsmTileDownloadException('Redirect to another host refused');
    }
    return target;
  }

  Future<Uint8List> _readLimited(
    HttpClientResponse response,
    OsmTileCancelToken cancelToken,
  ) async {
    final builder = BytesBuilder(copy: false);
    try {
      await for (final chunk in response.timeout(timeout)) {
        _throwIfCancelled(cancelToken);
        builder.add(chunk);
        if (builder.length > maxBytes) {
          throw const OsmTileDownloadException('Tile too large');
        }
      }
    } on TimeoutException {
      throw const OsmTileDownloadException(
        'Download timed out',
        isNetworkFailure: true,
      );
    } on IOException catch (error) {
      _throwIfCancelled(cancelToken);
      throw OsmTileDownloadException(
        'Network error: ${error.runtimeType}',
        isNetworkFailure: true,
      );
    }
    return builder.takeBytes();
  }

  static Future<void> _discard(HttpClientResponse response) =>
      response.drain<void>().catchError((Object _) {});

  static void _throwIfCancelled(OsmTileCancelToken token) {
    if (token.isCancelled) {
      throw const OsmTileDownloadException('Cancelled');
    }
  }
}
