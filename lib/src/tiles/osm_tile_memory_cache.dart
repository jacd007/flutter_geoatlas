import 'dart:collection';
import 'dart:ui' as ui;

/// Decoded tile images kept in memory, least recently used first out.
///
/// The limit is in bytes of decoded pixels (a 256 px tile takes 256 KB).
/// Evicted images are disposed right away, releasing their GPU memory; an
/// image already recorded in a frame stays valid until that frame is done.
final class OsmTileMemoryCache {
  /// Creates a cache holding up to [maxBytes] of decoded pixels.
  OsmTileMemoryCache({this.maxBytes = 64 * 1024 * 1024});

  /// Cache shared by every tile layer that does not get its own.
  static final OsmTileMemoryCache shared = OsmTileMemoryCache();

  /// Size limit in bytes, unless a layer [reserve]s more.
  final int maxBytes;

  int _reserved = 0;

  /// Effective limit: [maxBytes], raised to fit what layers on screen need.
  int get limitBytes => _reserved > maxBytes ? _reserved : maxBytes;

  /// Makes room for at least [bytes] of images, so the tiles on screen
  /// never evict each other (which would reload them in a loop on large
  /// screens). The latest call wins; pass 0 to return to [maxBytes].
  void reserve(int bytes) {
    _reserved = bytes;
    _evict();
  }

  final LinkedHashMap<String, ui.Image> _images = LinkedHashMap();
  int _bytes = 0;

  /// Bytes currently used.
  int get bytesUsed => _bytes;

  /// Number of images held.
  int get length => _images.length;

  /// Image for [key], or `null`. Marks it as recently used.
  ui.Image? get(String key) {
    final image = _images.remove(key);
    if (image != null) _images[key] = image;
    return image;
  }

  /// Image for [key] without changing its position in the LRU order.
  ui.Image? peek(String key) => _images[key];

  /// Whether an image is stored for [key].
  bool contains(String key) => _images.containsKey(key);

  /// Stores [image] under [key] and takes ownership of it: the cache
  /// disposes it when evicted or replaced.
  void put(String key, ui.Image image) {
    final previous = _images.remove(key);
    if (previous != null) {
      _bytes -= _sizeOf(previous);
      if (!identical(previous, image)) previous.dispose();
    }
    _images[key] = image;
    _bytes += _sizeOf(image);
    _evict();
  }

  /// Removes and disposes every image.
  void clear() {
    for (final image in _images.values) {
      image.dispose();
    }
    _images.clear();
    _bytes = 0;
  }

  void _evict() {
    // Always keep the newest image, even if it alone exceeds the limit.
    while (_bytes > limitBytes && _images.length > 1) {
      final oldestKey = _images.keys.first;
      final oldest = _images.remove(oldestKey)!;
      _bytes -= _sizeOf(oldest);
      oldest.dispose();
    }
  }

  static int _sizeOf(ui.Image image) => image.width * image.height * 4;
}
