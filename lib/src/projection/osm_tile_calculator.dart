import 'dart:ui' show Offset, Size;

import '../geo/geo_lat_lng.dart';
import '../geo/geo_lat_lng_bounds.dart';
import 'geo_web_mercator_projection.dart';
import 'osm_tile_coordinates.dart';

/// Slippy-map tile math: which tile contains a coordinate, what area a tile
/// covers and which tiles a viewport needs.
abstract final class OsmTileCalculator {
  /// How many zoom levels above the camera tiles may be drawn (shrunk)
  /// before [visibleTiles] gives up on them.
  static const double maxDownscaleLevels = 1.5;

  /// Integer zoom whose tiles are drawn for a camera at [zoom], clamped to
  /// `[minZoom, maxZoom]`.
  ///
  /// Rounds to the nearest level, so tiles are drawn between 0.71x and 1.41x
  /// of their native size and stay sharp.
  static int tileZoomFor(
    double zoom, {
    int minZoom = 0,
    int maxZoom = OsmTileCoordinates.maxZoom,
  }) => zoom.round().clamp(minZoom, maxZoom);

  /// Tile at [zoom] that contains [coordinate].
  static OsmTileCoordinates tileAt(GeoLatLng coordinate, int zoom) {
    final pixel = GeoWebMercatorProjection.toWorldPixel(
      coordinate,
      zoom.toDouble(),
      tileSize: 1,
    );
    final last = (1 << zoom) - 1;
    return OsmTileCoordinates(
      zoom,
      pixel.dx.floor().clamp(0, last),
      pixel.dy.floor().clamp(0, last),
    );
  }

  /// Area covered by [tile].
  static GeoLatLngBounds boundsOf(OsmTileCoordinates tile) {
    final t = tile.wrapped();
    final z = t.z.toDouble();
    final northWest = GeoWebMercatorProjection.fromWorldPixel(
      Offset(t.x.toDouble(), t.y.toDouble()),
      z,
      tileSize: 1,
    );
    final southEast = GeoWebMercatorProjection.fromWorldPixel(
      Offset(t.x + 1.0, t.y + 1.0),
      z,
      tileSize: 1,
    );
    // The east edge of the last column is +180, not the wrapped -180.
    final east = t.x + 1 == t.tilesPerSide ? 180.0 : southEast.longitude;
    return GeoLatLngBounds(
      south: southEast.latitude,
      west: northWest.longitude,
      north: northWest.latitude,
      east: east,
    );
  }

  /// Tiles needed to fill a [viewport] centered on [center] at camera
  /// [zoom], drawn at [tileZoom] (see [tileZoomFor]).
  ///
  /// Columns are not wrapped, so tiles of repeated world copies keep their
  /// position; call [OsmTileCoordinates.wrapped] before downloading. Rows
  /// outside the world are skipped. [buffer] adds extra rings of tiles
  /// around the viewport to preload. The list is sorted from the center
  /// outwards, which is the order they should load in.
  ///
  /// Returns no tiles when [tileZoom] is more than [maxDownscaleLevels]
  /// above [zoom] (a server whose `minZoom` is far above the camera): the
  /// tiles would be tiny and fill the screen by the thousand.
  static List<OsmTileCoordinates> visibleTiles({
    required GeoLatLng center,
    required double zoom,
    required int tileZoom,
    required Size viewport,
    int tileSize = GeoWebMercatorProjection.defaultTileSize,
    int buffer = 0,
  }) {
    if (tileZoom - zoom > maxDownscaleLevels) return const [];
    final centerPixel = GeoWebMercatorProjection.toWorldPixel(
      center,
      tileZoom.toDouble(),
      tileSize: tileSize,
    );
    // Viewport measured in pixels of the tile zoom level.
    final scale =
        GeoWebMercatorProjection.worldSize(zoom, tileSize: 1) /
        GeoWebMercatorProjection.worldSize(tileZoom.toDouble(), tileSize: 1);
    final halfWidth = viewport.width / scale / 2;
    final halfHeight = viewport.height / scale / 2;

    final firstX = ((centerPixel.dx - halfWidth) / tileSize).floor() - buffer;
    final lastX = ((centerPixel.dx + halfWidth) / tileSize).ceil() - 1 + buffer;
    final lastRow = (1 << tileZoom) - 1;
    final firstY = (((centerPixel.dy - halfHeight) / tileSize).floor() - buffer)
        .clamp(0, lastRow);
    final lastY =
        (((centerPixel.dy + halfHeight) / tileSize).ceil() - 1 + buffer).clamp(
          0,
          lastRow,
        );

    final centerTile = Offset(
      centerPixel.dx / tileSize - 0.5,
      centerPixel.dy / tileSize - 0.5,
    );
    final tiles = <OsmTileCoordinates>[
      for (var y = firstY; y <= lastY; y++)
        for (var x = firstX; x <= lastX; x++)
          OsmTileCoordinates(tileZoom, x, y),
    ];
    tiles.sort((a, b) {
      final da =
          (Offset(a.x.toDouble(), a.y.toDouble()) - centerTile).distanceSquared;
      final db =
          (Offset(b.x.toDouble(), b.y.toDouble()) - centerTile).distanceSquared;
      return da.compareTo(db);
    });
    return tiles;
  }
}
