import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GeoWebMercatorProjection world pixels', () {
    test('world size doubles with each zoom level', () {
      expect(GeoWebMercatorProjection.worldSize(0), 256);
      expect(GeoWebMercatorProjection.worldSize(1), 512);
      expect(GeoWebMercatorProjection.worldSize(1.5), closeTo(724.077, 0.001));
    });

    test('origin is the center of the world', () {
      final pixel = GeoWebMercatorProjection.toWorldPixel(
        const GeoLatLng(0, 0),
        0,
      );
      expect(pixel.dx, closeTo(128, 1e-9));
      expect(pixel.dy, closeTo(128, 1e-9));
    });

    test('corners of the projected world', () {
      final northWest = GeoWebMercatorProjection.toWorldPixel(
        const GeoLatLng(GeoWebMercatorProjection.maxLatitude, -180),
        2,
      );
      final southEast = GeoWebMercatorProjection.toWorldPixel(
        const GeoLatLng(-GeoWebMercatorProjection.maxLatitude, 180),
        2,
      );
      expect(northWest.dx, closeTo(0, 1e-9));
      expect(northWest.dy, closeTo(0, 1e-6));
      expect(southEast.dx, closeTo(1024, 1e-9));
      expect(southEast.dy, closeTo(1024, 1e-6));
    });

    test('latitudes beyond the limit are clamped', () {
      final pixel = GeoWebMercatorProjection.toWorldPixel(
        const GeoLatLng(89.9, 0),
        0,
      );
      expect(pixel.dy, closeTo(0, 1e-6));
    });

    test('round trip coordinate -> pixel -> coordinate', () {
      const points = [
        GeoLatLng(40.4168, -3.7038),
        GeoLatLng(-33.8688, 151.2093),
        GeoLatLng(64.1466, -21.9426),
        GeoLatLng(-54.8019, -68.3030),
      ];
      for (final point in points) {
        for (final zoom in [0.0, 7.3, 18.0]) {
          final pixel = GeoWebMercatorProjection.toWorldPixel(point, zoom);
          final back = GeoWebMercatorProjection.fromWorldPixel(pixel, zoom);
          expect(back.latitude, closeTo(point.latitude, 1e-9));
          expect(back.longitude, closeTo(point.longitude, 1e-9));
        }
      }
    });

    test('pixels outside the world wrap horizontally and clamp vertically', () {
      final wrapped = GeoWebMercatorProjection.fromWorldPixel(
        const Offset(256 + 128, -50),
        0,
      );
      expect(wrapped.longitude, closeTo(0, 1e-9));
      expect(
        wrapped.latitude,
        closeTo(GeoWebMercatorProjection.maxLatitude, 1e-9),
      );
    });
  });

  group('GeoWebMercatorProjection meters', () {
    test('known EPSG:3857 values', () {
      final edge = GeoWebMercatorProjection.toProjectedMeters(
        const GeoLatLng(0, 180),
      );
      expect(edge.dx, closeTo(20037508.3428, 0.001));
      expect(edge.dy, closeTo(0, 1e-6));

      final top = GeoWebMercatorProjection.toProjectedMeters(
        const GeoLatLng(GeoWebMercatorProjection.maxLatitude, 0),
      );
      expect(top.dy, closeTo(20037508.3428, 0.001));
    });

    test('round trip coordinate -> meters -> coordinate', () {
      const point = GeoLatLng(51.5074, -0.1278);
      final meters = GeoWebMercatorProjection.toProjectedMeters(point);
      final back = GeoWebMercatorProjection.fromProjectedMeters(meters);
      expect(back.latitude, closeTo(point.latitude, 1e-9));
      expect(back.longitude, closeTo(point.longitude, 1e-9));
    });
  });

  group('GeoWebMercatorProjection.metersPerPixel', () {
    test('at the equator, zoom 0 is about 156 543 m', () {
      expect(
        GeoWebMercatorProjection.metersPerPixel(0, 0),
        closeTo(156543.0339, 0.001),
      );
    });

    test('halves with each zoom level and shrinks with latitude', () {
      final z0 = GeoWebMercatorProjection.metersPerPixel(0, 0);
      expect(
        GeoWebMercatorProjection.metersPerPixel(0, 1),
        closeTo(z0 / 2, 1e-6),
      );
      expect(
        GeoWebMercatorProjection.metersPerPixel(60, 0),
        closeTo(z0 / 2, 1e-6),
      );
    });
  });
}
