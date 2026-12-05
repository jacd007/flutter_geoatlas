import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../projection/osm_tile_coordinates.dart';
import 'osm_tile_cancel_token.dart';
import 'osm_tile_disk_cache.dart';
import 'osm_tile_download_exception.dart';
import 'osm_tile_downloader.dart';
import 'osm_tile_memory_cache.dart';
import 'osm_tile_server.dart';
import 'osm_tile_status.dart';

/// Gets the tiles a layer needs into memory: memory cache first, then disk
/// cache, then network.
///
/// * Tiles load in the order given (center first) with at most
///   [maxConcurrentDownloads] at once.
/// * Downloads for tiles that are no longer needed are cancelled.
/// * A stale disk tile is shown at once and refreshed in the background.
/// * Transient failures (no connection, 5xx, 429) are retried with
///   exponential backoff up to once a minute, and at once when the network
///   comes back. Permanent failures (404, undecodable image) are retried
///   once [permanentErrorCooldown] has passed, the next time the map asks
///   for its tiles ([setNeeded], called on every camera change).
/// * Images larger than [maxImageDimension] pixels per side are rejected
///   before decoding, so a hostile server cannot exhaust memory.
///
/// Notifies listeners (batched per microtask) when tiles arrive.
final class OsmTileLoader extends ChangeNotifier {
  /// Creates a loader for [server].
  OsmTileLoader({
    required this.server,
    required OsmTileDownloader downloader,
    required OsmTileMemoryCache memoryCache,
    required OsmTileDiskCache diskCache,
    this.maxConcurrentDownloads = 4,
    DateTime Function()? clock,
  }) : assert(maxConcurrentDownloads > 0, 'need at least one download slot'),
       _downloader = downloader,
       _memory = memoryCache,
       _disk = diskCache,
       _clock = clock ?? _utcNow;

  /// Server the tiles come from.
  final OsmTileServer server;

  /// Simultaneous loads allowed.
  final int maxConcurrentDownloads;

  /// Longest wait between retries of a tile with transient errors.
  static const Duration maxRetryDelay = Duration(seconds: 60);

  /// Wait before retrying a tile that failed permanently (404, bad image).
  static const Duration permanentErrorCooldown = Duration(minutes: 10);

  /// Largest accepted tile width or height in pixels.
  static const int maxImageDimension = 1024;

  /// Error records kept for tiles that are no longer needed.
  static const int _maxErrorRecords = 512;

  final OsmTileDownloader _downloader;
  final OsmTileMemoryCache _memory;
  final OsmTileDiskCache _disk;
  final DateTime Function() _clock;

  final Map<String, OsmTileCancelToken> _inFlight = {};
  final Map<String, OsmTileError> _errors = {};
  final Map<String, int> _attempts = {};
  final Set<Timer> _retryTimers = {};
  LinkedHashMap<String, OsmTileCoordinates> _needed = LinkedHashMap();
  List<OsmTileCoordinates> _lastRequested = const [];
  final List<OsmTileCoordinates> _queue = [];
  final ValueNotifier<bool> _networkUnavailable = ValueNotifier(false);
  bool _disposed = false;
  bool _notifyScheduled = false;

  /// `true` after a download failed because the server could not be
  /// reached ([OsmTileDownloadException.isNetworkFailure]); `false` again
  /// after a download succeeds.
  ValueListenable<bool> get networkUnavailable => _networkUnavailable;

  /// Number of loads running.
  int get activeLoads => _inFlight.length;

  /// Cache key of [tile] (its column is wrapped first).
  String keyOf(OsmTileCoordinates tile) => keyFor(server, tile);

  /// Cache key of [tile] from [server], shared by every cache and store.
  static String keyFor(OsmTileServer server, OsmTileCoordinates tile) {
    final t = tile.wrapped();
    return '${server.cacheKey}|${t.z}/${t.x}/${t.y}';
  }

  /// Image of [tile] if it is in memory. Has no side effects, so painters
  /// can call it.
  ui.Image? imageFor(OsmTileCoordinates tile) => _memory.peek(keyOf(tile));

  /// Loading state of [tile].
  OsmTileStatus statusOf(OsmTileCoordinates tile) {
    final key = keyOf(tile);
    if (_memory.contains(key)) return const OsmTileLoaded();
    return _errors[key] ?? const OsmTileLoading();
  }

  /// Declares the tiles to show, most important first. Starts loading the
  /// missing ones and cancels loads no longer needed.
  void setNeeded(List<OsmTileCoordinates> tiles) {
    if (_disposed) return;
    // Called on every camera frame; while the tile set is unchanged only
    // failed tiles whose wait has ended need work (permanent errors have no
    // timer).
    if (listEquals(tiles, _lastRequested)) {
      if (_errors.keys.any(
        (key) =>
            _needed.containsKey(key) &&
            !_inFlight.containsKey(key) &&
            !_isWaitingForRetry(key) &&
            !_queue.any((tile) => keyOf(tile) == key),
      )) {
        _rebuildQueue();
      }
      return;
    }
    _lastRequested = List.unmodifiable(tiles);
    final needed = LinkedHashMap<String, OsmTileCoordinates>();
    for (final tile in tiles) {
      final wrapped = tile.wrapped();
      needed.putIfAbsent(keyOf(wrapped), () => wrapped);
    }
    _needed = needed;
    _memory.reserve(needed.length * _bytesPerTile);
    for (final entry in _inFlight.entries.toList()) {
      if (!needed.containsKey(entry.key)) {
        entry.value.cancel();
        _inFlight.remove(entry.key);
      }
    }
    _pruneErrors();
    _rebuildQueue();
  }

  void _rebuildQueue() {
    _queue.clear();
    for (final MapEntry(:key, :value) in _needed.entries) {
      // get() also marks the tile as recently used.
      if (_memory.get(key) != null || _inFlight.containsKey(key)) continue;
      if (_isWaitingForRetry(key)) continue;
      _queue.add(value);
    }
    _pump();
  }

  /// Keeps the error records bounded: drops expired ones for tiles no
  /// longer needed, then the oldest beyond [_maxErrorRecords].
  void _pruneErrors() {
    final now = _clock();
    _errors.removeWhere((key, error) {
      if (_needed.containsKey(key)) return false;
      final retryAt = error.retryAt;
      return retryAt == null || !now.isBefore(retryAt);
    });
    while (_errors.length > _maxErrorRecords) {
      final oldest = _errors.keys.firstWhere(
        (key) => !_needed.containsKey(key),
        orElse: () => _errors.keys.first,
      );
      _errors.remove(oldest);
    }
    _attempts.removeWhere((key, _) => !_errors.containsKey(key));
  }

  /// Decoded size of one tile, from the last decoded image (256 px tiles by
  /// default, 512 px for retina servers).
  int get _bytesPerTile => _lastTileBytes;
  int _lastTileBytes = 256 * 256 * 4;

  @override
  void dispose() {
    _disposed = true;
    for (final token in _inFlight.values) {
      token.cancel();
    }
    _inFlight.clear();
    for (final timer in _retryTimers) {
      timer.cancel();
    }
    _retryTimers.clear();
    _networkUnavailable.dispose();
    super.dispose();
  }

  bool _isWaitingForRetry(String key) {
    final retryAt = _errors[key]?.retryAt;
    return retryAt != null && _clock().isBefore(retryAt);
  }

  void _pump() {
    while (!_disposed &&
        _inFlight.length < maxConcurrentDownloads &&
        _queue.isNotEmpty) {
      final tile = _queue.removeAt(0);
      final key = keyOf(tile);
      if (_memory.contains(key) || _inFlight.containsKey(key)) continue;
      final token = OsmTileCancelToken();
      _inFlight[key] = token;
      unawaited(_load(tile, key, token));
    }
  }

  Future<void> _load(
    OsmTileCoordinates tile,
    String key,
    OsmTileCancelToken token,
  ) async {
    try {
      final cached = await _disk.read(key);
      if (token.isCancelled) return;
      if (cached != null) {
        final image = await _tryDecode(cached.bytes);
        if (token.isCancelled) {
          image?.dispose();
          return;
        }
        if (image != null) {
          _store(key, image);
          if (!cached.isExpiredAt(_clock())) return;
        }
      }
      final response = await _downloader.download(server.urlFor(tile), token);
      if (token.isCancelled) return;
      final image = await _decode(response.bytes);
      if (token.isCancelled) {
        image.dispose();
        return;
      }
      _store(key, image);
      _onNetworkBack();
      final expiresAt = response.expiresAt;
      if (expiresAt != null) {
        unawaited(_disk.write(key, response.bytes, expiresAt));
      }
    } on Object catch (error) {
      if (!token.isCancelled && !_memory.contains(key)) {
        _fail(key, error);
        if (error is OsmTileDownloadException && error.isNetworkFailure) {
          unawaited(_loadSavedAncestor(tile));
        }
      }
    } finally {
      if (identical(_inFlight[key], token)) _inFlight.remove(key);
      _pump();
    }
  }

  /// Without a connection, loads the nearest ancestor of [tile] saved on
  /// disk (up to [maxSavedAncestorLevels] zoom levels up), so the painter
  /// can draw it enlarged instead of an empty square.
  Future<void> _loadSavedAncestor(OsmTileCoordinates tile) async {
    OsmTileCoordinates? ancestor = tile.wrapped();
    for (var level = 1; level <= maxSavedAncestorLevels; level++) {
      ancestor = ancestor?.parent;
      if (ancestor == null || _disposed) return;
      final key = keyOf(ancestor);
      if (_memory.contains(key)) return;
      try {
        final cached = await _disk.read(key);
        if (cached == null) continue;
        final image = await _tryDecode(cached.bytes);
        if (image == null) continue;
        if (_disposed) {
          image.dispose();
          return;
        }
        _store(key, image);
        return;
      } on Object {
        return;
      }
    }
  }

  /// How many zoom levels up [_loadSavedAncestor] looks. Matches the
  /// painter's fallback depth.
  static const int maxSavedAncestorLevels = 4;

  void _store(String key, ui.Image image) {
    _lastTileBytes = image.width * image.height * 4;
    _memory.put(key, image);
    _errors.remove(key);
    _attempts.remove(key);
    _scheduleNotify();
  }

  void _fail(String key, Object error) {
    final attempts = (_attempts[key] ?? 0) + 1;
    _attempts[key] = attempts;
    final transient = error is OsmTileDownloadException && error.isTransient;
    if (error is OsmTileDownloadException && error.isNetworkFailure) {
      _networkUnavailable.value = true;
    }
    final delay = transient
        ? Duration(
            seconds: math.min(
              math.pow(2, attempts).toInt(),
              maxRetryDelay.inSeconds,
            ),
          )
        : permanentErrorCooldown;
    _errors[key] = OsmTileError(error, retryAt: _clock().add(delay));
    if (transient) {
      late final Timer timer;
      timer = Timer(delay, () {
        _retryTimers.remove(timer);
        final tile = _needed[key];
        if (_disposed || tile == null || _inFlight.containsKey(key)) return;
        _queue.add(tile);
        _pump();
      });
      _retryTimers.add(timer);
    }
    _scheduleNotify();
  }

  /// A download succeeded: the network is back, so tiles waiting after a
  /// connection error are retried now instead of after their backoff.
  void _onNetworkBack() {
    if (!_networkUnavailable.value) return;
    _networkUnavailable.value = false;
    _errors.removeWhere(
      (_, error) =>
          error.error is OsmTileDownloadException &&
          (error.error as OsmTileDownloadException).isNetworkFailure,
    );
    _rebuildQueue();
  }

  void _scheduleNotify() {
    if (_notifyScheduled || _disposed) return;
    _notifyScheduled = true;
    scheduleMicrotask(() {
      _notifyScheduled = false;
      if (!_disposed) notifyListeners();
    });
  }

  static Future<ui.Image?> _tryDecode(Uint8List bytes) async {
    try {
      return await _decode(bytes);
    } on Object {
      return null;
    }
  }

  /// Decodes [bytes], checking the image size from its header first: a
  /// small file can declare a huge image (a decompression bomb). An
  /// oversized image is decoded at 1x1 pixel, then rejected. Works on every
  /// platform, including the web.
  static Future<ui.Image> _decode(Uint8List bytes) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    var oversized = false;
    final codec = await ui.instantiateImageCodecWithSize(
      buffer,
      getTargetSize: (width, height) {
        if (width > maxImageDimension || height > maxImageDimension) {
          oversized = true;
          return const ui.TargetImageSize(width: 1, height: 1);
        }
        return ui.TargetImageSize(width: width, height: height);
      },
    );
    try {
      final image = (await codec.getNextFrame()).image;
      if (oversized) {
        image.dispose();
        throw const OsmTileDownloadException(
          'Tile image is larger than allowed',
        );
      }
      return image;
    } finally {
      codec.dispose();
    }
  }

  static DateTime _utcNow() => DateTime.now().toUtc();
}
