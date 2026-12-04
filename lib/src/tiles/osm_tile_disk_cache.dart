import 'dart:typed_data';

import 'osm_tile_response.dart';

/// Persistent storage for downloaded tiles, so they survive app restarts
/// and are not downloaded again while still valid.
abstract interface class OsmTileDiskCache {
  /// Stored tile for [key], or `null` when absent. May be expired: check
  /// [OsmTileResponse.isExpiredAt].
  Future<OsmTileResponse?> read(String key);

  /// Stores [bytes] for [key] until [expiresAt].
  Future<void> write(String key, Uint8List bytes, DateTime expiresAt);

  /// Deletes every stored tile.
  Future<void> clear();
}
