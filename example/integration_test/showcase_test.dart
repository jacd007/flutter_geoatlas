import 'package:flutter_geoatlas_example/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

/// Drives the example app for the README screenshots and GIF. Needs network
/// and a simulated location; run it through tool/capture_showcase.sh, which
/// reacts to the lines printed here: it records the screen between
/// SHOWCASE_START and SHOWCASE_END and saves a screenshot on SHOWCASE_SHOT.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> wait(WidgetTester tester, int milliseconds) async {
    for (var elapsed = 0; elapsed < milliseconds; elapsed += 50) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await tester.pump();
    }
  }

  Future<void> signal(WidgetTester tester, String line) async {
    // ignore: avoid_print
    print(line);
    await wait(tester, 800);
  }

  testWidgets('showcase', (tester) async {
    // Time for the script to grant the location permission, so the system
    // dialog never shows.
    await Future<void>.delayed(const Duration(seconds: 4));
    await tester.pumpWidget(const GeoatlasExampleApp());
    // Tiles and the first GPS fix. Visiting the layers page once fills the
    // tile cache, so the recording shows no empty map.
    await wait(tester, 6000);
    await tester.tap(find.byTooltip('Layers demo'));
    await wait(tester, 5000);
    await tester.pageBack();
    await wait(tester, 1500);

    await signal(tester, 'SHOWCASE_START');
    await signal(tester, 'SHOWCASE_SHOT simple_map');
    await tester.timedDrag(
      find.byType(Scaffold),
      const Offset(-140, 200),
      const Duration(milliseconds: 900),
    );
    await wait(tester, 1200);
    await tester.tap(find.bySemanticsLabel('Zoom in'));
    await wait(tester, 1200);
    await tester.tap(find.bySemanticsLabel('My location'));
    await wait(tester, 1800);

    await tester.tap(find.byTooltip('Layers demo'));
    await wait(tester, 1500);
    await signal(tester, 'SHOWCASE_SHOT layers');
    await tester.tap(find.byIcon(Icons.park));
    await wait(tester, 1800);
    await signal(tester, 'SHOWCASE_END');
  });
}
