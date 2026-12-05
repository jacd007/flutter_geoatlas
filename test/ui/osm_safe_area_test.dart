import 'package:flutter/widgets.dart';
import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/test_map.dart';

void main() {
  late OsmMapController controller;
  setUp(() => controller = OsmMapController());
  tearDown(() => controller.dispose());

  Future<void> pump(WidgetTester tester, List<Widget> layers) async {
    tester.view
      ..physicalSize = TestMap.size
      ..devicePixelRatio = 1
      ..padding = const FakeViewPadding(top: 47, bottom: 34);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MediaQuery.fromView(
        view: tester.view,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: OsmMap(controller: controller, layers: layers),
        ),
      ),
    );
  }

  Rect rectOf(WidgetTester tester, Finder finder) => tester.getRect(finder);

  testWidgets('controls and attribution stay clear of the system bars', (
    tester,
  ) async {
    await pump(tester, [
      const OsmAttribution(text: '© test'),
      const OsmZoomButtons(),
      const OsmCompassButton(hideWhenNorthUp: false),
    ]);
    // Zoom buttons: 36 px from the bottom plus the 34 px home indicator.
    final zoom = rectOf(
      tester,
      find
          .descendant(
            of: find.byType(OsmZoomButtons),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    expect(zoom.bottom, closeTo(600 - 36 - 34, 0.5));
    final compass = rectOf(
      tester,
      find.descendant(
        of: find.byType(OsmCompassButton),
        matching: find.byType(OsmMapButton),
      ),
    );
    expect(compass.top, closeTo(12 + 47, 0.5));
    final label = rectOf(tester, find.text('© test'));
    expect(label.bottom, lessThan(600 - 34));
  });

  testWidgets('respectSafeArea: false keeps the plain padding', (tester) async {
    await pump(tester, [const OsmZoomButtons(respectSafeArea: false)]);
    final zoom = rectOf(
      tester,
      find
          .descendant(
            of: find.byType(OsmZoomButtons),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    expect(zoom.bottom, closeTo(600 - 36, 0.5));
  });
}
