import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_tile_downloader.dart';

void main() {
  const madrid = GeoLatLng(40.4168, -3.7038);
  late OsmMapController controller;
  late FakeTileDownloader downloader;

  setUp(() {
    controller = OsmMapController();
    // Every tile fails fast with a 404: no images, no pending timers.
    downloader = FakeTileDownloader(autoRespond: (_) => null);
  });
  tearDown(() => controller.dispose());

  Future<void> pumpMap(
    WidgetTester tester, {
    OsmMapOptions options = const OsmMapOptions(
      initialCamera: OsmMapCamera(center: madrid, zoom: 10),
    ),
  }) async {
    tester.view
      ..physicalSize = const Size(800, 600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: OsmMap(
          controller: controller,
          options: options,
          layers: [
            OsmTileLayer(
              server: OsmTileServer.openStreetMap(userAgent: 'test'),
              downloader: downloader,
              diskCache: const OsmTileNoDiskCache(),
              memoryCache: OsmTileMemoryCache(),
            ),
          ],
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('starts at the initial camera and shows the attribution', (
    tester,
  ) async {
    await pumpMap(tester);
    expect(controller.camera, const OsmMapCamera(center: madrid, zoom: 10));
    expect(controller.viewportSize, const Size(800, 600));
    expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
  });

  testWidgets('requests the center tile first', (tester) async {
    await pumpMap(tester);
    final centerTile = OsmTileCalculator.tileAt(madrid, 10);
    expect(
      downloader.requested.first,
      OsmTileServer.openStreetMap().urlFor(centerTile),
    );
  });

  testWidgets('dragging moves the map with the finger', (tester) async {
    await pumpMap(tester);
    final finger = await tester.startGesture(const Offset(300, 300));
    for (var i = 0; i < 20; i++) {
      await finger.moveBy(const Offset(10, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    // Hold still before lifting, so there is no fling.
    await tester.pump(const Duration(milliseconds: 300));
    await finger.up();
    await tester.pumpAndSettle();
    // The content follows the finger exactly (200 px), minus the touch slop
    // Flutter consumes before recognizing a drag.
    final madridOnScreen = controller.camera.toScreen(
      madrid,
      controller.viewportSize,
    );
    expect(
      madridOnScreen.dx,
      inInclusiveRange(400 + 200 - 2 * kTouchSlop, 600.01),
    );
    expect(madridOnScreen.dy, closeTo(300, 1e-6));
  });

  testWidgets('a quick fling keeps gliding after release', (tester) async {
    await pumpMap(tester);
    await tester.fling(find.byType(OsmMap), const Offset(-150, 0), 2000);
    await tester.pumpAndSettle();
    final madridOnScreen = controller.camera.toScreen(
      madrid,
      controller.viewportSize,
    );
    expect(madridOnScreen.dx, lessThan(400 - 200));
  });

  testWidgets('double tap zooms in one level around the tap', (tester) async {
    await pumpMap(tester);
    const tapPoint = Offset(600, 450);
    final under = controller.camera.toCoordinate(
      tapPoint,
      const Size(800, 600),
    );
    await tester.tapAt(tapPoint);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tapAt(tapPoint);
    await tester.pumpAndSettle();
    expect(controller.zoom, closeTo(11, 1e-9));
    final after = controller.camera.toCoordinate(
      tapPoint,
      const Size(800, 600),
    );
    expect(after.latitude, closeTo(under.latitude, 1e-6));
    expect(after.longitude, closeTo(under.longitude, 1e-6));
  });

  testWidgets('pinch zooms around the fingers', (tester) async {
    await pumpMap(tester);
    final first = await tester.startGesture(const Offset(350, 300));
    final second = await tester.startGesture(const Offset(450, 300));
    await tester.pump();
    await first.moveTo(const Offset(250, 300));
    await second.moveTo(const Offset(550, 300));
    await tester.pump();
    await first.up();
    await second.up();
    await tester.pumpAndSettle();
    // Fingers spread horizontally: zoom in; no vertical movement.
    expect(controller.zoom, greaterThan(10.5));
    expect(controller.center.latitude, closeTo(madrid.latitude, 1e-6));
  });

  testWidgets('the mouse wheel zooms around the cursor', (tester) async {
    await pumpMap(tester);
    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.hover(const Offset(400, 300)));
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, -200)));
    await tester.pump();
    expect(controller.zoom, closeTo(11, 1e-9));
    expect(controller.center.latitude, closeTo(madrid.latitude, 1e-9));
  });

  testWidgets('keyboard zooms and pans once the map has focus', (tester) async {
    await pumpMap(tester);
    await tester.tapAt(const Offset(400, 300));
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.equal);
    await tester.pumpAndSettle();
    expect(controller.zoom, closeTo(11, 1e-9));

    await tester.sendKeyEvent(LogicalKeyboardKey.minus);
    await tester.pumpAndSettle();
    expect(controller.zoom, closeTo(10, 1e-9));

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(controller.center.longitude, greaterThan(madrid.longitude));
  });

  testWidgets('disabled interactions do nothing', (tester) async {
    await pumpMap(
      tester,
      options: const OsmMapOptions(
        initialCamera: OsmMapCamera(center: madrid, zoom: 10),
        enablePan: false,
        enablePinchZoom: false,
        enableDoubleTapZoom: false,
        enableScrollWheelZoom: false,
        enableKeyboard: false,
      ),
    );
    await tester.drag(find.byType(OsmMap), const Offset(200, 100));
    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.hover(const Offset(400, 300)));
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, -200)));
    await tester.sendKeyEvent(LogicalKeyboardKey.equal);
    await tester.pumpAndSettle();
    expect(controller.camera, const OsmMapCamera(center: madrid, zoom: 10));
  });

  testWidgets('zoom stays within the limits', (tester) async {
    await pumpMap(
      tester,
      options: const OsmMapOptions(
        initialCamera: OsmMapCamera(center: madrid, zoom: 10),
        maxZoom: 10.5,
      ),
    );
    unawaited(controller.zoomIn());
    await tester.pumpAndSettle();
    expect(controller.zoom, 10.5);
  });

  testWidgets('animateTo and fitBounds move the camera from code', (
    tester,
  ) async {
    await pumpMap(tester);
    const paris = GeoLatLng(48.8566, 2.3522);
    final done = controller.animateTo(center: paris, zoom: 12);
    await tester.pump(const Duration(milliseconds: 100));
    expect(controller.center, isNot(paris)); // Still moving.
    await tester.pumpAndSettle();
    await done;
    expect(controller.center.latitude, closeTo(paris.latitude, 1e-9));
    expect(controller.zoom, 12);

    final bounds = GeoLatLngBounds.fromPoints(const [madrid, paris]);
    unawaited(controller.fitBounds(bounds));
    await tester.pumpAndSettle();
    expect(controller.visibleBounds.contains(madrid), isTrue);
    expect(controller.visibleBounds.contains(paris), isTrue);
  });

  testWidgets('a drag interrupts a running animation', (tester) async {
    await pumpMap(tester);
    unawaited(controller.animateTo(zoom: 15));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.drag(find.byType(OsmMap), const Offset(50, 0));
    await tester.pumpAndSettle();
    expect(controller.zoom, lessThan(15));
  });

  testWidgets('layers can read the map through OsmMapScope', (tester) async {
    OsmMapScope? scope;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: OsmMap(
          controller: controller,
          layers: [
            Builder(
              builder: (context) {
                scope = OsmMapScope.of(context);
                return const SizedBox();
              },
            ),
          ],
        ),
      ),
    );
    expect(scope!.controller, same(controller));
  });

  testWidgets('swapping the controller keeps working', (tester) async {
    await pumpMap(tester);
    final other = OsmMapController();
    addTearDown(other.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: OsmMap(
          controller: other,
          options: const OsmMapOptions(
            initialCamera: OsmMapCamera(center: madrid, zoom: 10),
          ),
          layers: const [],
        ),
      ),
    );
    unawaited(other.animateTo(zoom: 12));
    await tester.pumpAndSettle();
    expect(other.zoom, 12);
  });
}
