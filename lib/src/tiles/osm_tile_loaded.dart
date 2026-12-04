part of 'osm_tile_status.dart';

/// The tile image is in memory and drawn.
final class OsmTileLoaded extends OsmTileStatus {
  /// Creates the status.
  const OsmTileLoaded();

  @override
  bool operator ==(Object other) => other is OsmTileLoaded;

  @override
  int get hashCode => (OsmTileLoaded).hashCode;
}
