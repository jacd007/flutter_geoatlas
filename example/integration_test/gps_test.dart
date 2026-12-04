import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// Runs against the real platform code. Set the simulated position to
/// Madrid (40.4168, -3.7038) and grant location to the app (on iOS, after
/// the test installs it, while the permission dialog is showing):
///
/// * iOS simulator: `xcrun simctl privacy booted grant location <bundle id>`
///   and `xcrun simctl location booted set 40.4168,-3.7038`.
/// * Android emulator: `adb shell pm grant <app id>
///   android.permission.ACCESS_FINE_LOCATION` and
///   `adb emu geo fix -3.7038 40.4168`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const madrid = GeoLatLng(40.4168, -3.7038);

  void expectNearMadrid(GpsPosition position) {
    expect(
      GeoCalculator.distanceBetween(position.coordinate, madrid),
      lessThan(500),
      reason: 'position should be the simulated one',
    );
  }

  testWidgets('service is on and permission can be granted', (tester) async {
    expect(await GpsPlatform.instance.isLocationServiceEnabled(), isTrue);
    // Shows the system dialog when needed; grant it from the command line
    // (or by hand) while the test waits.
    expect((await GpsPermission.ensureGranted()).isGranted, isTrue);
    expect((await GpsPermission.check()).isGranted, isTrue);
  });

  testWidgets('getCurrentPosition returns the simulated position', (
    tester,
  ) async {
    final result = await GpsLocator.instance.getCurrentPosition(
      timeout: const Duration(seconds: 30),
    );
    expect(result, isA<GpsPositionFound>(), reason: '$result');
    expectNearMadrid((result as GpsPositionFound).position);
  });

  testWidgets('watchPosition streams the simulated position', (tester) async {
    final first = await GpsLocator.instance
        .watchPosition()
        .firstWhere((result) => result is GpsPositionFound)
        .timeout(const Duration(seconds: 30));
    expectNearMadrid((first as GpsPositionFound).position);
    expect(GpsLocator.instance.isWatching, isFalse);
  });

  testWidgets('getLastKnownPosition returns the cached fix', (tester) async {
    final position = await GpsLocator.instance.getLastKnownPosition();
    expect(position, isNotNull);
    expectNearMadrid(position!);
  });
}
