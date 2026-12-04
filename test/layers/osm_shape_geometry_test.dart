import 'dart:ui';

import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_geoatlas/src/layers/osm_shape_hit_tester.dart';
import 'package:flutter_geoatlas/src/layers/osm_shape_projector.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('OsmShapeProjector', () {
    test('caches by list identity', () {
      final points = [const GeoLatLng(0, 0), const GeoLatLng(1, 1)];
      expect(
        identical(
          OsmShapeProjector.normalized(points),
          OsmShapeProjector.normalized(points),
        ),
        isTrue,
      );
    });

    test('keeps lines continuous across the antimeridian', () {
      final normalized = OsmShapeProjector.normalized(const [
        GeoLatLng(0, 179),
        GeoLatLng(0, -179),
      ]);
      // 2° apart, not 358°.
      expect(
        (normalized[1].dx - normalized[0].dx).abs(),
        closeTo(2 / 360, 1e-12),
      );
    });

    test('projects to the same place as the camera', () {
      const camera = OsmMapCamera(center: GeoLatLng(40, -3), zoom: 9);
      const size = Size(400, 300);
      const point = GeoLatLng(40.2, -2.7);
      final screen = OsmShapeProjector.toScreen(
        OsmShapeProjector.normalized(const [point]),
        camera,
        size,
      ).single;
      final expected = camera.toScreen(point, size);
      expect(screen.dx, closeTo(expected.dx, 1e-6));
      expect(screen.dy, closeTo(expected.dy, 1e-6));
    });

    test('merges points closer than half a pixel', () {
      const camera = OsmMapCamera(center: GeoLatLng(0, 0), zoom: 2);
      final points = [for (var i = 0; i <= 100; i++) GeoLatLng(0, i * 0.0001)];
      final screen = OsmShapeProjector.toScreen(
        OsmShapeProjector.normalized(points),
        camera,
        const Size(400, 300),
      );
      expect(screen.length, 2); // First and last kept.
    });
  });

  group('OsmShapeHitTester', () {
    const line = [Offset(0, 0), Offset(100, 0), Offset(100, 100)];

    test('distance to a polyline', () {
      expect(
        OsmShapeHitTester.distanceToPolyline(const Offset(50, 10), line),
        10,
      );
      expect(
        OsmShapeHitTester.distanceToPolyline(const Offset(110, 50), line),
        10,
      );
      expect(
        OsmShapeHitTester.distanceToPolyline(const Offset(-30, -40), line),
        50,
      );
    });

    test('polygon containment honors holes', () {
      const square = [
        Offset(0, 0),
        Offset(100, 0),
        Offset(100, 100),
        Offset(0, 100),
      ];
      const hole = [
        Offset(40, 40),
        Offset(60, 40),
        Offset(60, 60),
        Offset(40, 60),
      ];
      expect(
        OsmShapeHitTester.polygonContains(square, [hole], const Offset(10, 10)),
        isTrue,
      );
      expect(
        OsmShapeHitTester.polygonContains(square, [hole], const Offset(50, 50)),
        isFalse,
      );
      expect(
        OsmShapeHitTester.polygonContains(square, [
          hole,
        ], const Offset(150, 50)),
        isFalse,
      );
    });
  });
}
