import '../geo/geo_lat_lng_bounds.dart';
import '../projection/osm_tile_calculator.dart';
import '../projection/osm_tile_coordinates.dart';

/// Tiles of an area over a zoom range, for offline downloads. Internal.
abstract final class OsmOfflineRegion {
  /// Number of tiles covering [bounds] from [minZoom] to [maxZoom].
  static int tileCount(GeoLatLngBounds bounds, int minZoom, int maxZoom) {
    var count = 0;
    for (var zoom = minZoom; zoom <= maxZoom; zoom++) {
      final (columns, rows) = span(bounds, zoom);
      count += columns.length * rows.length;
    }
    return count;
  }

  /// Every tile covering [bounds] from [minZoom] to [maxZoom], lowest zoom
  /// first.
  static Iterable<OsmTileCoordinates> tiles(
    GeoLatLngBounds bounds,
    int minZoom,
    int maxZoom,
  ) sync* {
    for (var zoom = minZoom; zoom <= maxZoom; zoom++) {
      final (columns, rows) = span(bounds, zoom);
      for (final y in rows) {
        for (final x in columns) {
          yield OsmTileCoordinates(zoom, x, y);
        }
      }
    }
  }

  /// Columns and rows of the tiles covering [bounds] at [zoom]; columns
  /// wrap when the bounds cross the antimeridian.
  static (List<int>, List<int>) span(GeoLatLngBounds bounds, int zoom) {
    final northWest = OsmTileCalculator.tileAt(bounds.northWest, zoom);
    final southEast = OsmTileCalculator.tileAt(bounds.southEast, zoom);
    final size = 1 << zoom;
    final columns = <int>[];
    var x = northWest.x;
    while (true) {
      columns.add(x);
      if (x == southEast.x || columns.length >= size) break;
      x = (x + 1) % size;
    }
    return (columns, [for (var y = northWest.y; y <= southEast.y; y++) y]);
  }
}
