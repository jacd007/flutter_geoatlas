import 'dart:ui';

import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('OsmTileCoordinates', () {
    test('equality, hashCode and z/x/y text', () {
      expect(
        const OsmTileCoordinates(3, 4, 5),
        const OsmTileCoordinates(3, 4, 5),
      );
      expect(
        const OsmTileCoordinates(3, 4, 5).hashCode,
        const OsmTileCoordinates(3, 4, 5).hashCode,
      );
      expect(const OsmTileCoordinates(3, 4, 5).toString(), '3/4/5');
    });

    test('wrapped moves repeated world copies back into range', () {
      expect(
        const OsmTileCoordinates(2, -1, 0).wrapped(),
        const OsmTileCoordinates(2, 3, 0),
      );
      expect(
        const OsmTileCoordinates(2, 9, 1).wrapped(),
        const OsmTileCoordinates(2, 1, 1),
      );
      const inside = OsmTileCoordinates(2, 2, 2);
      expect(identical(inside.wrapped(), inside), isTrue);
    });

    test('parent and children', () {
      expect(
        const OsmTileCoordinates(3, 5, 6).parent,
        const OsmTileCoordinates(2, 2, 3),
      );
      expect(const OsmTileCoordinates(0, 0, 0).parent, isNull);
      expect(const OsmTileCoordinates(1, 1, 0).children, const [
        OsmTileCoordinates(2, 2, 0),
        OsmTileCoordinates(2, 3, 0),
        OsmTileCoordinates(2, 2, 1),
        OsmTileCoordinates(2, 3, 1),
      ]);
    });

    test('asserts on invalid zoom or row', () {
      expect(() => OsmTileCoordinates(-1, 0, 0), throwsAssertionError);
      expect(() => OsmTileCoordinates(31, 0, 0), throwsAssertionError);
      expect(() => OsmTileCoordinates(1, 0, -1), throwsAssertionError);
    });
  });

  group('OsmTileCalculator.tileAt', () {
    test('known tiles', () {
      // London at zoom 10 is tile 10/511/340.
      expect(
        OsmTileCalculator.tileAt(const GeoLatLng(51.5074, -0.1278), 10),
        const OsmTileCoordinates(10, 511, 340),
      );
      // Null Island sits on the corner shared by the four zoom-1 tiles.
      expect(
        OsmTileCalculator.tileAt(const GeoLatLng(0, 0), 1),
        const OsmTileCoordinates(1, 1, 1),
      );
      expect(
        OsmTileCalculator.tileAt(const GeoLatLng(10, 10), 0),
        const OsmTileCoordinates(0, 0, 0),
      );
    });

    test('edges of the world stay inside the grid', () {
      expect(
        OsmTileCalculator.tileAt(const GeoLatLng(-90, 180), 3),
        const OsmTileCoordinates(3, 7, 7),
      );
      expect(
        OsmTileCalculator.tileAt(const GeoLatLng(90, -180), 3),
        const OsmTileCoordinates(3, 0, 0),
      );
    });
  });

  group('OsmTileCalculator.boundsOf', () {
    test('zoom 0 covers the whole projected world', () {
      final bounds = OsmTileCalculator.boundsOf(
        const OsmTileCoordinates(0, 0, 0),
      );
      expect(bounds.west, -180);
      expect(bounds.east, 180);
      expect(bounds.north, closeTo(GeoWebMercatorProjection.maxLatitude, 1e-9));
      expect(
        bounds.south,
        closeTo(-GeoWebMercatorProjection.maxLatitude, 1e-9),
      );
    });

    test('a tile contains the coordinate that produced it', () {
      const london = GeoLatLng(51.5074, -0.1278);
      final tile = OsmTileCalculator.tileAt(london, 15);
      expect(OsmTileCalculator.boundsOf(tile).contains(london), isTrue);
    });

    test('north-east quarter at zoom 1', () {
      final bounds = OsmTileCalculator.boundsOf(
        const OsmTileCoordinates(1, 1, 0),
      );
      expect(bounds.west, closeTo(0, 1e-9));
      expect(bounds.east, 180);
      expect(bounds.south, closeTo(0, 1e-9));
    });
  });

  group('OsmTileCalculator.tileZoomFor', () {
    test('rounds and clamps', () {
      expect(OsmTileCalculator.tileZoomFor(12.4), 12);
      expect(OsmTileCalculator.tileZoomFor(12.5), 13);
      expect(OsmTileCalculator.tileZoomFor(20.7, maxZoom: 19), 19);
      expect(OsmTileCalculator.tileZoomFor(-1), 0);
    });
  });

  group('OsmTileCalculator.visibleTiles', () {
    test('a 512x512 viewport at zoom 1 shows the four world tiles', () {
      final tiles = OsmTileCalculator.visibleTiles(
        center: const GeoLatLng(0, 0),
        zoom: 1,
        tileZoom: 1,
        viewport: const Size(512, 512),
      );
      expect(tiles.toSet(), {
        const OsmTileCoordinates(1, 0, 0),
        const OsmTileCoordinates(1, 1, 0),
        const OsmTileCoordinates(1, 0, 1),
        const OsmTileCoordinates(1, 1, 1),
      });
    });

    test('a wide viewport repeats the world sideways but not vertically', () {
      final tiles = OsmTileCalculator.visibleTiles(
        center: const GeoLatLng(0, 0),
        zoom: 0,
        tileZoom: 0,
        viewport: const Size(1000, 300),
      );
      expect(tiles.map((t) => t.x).toList()..sort(), [-2, -1, 0, 1, 2]);
      expect(tiles.every((t) => t.y == 0), isTrue);
      expect(tiles.first, const OsmTileCoordinates(0, 0, 0));
    });

    test('is sorted from the center outwards', () {
      final tiles = OsmTileCalculator.visibleTiles(
        center: const GeoLatLng(40.4168, -3.7038),
        zoom: 12,
        tileZoom: 12,
        viewport: const Size(800, 600),
      );
      final centerTile = OsmTileCalculator.tileAt(
        const GeoLatLng(40.4168, -3.7038),
        12,
      );
      expect(tiles.first, centerTile);
      // 800x600 needs at least 4x3 tiles and at most 5x4.
      expect(tiles.length, inInclusiveRange(12, 20));
    });

    test('fractional zoom scales the viewport', () {
      // At zoom 12.5 drawn with zoom-12 tiles, each tile is 362 px wide on
      // screen, so fewer tiles are needed than at zoom 12.
      final atTwelve = OsmTileCalculator.visibleTiles(
        center: const GeoLatLng(40.4168, -3.7038),
        zoom: 12,
        tileZoom: 12,
        viewport: const Size(1024, 1024),
      );
      final atTwelveAndHalf = OsmTileCalculator.visibleTiles(
        center: const GeoLatLng(40.4168, -3.7038),
        zoom: 12.5,
        tileZoom: 12,
        viewport: const Size(1024, 1024),
      );
      expect(atTwelveAndHalf.length, lessThan(atTwelve.length));
    });

    test('buffer adds rings of tiles around the viewport', () {
      List<OsmTileCoordinates> tilesWith(int buffer) =>
          OsmTileCalculator.visibleTiles(
            center: const GeoLatLng(40.4168, -3.7038),
            zoom: 12,
            tileZoom: 12,
            viewport: const Size(256, 256),
            buffer: buffer,
          );
      final plain = tilesWith(0);
      final buffered = tilesWith(1);
      expect(buffered.length, greaterThan(plain.length));
      expect(buffered.toSet().containsAll(plain), isTrue);
    });
  });
}
