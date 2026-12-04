import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GeoLatLng', () {
    test('stores latitude and longitude', () {
      const point = GeoLatLng(40.4168, -3.7038);
      expect(point.latitude, 40.4168);
      expect(point.longitude, -3.7038);
    });

    test('has value equality and a matching hashCode', () {
      expect(const GeoLatLng(1, 2), const GeoLatLng(1, 2));
      expect(const GeoLatLng(1, 2).hashCode, const GeoLatLng(1, 2).hashCode);
      expect(const GeoLatLng(1, 2), isNot(const GeoLatLng(2, 1)));
    });

    test('asserts on out-of-range values', () {
      expect(() => GeoLatLng(91, 0), throwsAssertionError);
      expect(() => GeoLatLng(-91, 0), throwsAssertionError);
      expect(() => GeoLatLng(0, 181), throwsAssertionError);
      expect(() => GeoLatLng(double.nan, 0), throwsAssertionError);
    });

    test('accepts the exact range limits', () {
      expect(() => const GeoLatLng(90, 180), returnsNormally);
      expect(() => const GeoLatLng(-90, -180), returnsNormally);
    });

    test('wrapped clamps latitude and wraps longitude', () {
      expect(GeoLatLng.wrapped(95, 190), const GeoLatLng(90, -170));
      expect(GeoLatLng.wrapped(-95, -190), const GeoLatLng(-90, 170));
      expect(GeoLatLng.wrapped(0, 540), const GeoLatLng(0, -180));
      expect(GeoLatLng.wrapped(0, 180), const GeoLatLng(0, 180));
    });

    test('wrapped rejects non-finite values', () {
      expect(() => GeoLatLng.wrapped(double.nan, 0), throwsArgumentError);
      expect(() => GeoLatLng.wrapped(0, double.infinity), throwsArgumentError);
    });

    test('converts to radians', () {
      const point = GeoLatLng(90, -180);
      expect(point.latitudeInRadians, closeTo(1.5707963, 1e-7));
      expect(point.longitudeInRadians, closeTo(-3.1415926, 1e-7));
    });

    test('copyWith replaces only the given fields', () {
      expect(
        const GeoLatLng(1, 2).copyWith(longitude: 5),
        const GeoLatLng(1, 5),
      );
    });
  });
}
