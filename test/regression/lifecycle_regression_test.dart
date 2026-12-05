import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/test_map.dart';

Widget mapWith(
  OsmMapController controller, {
  OsmMapOptions options = const OsmMapOptions(
    initialCamera: OsmMapCamera(center: TestMap.madrid, zoom: 15),
  ),
  void Function(OsmMapEvent)? onEvent,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: OsmMap(
    controller: controller,
    options: options,
    onEvent: onEvent,
    layers: const [],
  ),
);

void main() {
  setUp(() {});

  testWidgets('C1 removing the map mid-drag ends the move', (tester) async {
    tester.view
      ..physicalSize = const Size(800, 600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = OsmMapController();
    addTearDown(controller.dispose);
    final events = <OsmMapEvent>[];
    controller.events.listen(events.add);
    await tester.pumpWidget(mapWith(controller));
    final finger = await tester.startGesture(const Offset(300, 300));
    await finger.moveBy(const Offset(40, 0));
    await tester.pump();
    await finger.moveBy(const Offset(40, 0));
    await tester.pump();
    expect(controller.isMoving, isTrue);
    await tester.pumpWidget(const SizedBox());
    await finger.up();
    await tester.pump();
    expect(controller.isMoving, isFalse);
    expect(
      events.whereType<OsmMapMoveStartEvent>().length,
      events.whereType<OsmMapMoveEndEvent>().length,
      reason: 'every MoveStart must get a MoveEnd',
    );
    // Let the double-tap recognizer's timer expire.
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('C2 lowering maxZoom at runtime notifies camera listeners', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(800, 600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = OsmMapController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(mapWith(controller));
    // Give the controller its own camera (not the initial one).
    controller.moveTo(center: const GeoLatLng(40.5, -3.6));
    await tester.pump();
    var notified = 0;
    controller.addListener(() => notified++);
    await tester.pumpWidget(
      mapWith(
        controller,
        options: const OsmMapOptions(
          initialCamera: OsmMapCamera(center: TestMap.madrid, zoom: 15),
          maxZoom: 10,
        ),
      ),
    );
    await tester.pump();
    expect(controller.zoom, 10);
    expect(notified, greaterThan(0), reason: 'camera changed silently');
  });

  testWidgets('C3 two maps sharing a controller: removing one keeps the other '
      'attached', (tester) async {
    tester.view
      ..physicalSize = const Size(800, 600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = OsmMapController();
    addTearDown(controller.dispose);
    Widget two(bool both) => Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
        children: [
          if (both)
            Expanded(
              child: OsmMap(
                key: const ValueKey('b'),
                controller: controller,
                layers: const [],
              ),
            ),
          Expanded(
            child: OsmMap(
              key: const ValueKey('a'),
              controller: controller,
              layers: const [],
            ),
          ),
        ],
      ),
    );
    await tester.pumpWidget(two(true));
    await tester.pumpWidget(two(false));
    expect(controller.isAttached, isTrue);
  });

  testWidgets('R1 removing the map mid-animation does not call onEvent '
      'during dispose, but the events stream gets the end', (tester) async {
    tester.view
      ..physicalSize = const Size(800, 600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = OsmMapController();
    addTearDown(controller.dispose);
    final callbackEvents = <OsmMapEvent>[];
    final streamEvents = <OsmMapEvent>[];
    controller.events.listen(streamEvents.add);
    await tester.pumpWidget(mapWith(controller, onEvent: callbackEvents.add));
    unawaited(controller.animateTo(zoom: 12));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    final before = callbackEvents.length;
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(callbackEvents.length, before);
    expect(streamEvents.last, isA<OsmMapMoveEndEvent>());
  });
}
