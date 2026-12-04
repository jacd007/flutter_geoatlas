import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GeoLatLngBounds', () {
    const spain = GeoLatLngBounds(
      south: 36,
      west: -9.5,
      north: 43.8,
      east: 3.3,
    );

    test('fromPoints builds the smallest enclosing box', () {
      final bounds = GeoLatLngBounds.fromPoints(const [
        GeoLatLng(10, 20),
        GeoLatLng(-5, 30),
        GeoLatLng(3, -1),
      ]);
      expect(
        bounds,
        const GeoLatLngBounds(south: -5, west: -1, north: 10, east: 30),
      );
    });

    test('fromPoints rejects an empty list', () {
      expect(() => GeoLatLngBounds.fromPoints(const []), throwsArgumentError);
    });

    test('contains points inside and on the edge only', () {
      expect(spain.contains(const GeoLatLng(40.4, -3.7)), isTrue);
      expect(spain.contains(const GeoLatLng(36, -9.5)), isTrue);
      expect(spain.contains(const GeoLatLng(48.8, 2.3)), isFalse);
      expect(spain.contains(const GeoLatLng(40, 10)), isFalse);
    });

    test('center and spans', () {
      expect(spain.center.latitude, closeTo(39.9, 1e-9));
      expect(spain.center.longitude, closeTo(-3.1, 1e-9));
      expect(spain.latitudeSpan, closeTo(7.8, 1e-9));
      expect(spain.longitudeSpan, closeTo(12.8, 1e-9));
    });

    test('handles boxes that cross the antimeridian', () {
      const fiji = GeoLatLngBounds(
        south: -21,
        west: 177,
        north: -12,
        east: -178,
      );
      expect(fiji.crossesAntimeridian, isTrue);
      expect(fiji.longitudeSpan, closeTo(5, 1e-9));
      expect(fiji.center.longitude, closeTo(179.5, 1e-9));
      expect(fiji.contains(const GeoLatLng(-17, 179)), isTrue);
      expect(fiji.contains(const GeoLatLng(-17, -179)), isTrue);
      expect(fiji.contains(const GeoLatLng(-17, 0)), isFalse);
    });

    test('extend grows the box to include a point', () {
      final grown = spain.extend(const GeoLatLng(48.8, 2.3));
      expect(grown.north, 48.8);
      expect(grown.south, spain.south);
      expect(grown.contains(const GeoLatLng(48.8, 2.3)), isTrue);
    });

    test('asserts when south is above north', () {
      expect(
        () => GeoLatLngBounds(south: 10, west: 0, north: 5, east: 1),
        throwsAssertionError,
      );
    });
  });
}
