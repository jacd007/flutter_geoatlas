import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// Converts degrees, minutes and seconds into decimal degrees.
  double dms(int degrees, int minutes, double seconds) {
    final sign = degrees < 0 ? -1 : 1;
    return sign * (degrees.abs() + minutes / 60 + seconds / 3600);
  }

  const origin = GeoLatLng(0, 0);

  group('GeoCalculator.vincenty', () {
    test('matches the Flinders Peak to Buninyong reference (54 972.271 m)', () {
      // Worked example from Vincenty (1975), as published by Geoscience
      // Australia. GRS80 and WGS84 differ by far less than a millimeter here.
      final flindersPeak = GeoLatLng(
        dms(-37, 57, 3.72030),
        dms(144, 25, 29.52440),
      );
      final buninyong = GeoLatLng(
        dms(-37, 39, 10.15610),
        dms(143, 55, 35.38390),
      );
      expect(
        GeoCalculator.vincenty(flindersPeak, buninyong),
        closeTo(54972.271, 0.001),
      );
    });

    test('one degree along the equator equals a * pi / 180', () {
      expect(
        GeoCalculator.vincenty(origin, const GeoLatLng(0, 1)),
        closeTo(111319.4908, 0.001),
      );
    });

    test('one degree along a meridian at the equator (110 574.4 m)', () {
      expect(
        GeoCalculator.vincenty(origin, const GeoLatLng(1, 0)),
        closeTo(110574.3886, 0.01),
      );
    });

    test('is zero for the same point', () {
      expect(GeoCalculator.vincenty(origin, origin), 0);
    });

    test('returns null for antipodal points on the equator', () {
      expect(GeoCalculator.vincenty(origin, const GeoLatLng(0, 180)), isNull);
    });
  });

  group('GeoCalculator.haversine', () {
    test('one degree along the equator equals R * pi / 180', () {
      expect(
        GeoCalculator.haversine(origin, const GeoLatLng(0, 1)),
        closeTo(111195.0802, 0.001),
      );
    });

    test('half the circumference for antipodal points', () {
      expect(
        GeoCalculator.haversine(origin, const GeoLatLng(0, 180)),
        closeTo(20015114.442, 0.001),
      );
    });

    test('Madrid to Paris is about 1 053 km', () {
      const madrid = GeoLatLng(40.4168, -3.7038);
      const paris = GeoLatLng(48.8566, 2.3522);
      expect(GeoCalculator.haversine(madrid, paris), closeTo(1053000, 2000));
    });
  });

  group('GeoCalculator.distanceBetween', () {
    test('uses Vincenty by default', () {
      expect(
        GeoCalculator.distanceBetween(origin, const GeoLatLng(0, 1)),
        closeTo(111319.4908, 0.001),
      );
    });

    test('falls back to Haversine when Vincenty does not converge', () {
      expect(
        GeoCalculator.distanceBetween(origin, const GeoLatLng(0, 180)),
        closeTo(20015114.442, 0.001),
      );
    });

    test('converts to the requested unit', () {
      final km = GeoCalculator.distanceBetween(
        origin,
        const GeoLatLng(0, 1),
        unit: GeoDistanceUnit.kilometers,
      );
      expect(km, closeTo(111.3194908, 1e-6));
    });

    test('is symmetric across the antimeridian', () {
      const west = GeoLatLng(0, 179.5);
      const east = GeoLatLng(0, -179.5);
      expect(
        GeoCalculator.distanceBetween(west, east),
        closeTo(111319.4908, 0.001),
      );
    });
  });

  group('GeoCalculator.pathLength', () {
    test('sums every segment', () {
      final length = GeoCalculator.pathLength(const [
        GeoLatLng(0, 0),
        GeoLatLng(0, 1),
        GeoLatLng(0, 2),
      ]);
      expect(length, closeTo(2 * 111319.4908, 0.002));
    });

    test('is zero for fewer than two points', () {
      expect(GeoCalculator.pathLength(const []), 0);
      expect(GeoCalculator.pathLength(const [origin]), 0);
    });
  });

  group('GeoCalculator bearings', () {
    test('cardinal directions', () {
      expect(GeoCalculator.initialBearing(origin, const GeoLatLng(10, 0)), 0);
      expect(
        GeoCalculator.initialBearing(origin, const GeoLatLng(0, 10)),
        closeTo(90, 1e-9),
      );
      expect(
        GeoCalculator.initialBearing(origin, const GeoLatLng(-10, 0)),
        closeTo(180, 1e-9),
      );
      expect(
        GeoCalculator.initialBearing(origin, const GeoLatLng(0, -10)),
        closeTo(270, 1e-9),
      );
    });

    test('final bearing differs from initial on long routes', () {
      const madrid = GeoLatLng(40.4168, -3.7038);
      const newYork = GeoLatLng(40.7128, -74.0060);
      final initial = GeoCalculator.initialBearing(madrid, newYork);
      final last = GeoCalculator.finalBearing(madrid, newYork);
      expect(initial, inInclusiveRange(285, 300));
      expect(last, inInclusiveRange(235, 250));
    });
  });

  group('GeoCalculator.destination', () {
    test('travels the given distance in the given direction', () {
      const start = GeoLatLng(40.4168, -3.7038);
      final end = GeoCalculator.destination(start, 10000, 45);
      expect(GeoCalculator.haversine(start, end), closeTo(10000, 0.001));
      expect(GeoCalculator.initialBearing(start, end), closeTo(45, 1e-6));
    });

    test('wraps across the antimeridian', () {
      final end = GeoCalculator.destination(
        const GeoLatLng(0, 179.9),
        GeoCalculator.haversine(origin, const GeoLatLng(0, 0.2)),
        90,
      );
      expect(end.latitude, closeTo(0, 1e-9));
      expect(end.longitude, closeTo(-179.9, 1e-9));
    });
  });

  group('GeoCalculator.midpoint', () {
    test('along the equator', () {
      final mid = GeoCalculator.midpoint(origin, const GeoLatLng(0, 90));
      expect(mid.latitude, closeTo(0, 1e-9));
      expect(mid.longitude, closeTo(45, 1e-9));
    });

    test('is equidistant from both ends', () {
      const madrid = GeoLatLng(40.4168, -3.7038);
      const paris = GeoLatLng(48.8566, 2.3522);
      final mid = GeoCalculator.midpoint(madrid, paris);
      expect(
        GeoCalculator.haversine(madrid, mid),
        closeTo(GeoCalculator.haversine(mid, paris), 0.001),
      );
    });
  });

  group('GeoDistanceUnit', () {
    test('converts to and from meters', () {
      expect(GeoDistanceUnit.miles.fromMeters(1609.344), 1);
      expect(GeoDistanceUnit.nauticalMiles.toMeters(2), 3704);
      expect(GeoDistanceUnit.feet.fromMeters(0.3048), closeTo(1, 1e-12));
    });
  });
}
