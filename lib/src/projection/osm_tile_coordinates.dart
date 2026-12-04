import 'package:flutter/foundation.dart' show immutable;

/// Address of one map tile in the slippy-map scheme used by OpenStreetMap:
/// zoom [z], column [x] and row [y].
///
/// At zoom `z` the world has `2^z` columns and `2^z` rows; `(0, 0)` is the
/// north-west tile. [x] may fall outside `[0, 2^z)` for the repeated copies
/// of the world drawn left and right of the original. Use [wrapped] to get
/// the real tile to download.
@immutable
final class OsmTileCoordinates {
  /// Creates tile coordinates. [z] must be within `[0, maxZoom]` and [y]
  /// within `[0, 2^z)`.
  const OsmTileCoordinates(this.z, this.x, this.y)
    : assert(z >= 0 && z <= maxZoom, 'z must be within [0, $maxZoom]'),
      assert(y >= 0, 'y must not be negative');

  /// Highest supported zoom. Kept at 30 so every tile index fits in the
  /// integer range of all platforms, including the web.
  static const int maxZoom = 30;

  /// Zoom level.
  final int z;

  /// Column, counted from the antimeridian eastwards.
  final int x;

  /// Row, counted from the north edge southwards.
  final int y;

  /// Number of columns (and rows) at zoom [z].
  int get tilesPerSide => 1 << z;

  /// Copy with [x] wrapped into `[0, tilesPerSide)`.
  OsmTileCoordinates wrapped() {
    final count = tilesPerSide;
    final wrappedX = ((x % count) + count) % count;
    return wrappedX == x ? this : OsmTileCoordinates(z, wrappedX, y);
  }

  /// The tile one zoom level up that contains this one, or `null` at zoom 0.
  OsmTileCoordinates? get parent {
    if (z == 0) return null;
    final tile = wrapped();
    return OsmTileCoordinates(z - 1, tile.x ~/ 2, tile.y ~/ 2);
  }

  /// The four tiles one zoom level down that make up this one, in the order
  /// north-west, north-east, south-west, south-east.
  List<OsmTileCoordinates> get children {
    final tile = wrapped();
    final childZ = z + 1;
    final left = tile.x * 2;
    final top = tile.y * 2;
    return [
      OsmTileCoordinates(childZ, left, top),
      OsmTileCoordinates(childZ, left + 1, top),
      OsmTileCoordinates(childZ, left, top + 1),
      OsmTileCoordinates(childZ, left + 1, top + 1),
    ];
  }

  @override
  bool operator ==(Object other) =>
      other is OsmTileCoordinates &&
      other.z == z &&
      other.x == x &&
      other.y == y;

  @override
  int get hashCode => Object.hash(z, x, y);

  /// The `z/x/y` form used in tile URLs.
  @override
  String toString() => '$z/$x/$y';
}
