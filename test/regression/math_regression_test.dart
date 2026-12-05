import 'dart:ui';

import 'package:flutter/painting.dart' show EdgeInsets;
import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const viewport = Size(400, 300);

  test('M1 vincenty: near-antipodal equatorial converges or returns null', () {
    // Exact geodesic distances from GeographicLib (Karney):
    // (0,0)-(0.5,179.7): 19,958,805.3 m approx; we just require 0.5 %.
    const a = GeoLatLng(0, 0);
    const b = GeoLatLng(0.5, 179.7);
    final d = GeoCalculator.distanceBetween(a, b);
    expect(d, closeTo(19.96e6, 0.005 * 19.96e6));
  });

  test('M2 distance pole to pole on same point is zero', () {
    expect(
      GeoCalculator.distanceBetween(
        const GeoLatLng(90, 0),
        const GeoLatLng(90, 120),
      ),
      closeTo(0, 1e-3),
    );
  });

  test('M3 fitBounds then visibleBounds contains bounds (rotated)', () {
    const bounds = GeoLatLngBounds(south: 40, west: -4, north: 41, east: -3);
    for (final rotation in [0.0, 30.0, 90.0, 135.0, -45.0, 1e9]) {
      final camera = OsmMapCamera.fitBounds(
        bounds,
        viewport,
        rotation: rotation,
      );
      for (final corner in [
        bounds.northWest,
        bounds.northEast,
        bounds.southWest,
        bounds.southEast,
      ]) {
        final s = camera.toScreen(corner, viewport);
        expect(s.dx, inInclusiveRange(-1e-6, 400 + 1e-6), reason: '$rotation');
        expect(s.dy, inInclusiveRange(-1e-6, 300 + 1e-6), reason: '$rotation');
      }
    }
  });

  test('M4 fitBounds across antimeridian centers on the antimeridian', () {
    const bounds = GeoLatLngBounds(
      south: -20,
      west: 170,
      north: -10,
      east: -170,
    );
    final camera = OsmMapCamera.fitBounds(bounds, viewport);
    expect(camera.center.longitude.abs(), closeTo(180, 1e-6));
  });

  test('M5 fitBounds with asymmetric padding keeps content inside padding '
      'when rotated', () {
    const bounds = GeoLatLngBounds(south: 40, west: -4, north: 41, east: -3);
    const padding = EdgeInsets.fromLTRB(150, 10, 10, 10);
    final camera = OsmMapCamera.fitBounds(
      bounds,
      viewport,
      padding: padding,
      rotation: 60,
    );
    for (final corner in [
      bounds.northWest,
      bounds.northEast,
      bounds.southWest,
      bounds.southEast,
    ]) {
      final s = camera.toScreen(corner, viewport);
      expect(s.dx, inInclusiveRange(150 - 1e-6, 390 + 1e-6));
      expect(s.dy, inInclusiveRange(10 - 1e-6, 290 + 1e-6));
    }
  });

  test('M6 isNorthUp for tiny negative rotation', () {
    expect(
      const OsmMapCamera(center: GeoLatLng(0, 0), rotation: -1e-20).isNorthUp,
      isTrue,
    );
    expect(OsmMapCamera.normalizeRotation(-1e-20), lessThan(360));
  });

  test('M7 visibleBounds at antimeridian', () {
    const camera = OsmMapCamera(center: GeoLatLng(0, 180), zoom: 3);
    final b = camera.visibleBounds(viewport);
    expect(b.contains(const GeoLatLng(0, 179)), isTrue);
    expect(b.contains(const GeoLatLng(0, -179)), isTrue);
  });

  test('M8 visibleBounds rotated at antimeridian', () {
    const camera = OsmMapCamera(
      center: GeoLatLng(0, -180),
      zoom: 3,
      rotation: 45,
    );
    final b = camera.visibleBounds(viewport);
    expect(b.contains(const GeoLatLng(0, 179)), isTrue);
    expect(b.contains(const GeoLatLng(0, -179)), isTrue);
  });

  test('M9 GeoLatLngBounds.center of a whole-world box', () {
    const b = GeoLatLngBounds(south: -10, west: -180, north: 10, east: 180);
    expect(b.center.longitude, 0);
  });

  test('M10 destination round trip', () {
    const from = GeoLatLng(10, 20);
    final to = GeoCalculator.destination(from, 1000000, 45);
    expect(GeoCalculator.haversine(from, to), closeTo(1000000, 1));
  });

  test('M11 initialBearing due east along the equator crossing 180', () {
    expect(
      GeoCalculator.initialBearing(
        const GeoLatLng(0, 179),
        const GeoLatLng(0, -179),
      ),
      closeTo(90, 1e-9),
    );
  });

  test('M13 pathLength with antipodal points uses fallback', () {
    final d = GeoCalculator.distanceBetween(
      const GeoLatLng(0, 0),
      const GeoLatLng(0, 180),
    );
    // Exact ellipsoid value 20,003,931.46 m; 0.5 % documented.
    expect(d, closeTo(20003931.46, 0.005 * 20003931.46));
  });
}
