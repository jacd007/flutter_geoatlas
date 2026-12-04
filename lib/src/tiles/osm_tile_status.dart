part 'osm_tile_loading.dart';
part 'osm_tile_loaded.dart';
part 'osm_tile_error.dart';

/// Loading state of one tile. Sealed, so a `switch` covers every case.
sealed class OsmTileStatus {
  const OsmTileStatus();
}
