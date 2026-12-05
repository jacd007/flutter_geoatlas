import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_test/flutter_test.dart';

import '../gps/fake_gps_platform.dart';
import '../support/test_map.dart';

void main() {
  testWidgets('X1 pinching two fingers onto the same pixel does not throw', (
    tester,
  ) async {
    final controller = OsmMapController();
    addTearDown(controller.dispose);
    await TestMap.pump(tester, controller: controller);
    final a = await tester.startGesture(const Offset(300, 300));
    final b = await tester.startGesture(const Offset(500, 300), pointer: 2);
    for (var i = 1; i <= 10; i++) {
      await a.moveTo(Offset(300 + 10.0 * i, 300));
      await b.moveTo(Offset(500 - 10.0 * i, 300));
      await tester.pump();
    }
    await a.up();
    await b.up();
    await tester.pumpAndSettle();
    final error = tester.takeException();
    expect(error, isNull);
    expect(controller.zoom.isFinite, isTrue);
  });

  testWidgets('X2 a heading update during a follow animation is part of that '
      'animation move', (tester) async {
    final controller = OsmMapController();
    addTearDown(controller.dispose);
    final headings = StreamController<double>();
    final positions = StreamController<GpsPosition>();
    addTearDown(headings.close);
    addTearDown(positions.close);
    final events = <OsmMapEvent>[];
    await TestMap.pump(
      tester,
      controller: controller,
      onEvent: events.add,
      layers: [
        OsmUserLocationLayer(
          follow: OsmUserLocationFollow.alwaysWithHeading,
          positionStream: positions.stream,
          headingStream: headings.stream,
          useCompass: false,
        ),
      ],
    );
    positions.add(FakeGpsPlatform.position(40.4168, -3.7038, 0));
    headings.add(10);
    await tester.pumpAndSettle();
    // Second fix: the map animates to it for 600 ms.
    positions.add(FakeGpsPlatform.position(40.42, -3.70, 1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    events.clear();
    // Third fix starts a new follow animation, then a heading arrives.
    positions.add(FakeGpsPlatform.position(40.43, -3.69, 2));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 650));
    events.clear();
    positions.add(FakeGpsPlatform.position(40.44, -3.68, 3));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    events.clear();
    final before = controller.rotation;
    headings.add(90);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    final rotationMoves = events
        .whereType<OsmMapMoveEvent>()
        .where((e) => e.camera.rotation != before)
        .toList();
    // Documented: during the follow animation the turn is part of that
    // animation move, which still gets its end event.
    expect(rotationMoves, isNotEmpty);
    expect(
      rotationMoves.every((e) => e.source == OsmMapMoveSource.animation),
      isTrue,
      reason: 'heading moves reported as ${rotationMoves.map((e) => e.source)}',
    );
    await tester.pumpAndSettle();
  });

  testWidgets(
    'X3 locate button: the map closes while waiting for the GPS fix',
    (tester) async {
      final platform = FakeGpsPlatform();
      GpsPlatform.instance = platform;
      await GpsLocator.instance.reset();
      final fix = Completer<GpsPositionResult>();
      platform.currentResult = const GpsPositionTimeout();
      final slow = _SlowGps(fix.future);
      GpsPlatform.instance = slow;
      addTearDown(GpsLocator.instance.reset);
      tester.view
        ..physicalSize = const Size(800, 600)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: OsmMap(
            options: OsmMapOptions(
              initialCamera: OsmMapCamera(center: TestMap.madrid, zoom: 10),
            ),
            layers: [OsmLocateButton()],
          ),
        ),
      );
      await tester.tap(
        find.byWidgetPredicate(
          (w) => w is OsmIcon && w.shape == OsmIconShape.locateActive,
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      // The user leaves the map: OsmMap disposes its own controller.
      await tester.pumpWidget(const SizedBox());
      fix.complete(GpsPositionFound(FakeGpsPlatform.position(41, 2, 0)));
      await tester.pump();
      await tester.pump();
      expect(slow.calls, 1);
      expect(tester.takeException(), isNull);
    },
  );
}

class _SlowGps extends FakeGpsPlatform {
  _SlowGps(this.result);
  final Future<GpsPositionResult> result;

  @override
  Future<GpsPositionResult> getCurrentPosition({
    required GpsAccuracy accuracy,
    required Duration timeout,
  }) {
    calls++;
    return result;
  }

  int calls = 0;
}
