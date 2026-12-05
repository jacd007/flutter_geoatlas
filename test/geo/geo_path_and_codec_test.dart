import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GeoPolylineCodec', () {
    // The example of Google's format documentation.
    const encoded = '_p~iF~ps|U_ulLnnqC_mqNvxq`@';
    const points = [
      GeoLatLng(38.5, -120.2),
      GeoLatLng(40.7, -120.95),
      GeoLatLng(43.252, -126.453),
    ];

    test('decodes and encodes the reference polyline', () {
      final decoded = GeoPolylineCodec.decode(encoded);
      expect(decoded, hasLength(3));
      for (var i = 0; i < 3; i++) {
        expect(decoded[i].latitude, closeTo(points[i].latitude, 1e-9));
        expect(decoded[i].longitude, closeTo(points[i].longitude, 1e-9));
      }
      expect(GeoPolylineCodec.encode(points), encoded);
    });

    test('round trips with precision 6 and across the antimeridian', () {
      const route = [
        GeoLatLng(-33.856784, 179.999999),
        GeoLatLng(-33.85, -179.95),
        GeoLatLng(89.999999, -0.000001),
      ];
      final back = GeoPolylineCodec.decode(
        GeoPolylineCodec.encode(route, precision: 6),
        precision: 6,
      );
      for (var i = 0; i < route.length; i++) {
        expect(back[i].latitude, closeTo(route[i].latitude, 1e-6));
        expect(back[i].longitude, closeTo(route[i].longitude, 1e-6));
      }
      expect(GeoPolylineCodec.encode(const []), '');
      expect(GeoPolylineCodec.decode(''), isEmpty);
    });

    test('rejects broken input and unsupported precision', () {
      expect(() => GeoPolylineCodec.decode('_p~iF~ps|'), throwsFormatException);
      expect(
        () => GeoPolylineCodec.decode('_p~iF ps|U'),
        throwsFormatException,
      );
      expect(() => GeoPolylineCodec.decode('~' * 20), throwsFormatException);
      expect(
        () => GeoPolylineCodec.decode(encoded, precision: 0),
        throwsFormatException, // 38500000° is out of range.
      );
      expect(
        () => GeoPolylineCodec.encode(points, precision: 7),
        throwsArgumentError,
      );
    });
  });

  group('GeoCalculator paths and areas', () {
    const square = [
      GeoLatLng(40.0, -4.0),
      GeoLatLng(40.0, -3.0),
      GeoLatLng(41.0, -3.0),
      GeoLatLng(41.0, -4.0),
    ];
    const hole = [
      GeoLatLng(40.4, -3.6),
      GeoLatLng(40.4, -3.4),
      GeoLatLng(40.6, -3.4),
      GeoLatLng(40.6, -3.6),
    ];

    test('containsPoint with holes and degenerate rings', () {
      expect(
        GeoCalculator.containsPoint(square, const GeoLatLng(40.2, -3.8)),
        isTrue,
      );
      expect(
        GeoCalculator.containsPoint(square, const GeoLatLng(42, -3.5)),
        isFalse,
      );
      expect(
        GeoCalculator.containsPoint(
          square,
          const GeoLatLng(40.5, -3.5),
          holes: const [hole],
        ),
        isFalse,
      );
      expect(
        GeoCalculator.containsPoint(square.sublist(0, 2), square.first),
        isFalse,
      );
    });

    test('containsPoint across the antimeridian', () {
      const fiji = [
        GeoLatLng(-16, 178),
        GeoLatLng(-16, -179),
        GeoLatLng(-19, -179),
        GeoLatLng(-19, 178),
      ];
      expect(
        GeoCalculator.containsPoint(fiji, const GeoLatLng(-17, 179.5)),
        isTrue,
      );
      expect(
        GeoCalculator.containsPoint(fiji, const GeoLatLng(-17, -179.5)),
        isTrue,
      );
      expect(
        GeoCalculator.containsPoint(fiji, const GeoLatLng(-17, 170)),
        isFalse,
      );
    });

    test('distanceToPath and nearestPointOnPath', () {
      // A path along the equator; a point 0.01° north of its middle.
      const path = [GeoLatLng(0, 0), GeoLatLng(0, 1)];
      const point = GeoLatLng(0.01, 0.5);
      final nearest = GeoCalculator.nearestPointOnPath(point, path)!;
      expect(nearest.latitude, closeTo(0, 1e-9));
      expect(nearest.longitude, closeTo(0.5, 1e-9));
      // 0.01° of latitude is about 1112 m.
      expect(GeoCalculator.distanceToPath(point, path), closeTo(1111.95, 1));
      // Beyond the end: distance to the last point.
      expect(
        GeoCalculator.distanceToPath(const GeoLatLng(0, 1.01), path),
        closeTo(
          GeoCalculator.haversine(const GeoLatLng(0, 1.01), path.last),
          1,
        ),
      );
      expect(GeoCalculator.distanceToPath(point, const []), double.infinity);
      expect(GeoCalculator.nearestPointOnPath(point, [path.first]), path.first);
    });

    test('nearestPointOnPath across the antimeridian', () {
      const path = [GeoLatLng(0, 179.9), GeoLatLng(0, -179.9)];
      final nearest = GeoCalculator.nearestPointOnPath(
        const GeoLatLng(0.01, 180),
        path,
      )!;
      expect(nearest.longitude.abs(), closeTo(180, 1e-6));
    });
  });
}
