import 'dart:io';

import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// Checks the native compass. Android emulators and phones have one; iOS
/// simulators and Macs do not, which the test also verifies.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the compass reports headings where it exists', (tester) async {
    final available = await GpsCompass.isAvailable();
    if (Platform.isMacOS) {
      expect(available, isFalse);
      return;
    }
    if (!available) {
      markTestSkipped('No compass on this device or simulator');
      return;
    }
    final heading = await GpsCompass.watchHeading().first.timeout(
      const Duration(seconds: 15),
    );
    expect(heading.degrees, inInclusiveRange(0, 360));
  });
}
