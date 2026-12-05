import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/test_map.dart';

void main() {
  late OsmMapController controller;
  setUp(() => controller = OsmMapController());
  tearDown(() => controller.dispose());

  testWidgets('the map and labelled markers are announced', (tester) async {
    final semantics = tester.ensureSemantics();
    var tapped = 0;
    await TestMap.pump(
      tester,
      controller: controller,
      layers: [
        OsmMarkerLayer(
          markers: [
            OsmMarker(
              position: TestMap.madrid,
              semanticLabel: 'Café Central',
              onTap: () => tapped++,
            ),
            const OsmMarker(
              position: GeoLatLng(40.45, -3.65),
              semanticLabel: 'Parking',
            ),
          ],
        ),
      ],
    );
    expect(find.bySemanticsLabel('Map'), findsOneWidget);
    expect(find.bySemanticsLabel('Café Central'), findsOneWidget);
    expect(find.bySemanticsLabel('Parking'), findsOneWidget);

    tester.semantics.tap(find.semantics.byLabel('Café Central'));
    expect(tapped, 1);

    final map = tester.getSemantics(find.bySemanticsLabel('Map'));
    expect(map.getSemanticsData().hasAction(SemanticsAction.increase), isTrue);
    tester.binding.performSemanticsAction(
      SemanticsActionEvent(
        type: SemanticsAction.increase,
        viewId: tester.view.viewId,
        nodeId: map.id,
      ),
    );
    await tester.pumpAndSettle();
    expect(controller.zoom, 11);
    semantics.dispose();
  });

  testWidgets('the attribution follows the system dark mode', (tester) async {
    Color? background() =>
        (tester
                    .widget<DecoratedBox>(
                      find.descendant(
                        of: find.byType(OsmAttribution),
                        matching: find.byType(DecoratedBox),
                      ),
                    )
                    .decoration
                as BoxDecoration)
            .color;
    Widget app() => MediaQuery.fromView(
      view: tester.view,
      child: const Directionality(
        textDirection: TextDirection.ltr,
        child: OsmAttribution(text: '© OSM'),
      ),
    );
    // Set explicitly: a browser may start in dark mode.
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpWidget(app());
    expect(background(), const Color(0xD9FFFFFF));
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpWidget(app());
    expect(background(), const Color(0xD92D2F31));
  });
}
