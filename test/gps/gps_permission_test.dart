import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_gps_platform.dart';

void main() {
  late FakeGpsPlatform platform;

  setUp(() => GpsPlatform.instance = platform = FakeGpsPlatform());

  group('GpsPermission.check', () {
    test('reports the app permission', () async {
      platform.permission = const GpsPermissionGrantedApproximate();
      expect(
        await GpsPermission.check(),
        const GpsPermissionGrantedApproximate(),
      );
    });

    test('reports a disabled service before the app permission', () async {
      platform.serviceEnabled = false;
      expect(await GpsPermission.check(), const GpsServiceDisabled());
    });
  });

  group('GpsPermission.ensureGranted', () {
    test('asks only when the system still allows asking', () async {
      platform.permission = const GpsPermissionDenied();
      expect(await GpsPermission.ensureGranted(), const GpsPermissionGranted());
      expect(platform.requestCount, 1);
    });

    test('does not ask when already granted', () async {
      expect(await GpsPermission.ensureGranted(), const GpsPermissionGranted());
      expect(platform.requestCount, 0);
    });

    test('does not ask when denied forever', () async {
      platform.permission = const GpsPermissionDeniedForever();
      expect(
        await GpsPermission.ensureGranted(),
        const GpsPermissionDeniedForever(),
      );
      expect(platform.requestCount, 0);
    });

    test('does not ask when the service is off', () async {
      platform
        ..serviceEnabled = false
        ..permission = const GpsPermissionDenied();
      expect(await GpsPermission.ensureGranted(), const GpsServiceDisabled());
      expect(platform.requestCount, 0);
    });
  });

  test('isGranted covers both granted states only', () {
    expect(const GpsPermissionGranted().isGranted, isTrue);
    expect(const GpsPermissionGrantedApproximate().isGranted, isTrue);
    expect(const GpsPermissionDenied().isGranted, isFalse);
    expect(const GpsPermissionDeniedForever().isGranted, isFalse);
    expect(const GpsServiceDisabled().isGranted, isFalse);
  });
}
