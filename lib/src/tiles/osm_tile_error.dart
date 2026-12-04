part of 'osm_tile_status.dart';

/// The tile could not be loaded. It is tried again after [retryAt]:
/// soon for transient errors (no connection, server busy), after a long
/// cooldown for permanent ones (missing tile, invalid image).
final class OsmTileError extends OsmTileStatus {
  /// Creates the status.
  const OsmTileError(this.error, {this.retryAt});

  /// What went wrong.
  final Object error;

  /// When the next attempt is allowed.
  final DateTime? retryAt;
}
