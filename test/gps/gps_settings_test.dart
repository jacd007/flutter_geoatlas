import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('mostDemanding takes the strictest of each field', () {
    const a = GpsSettings(
      accuracy: GpsAccuracy.low,
      distanceFilterMeters: 2,
      interval: Duration(seconds: 10),
    );
    const b = GpsSettings(
      accuracy: GpsAccuracy.best,
      distanceFilterMeters: 20,
      interval: Duration(seconds: 1),
    );
    const expected = GpsSettings(
      accuracy: GpsAccuracy.best,
      distanceFilterMeters: 2,
      interval: Duration(seconds: 1),
    );
    expect(a.mostDemanding(b), expected);
    expect(b.mostDemanding(a), expected);
  });

  test('rejects a negative distance filter', () {
    expect(() => GpsSettings(distanceFilterMeters: -1), throwsAssertionError);
  });

  test('GpsAccuracy.isPrecise', () {
    expect(GpsAccuracy.medium.isPrecise, isFalse);
    expect(GpsAccuracy.high.isPrecise, isTrue);
    expect(GpsAccuracy.best.isPrecise, isTrue);
  });

  test('GpsPosition.toString does not reveal the coordinate', () {
    final position = GpsPosition(
      coordinate: const GeoLatLng(40.4168, -3.7038),
      accuracyMeters: 5,
      timestamp: DateTime.utc(2026),
    );
    expect(position.toString(), isNot(contains('40.4168')));
    expect(position.toString(), isNot(contains('3.7038')));
  });
}
