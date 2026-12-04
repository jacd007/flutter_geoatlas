part of 'osm_tile_status.dart';

/// The tile is being read from the disk cache or downloaded, or waits for a
/// free download slot.
final class OsmTileLoading extends OsmTileStatus {
  /// Creates the status.
  const OsmTileLoading();

  @override
  bool operator ==(Object other) => other is OsmTileLoading;

  @override
  int get hashCode => (OsmTileLoading).hashCode;
}
