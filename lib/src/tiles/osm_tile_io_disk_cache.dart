import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'osm_tile_disk_cache.dart';
import 'osm_tile_response.dart';

/// [OsmTileDiskCache] in a directory of files. Used on Android, iOS and
/// macOS.
///
/// Each file stores its own key, so a hash collision or a tampered file is
/// detected and ignored. Files are written atomically. When the total size
/// exceeds [maxBytes], the least recently used tiles are deleted in a
/// background isolate.
final class OsmTileIoDiskCache implements OsmTileDiskCache {
  /// Creates a cache in [directory], by default a `flutter_geoatlas_tiles`
  /// folder in a location private to the app or user:
  ///
  /// * Android, iOS, macOS: the app's own temporary directory (inside its
  ///   sandbox, or the per-user temporary directory on macOS).
  /// * Linux: `$XDG_CACHE_HOME` or `~/.cache`; Windows: `%LOCALAPPDATA%`.
  ///   The shared `/tmp` is avoided there, because other local users could
  ///   plant files in it.
  OsmTileIoDiskCache({
    Directory? directory,
    this.maxBytes = 100 * 1024 * 1024,
    this.trims = true,
  }) : directory =
           directory ??
           Directory('${defaultBasePath()}/flutter_geoatlas_tiles');

  /// Folder that holds the default cache directory on this platform.
  static String defaultBasePath() {
    final env = Platform.environment;
    if (Platform.isLinux) {
      final xdg = env['XDG_CACHE_HOME'];
      if (xdg != null && xdg.startsWith('/')) return xdg;
      final home = env['HOME'];
      if (home != null && home.isNotEmpty) return '$home/.cache';
    } else if (Platform.isWindows) {
      final local = env['LOCALAPPDATA'];
      if (local != null && local.isNotEmpty) return local;
    }
    return Directory.systemTemp.path;
  }

  static final Random _random = Random.secure();

  /// Folder holding the tiles.
  final Directory directory;

  /// Size limit in bytes.
  final int maxBytes;

  /// Whether old tiles are deleted to stay under [maxBytes]. Off for stores
  /// that must keep everything (downloaded offline regions).
  final bool trims;

  /// Whether a tile is stored for [key], without reading it.
  // A single existence check; the asynchronous call keeps it off the UI
  // isolate's critical path during long region downloads.
  // ignore: avoid_slow_async_io
  Future<bool> contains(String key) => _fileFor(key).exists();

  /// Total size of the stored tiles in bytes, measured in a background
  /// isolate.
  Future<int> sizeInBytes() {
    final path = directory.path;
    return Isolate.run(() {
      final folder = Directory(path);
      if (!folder.existsSync()) return 0;
      var total = 0;
      for (final entity in folder.listSync(followLinks: false)) {
        if (entity is File) total += entity.statSync().size;
      }
      return total;
    });
  }

  static const int _writesBetweenTrims = 64;
  int _writesSinceTrim = 0;
  bool _trimming = false;
  bool _created = false;

  @override
  Future<OsmTileResponse?> read(String key) async {
    final file = _fileFor(key);
    final Uint8List data;
    try {
      data = await file.readAsBytes();
    } on FileSystemException {
      return null;
    }
    final decoded = _decode(key, data);
    if (decoded != null) {
      // Mark as recently used for the LRU trim.
      unawaited(file.setLastModified(DateTime.now()).catchError((Object _) {}));
    }
    return decoded;
  }

  @override
  Future<void> write(String key, Uint8List bytes, DateTime expiresAt) async {
    try {
      await writeOrThrow(key, bytes, expiresAt);
    } on FileSystemException {
      return; // Disk full or unavailable: caching is best effort.
    }
  }

  /// Like [write], but throws a [FileSystemException] when the tile cannot
  /// be stored (disk full, folder unavailable), for stores that must know.
  Future<void> writeOrThrow(
    String key,
    Uint8List bytes,
    DateTime expiresAt,
  ) async {
    if (!_created) {
      await directory.create(recursive: true);
      _created = true;
    }
    final file = _fileFor(key);
    // Unpredictable name: concurrent writes of the same tile cannot tear
    // each other, and nobody can plant a file or link at that path.
    final temporary = File(
      '${file.path}.${_random.nextInt(1 << 32).toRadixString(16)}.tmp',
    );
    await temporary.writeAsBytes(_encode(key, bytes, expiresAt), flush: true);
    await temporary.rename(file.path);
    if (trims && ++_writesSinceTrim >= _writesBetweenTrims) {
      _writesSinceTrim = 0;
      unawaited(trim());
    }
  }

  @override
  Future<void> clear() async {
    try {
      await directory.delete(recursive: true);
    } on FileSystemException {
      // Already gone.
    }
    _created = false;
  }

  /// Deletes the least recently used tiles until the cache uses at most 80 %
  /// of [maxBytes]. Runs in a background isolate.
  Future<void> trim() async {
    if (_trimming) return;
    _trimming = true;
    final path = directory.path;
    final limit = maxBytes;
    try {
      await Isolate.run(() => _trimDirectory(path, limit));
    } on Object {
      // Best effort.
    } finally {
      _trimming = false;
    }
  }

  static const int _maxDateMs = 8640000000000000;

  static void _trimDirectory(String path, int limit) {
    final directory = Directory(path);
    if (!directory.existsSync()) return;
    final files = <(File, FileStat)>[];
    var total = 0;
    for (final entity in directory.listSync()) {
      // Leftover temporary files from interrupted writes are removed too.
      if (entity is File && entity.path.endsWith('.tmp')) {
        try {
          entity.deleteSync();
        } on FileSystemException {
          // In use by a running write.
        }
        continue;
      }
      if (entity is File) {
        final stat = entity.statSync();
        files.add((entity, stat));
        total += stat.size;
      }
    }
    if (total <= limit) return;
    files.sort((a, b) => a.$2.modified.compareTo(b.$2.modified));
    final target = limit * 0.8;
    for (final (file, stat) in files) {
      if (total <= target) break;
      try {
        file.deleteSync();
        total -= stat.size;
      } on FileSystemException {
        // Skip files in use.
      }
    }
  }

  File _fileFor(String key) => File('${directory.path}/${_fileName(key)}.tile');

  // Layout: [key length: u32][key utf8][expires ms: i64][image bytes].
  static Uint8List _encode(String key, Uint8List bytes, DateTime expiresAt) {
    final keyBytes = utf8.encode(key);
    final headerLength = 4 + keyBytes.length + 8;
    final out = Uint8List(headerLength + bytes.length);
    ByteData.sublistView(out)
      ..setUint32(0, keyBytes.length)
      ..setInt64(4 + keyBytes.length, expiresAt.millisecondsSinceEpoch);
    out
      ..setRange(4, 4 + keyBytes.length, keyBytes)
      ..setRange(headerLength, out.length, bytes);
    return out;
  }

  static OsmTileResponse? _decode(String key, Uint8List data) {
    if (data.length < 12) return null;
    final view = ByteData.sublistView(data);
    final keyLength = view.getUint32(0);
    if (keyLength > 4096 || data.length < 12 + keyLength) return null;
    final storedKey = utf8.decode(
      Uint8List.sublistView(data, 4, 4 + keyLength),
      allowMalformed: true,
    );
    if (storedKey != key) return null;
    final expiresMs = view.getInt64(4 + keyLength);
    // DateTime only supports ±8.64e15 ms; a corrupted value would throw.
    if (expiresMs.abs() > _maxDateMs) return null;
    return OsmTileResponse(
      bytes: Uint8List.sublistView(data, 12 + keyLength),
      expiresAt: DateTime.fromMillisecondsSinceEpoch(expiresMs, isUtc: true),
    );
  }

  /// File name for [key]: two 32-bit FNV-1a hashes with different seeds
  /// (64 bits in total). Written without 64-bit literals so the file also
  /// compiles for the web test runner.
  static String _fileName(String key) {
    final bytes = utf8.encode(key);
    String hash(int seed) {
      var value = seed;
      for (final byte in bytes) {
        value = ((value ^ byte) * 0x01000193) & 0xFFFFFFFF;
      }
      return value.toRadixString(16).padLeft(8, '0');
    }

    return '${hash(0x811C9DC5)}${hash(0x050C5D1F)}';
  }
}
