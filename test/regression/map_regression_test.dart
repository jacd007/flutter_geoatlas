import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_test/flutter_test.dart';

const madrid = GeoLatLng(40.4168, -3.7038);

Future<void> pumpMap(
  WidgetTester tester,
  OsmMapController controller, {
  OsmMapOptions options = const OsmMapOptions(
    initialCamera: OsmMapCamera(center: madrid, zoom: 19),
  ),
  List<Widget> layers = const [],
}) async {
  tester.view
    ..physicalSize = const Size(800, 600)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: OsmMap(controller: controller, options: options, layers: layers),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('B1 wheel zoom-in at maxZoom does not pan the map', (
    tester,
  ) async {
    final controller = OsmMapController();
    addTearDown(controller.dispose);
    await pumpMap(tester, controller);
    final before = controller.center;
    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    // Scroll over a point far from the center.
    await tester.sendEventToBinding(mouse.hover(const Offset(700, 500)));
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, -200)));
    await tester.pump();
    expect(controller.zoom, 19);
    expect(controller.center, before, reason: 'map panned without zooming');
  });

  testWidgets('B2 double tap at maxZoom does not pan the map', (tester) async {
    final controller = OsmMapController();
    addTearDown(controller.dispose);
    await pumpMap(tester, controller);
    final before = controller.center;
    await tester.tapAt(const Offset(700, 500));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(const Offset(700, 500));
    await tester.pumpAndSettle();
    expect(controller.zoom, 19);
    expect(controller.center, before, reason: 'map panned without zooming');
  });

  testWidgets('B3 initial camera is constrained to options', (tester) async {
    final controller = OsmMapController();
    addTearDown(controller.dispose);
    await pumpMap(
      tester,
      controller,
      options: const OsmMapOptions(
        initialCamera: OsmMapCamera(center: madrid, zoom: 25, rotation: -90),
        maxZoom: 18,
      ),
    );
    expect(controller.zoom, lessThanOrEqualTo(18));
    expect(controller.rotation, 270, reason: 'documented as [0, 360)');
  });
}
