import 'package:flutter/painting.dart';
import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const viewport = Size(400, 300);
  const madrid = GeoLatLng(40.4168, -3.7038);
  const camera = OsmMapCamera(center: madrid, zoom: 12);

  test('the center is drawn in the middle of the viewport', () {
    final screen = camera.toScreen(madrid, viewport);
    expect(screen.dx, closeTo(200, 1e-6));
    expect(screen.dy, closeTo(150, 1e-6));
  });

  test('toScreen and toCoordinate are inverse', () {
    const point = GeoLatLng(40.43, -3.69);
    final back = camera.toCoordinate(
      camera.toScreen(point, viewport),
      viewport,
    );
    expect(back.latitude, closeTo(point.latitude, 1e-9));
    expect(back.longitude, closeTo(point.longitude, 1e-9));
  });

  test('toScreen uses the world copy nearest to the center', () {
    const eastCamera = OsmMapCamera(center: GeoLatLng(0, 179.9), zoom: 10);
    final screen = eastCamera.toScreen(const GeoLatLng(0, -179.9), viewport);
    // 0.2° east of the center at zoom 10 is about 146 px to the right.
    expect(screen.dx, closeTo(200 + 145.6, 1));
  });

  test('panBy moves the content with the finger', () {
    final moved = camera.panBy(const Offset(100, 0));
    // Content moved right, so the center is now further west.
    expect(moved.center.longitude, lessThan(madrid.longitude));
    expect(moved.zoom, camera.zoom);
    final screen = moved.toScreen(madrid, viewport);
    expect(screen.dx, closeTo(300, 1e-6));
  });

  test('zoomAround keeps the focal coordinate under the focal point', () {
    const focal = Offset(50, 260);
    final before = camera.toCoordinate(focal, viewport);
    final zoomed = camera.zoomAround(focal, 14.5, viewport);
    expect(zoomed.zoom, 14.5);
    final after = zoomed.toCoordinate(focal, viewport);
    expect(after.latitude, closeTo(before.latitude, 1e-9));
    expect(after.longitude, closeTo(before.longitude, 1e-9));
  });

  test('visibleBounds covers the viewport corners', () {
    final bounds = camera.visibleBounds(viewport);
    expect(bounds.contains(madrid), isTrue);
    expect(
      bounds.northWest.latitude,
      closeTo(camera.toCoordinate(Offset.zero, viewport).latitude, 1e-9),
    );
    expect(
      const OsmMapCamera(center: madrid, zoom: 0).visibleBounds(viewport).west,
      -180,
    );
  });

  test('fitBounds shows the whole area inside the padding', () {
    const spain = GeoLatLngBounds(
      south: 36,
      west: -9.5,
      north: 43.8,
      east: 3.3,
    );
    const padding = EdgeInsets.fromLTRB(40, 10, 10, 10);
    final fitted = OsmMapCamera.fitBounds(spain, viewport, padding: padding);
    final nw = fitted.toScreen(spain.northWest, viewport);
    final se = fitted.toScreen(spain.southEast, viewport);
    expect(nw.dx, greaterThanOrEqualTo(40 - 1e-6));
    expect(nw.dy, greaterThanOrEqualTo(10 - 1e-6));
    expect(se.dx, lessThanOrEqualTo(390 + 1e-6));
    expect(se.dy, lessThanOrEqualTo(290 + 1e-6));
    // It is as large as possible: one dimension touches the padding.
    final touchesWidth =
        (nw.dx - 40).abs() < 1e-6 && (se.dx - 390).abs() < 1e-6;
    final touchesHeight =
        (nw.dy - 10).abs() < 1e-6 && (se.dy - 290).abs() < 1e-6;
    expect(touchesWidth || touchesHeight, isTrue);
  });

  test('fitBounds respects maxZoom', () {
    final tiny = GeoLatLngBounds.fromPoints(const [
      madrid,
      GeoLatLng(40.4169, -3.7037),
    ]);
    expect(OsmMapCamera.fitBounds(tiny, viewport, maxZoom: 17).zoom, 17);
  });

  group('OsmMapOptions.constrain', () {
    const options = OsmMapOptions(minZoom: 3, maxZoom: 16);

    test('clamps the zoom', () {
      expect(options.constrain(camera.copyWith(zoom: 20), viewport).zoom, 16);
      expect(options.constrain(camera.copyWith(zoom: 1), viewport).zoom, 3);
    });

    test('keeps the world filling the viewport vertically', () {
      final north = options.constrain(
        const OsmMapCamera(center: GeoLatLng(85, 0), zoom: 3),
        viewport,
      );
      // The top edge of the world (max latitude) is exactly at the top.
      expect(
        north
            .toScreen(
              const GeoLatLng(GeoWebMercatorProjection.maxLatitude, 0),
              viewport,
            )
            .dy,
        closeTo(0, 1e-6),
      );
    });

    test('centers the world when it is smaller than the viewport', () {
      final small = const OsmMapOptions().constrain(
        const OsmMapCamera(center: GeoLatLng(60, 10), zoom: 0),
        viewport,
      );
      expect(small.center.latitude, closeTo(0, 1e-9));
    });

    test('returns the same camera when nothing changes', () {
      expect(identical(options.constrain(camera, viewport), camera), isTrue);
    });
  });
}
