import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/test_map.dart';

void main() {
  late OsmMapController controller;
  late List<OsmMapEvent> events;

  setUp(() {
    controller = OsmMapController();
    events = [];
  });
  tearDown(() => controller.dispose());

  List<String> summary() =>
      [
        for (final event in events)
          switch (event) {
            OsmMapTapEvent() => 'tap',
            OsmMapLongPressEvent() => 'longPress',
            OsmMapMoveStartEvent(:final source) => 'start ${source.name}',
            OsmMapMoveEvent() => 'move',
            OsmMapMoveEndEvent(:final source) => 'end ${source.name}',
          },
      ].fold<List<String>>([], (list, item) {
        // Collapse runs of "move".
        if (item == 'move' && list.isNotEmpty && list.last == 'move') {
          return list;
        }
        return list..add(item);
      });

  testWidgets('tap and long press report the coordinate', (tester) async {
    await TestMap.pump(tester, controller: controller, onEvent: events.add);
    await TestMap.tapAt(tester, const Offset(400, 300));
    await tester.longPressAt(const Offset(100, 100));
    await tester.pumpAndSettle();
    final tap = events.whereType<OsmMapTapEvent>().single;
    expect(tap.position.latitude, closeTo(TestMap.madrid.latitude, 1e-9));
    expect(tap.screenPosition, const Offset(400, 300));
    final press = events.whereType<OsmMapLongPressEvent>().single;
    expect(
      press.position,
      controller.camera.toCoordinate(const Offset(100, 100), TestMap.size),
    );
  });

  testWidgets('a drag reports start, moves and end from a gesture', (
    tester,
  ) async {
    await TestMap.pump(tester, controller: controller, onEvent: events.add);
    final finger = await tester.startGesture(const Offset(300, 300));
    for (var i = 0; i < 5; i++) {
      await finger.moveBy(const Offset(20, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(milliseconds: 300));
    await finger.up();
    await tester.pumpAndSettle();
    expect(summary(), ['start gesture', 'move', 'end gesture']);
  });

  testWidgets('a fling ends the move only when it stops', (tester) async {
    await TestMap.pump(tester, controller: controller, onEvent: events.add);
    await tester.fling(find.byType(OsmMap), const Offset(-150, 0), 2000);
    await tester.pump(const Duration(milliseconds: 100));
    expect(controller.isMoving, isTrue);
    await tester.pumpAndSettle();
    expect(controller.isMoving, isFalse);
    expect(summary(), ['start gesture', 'move', 'end gesture']);
  });

  testWidgets('code moves report animation or code as the source', (
    tester,
  ) async {
    await TestMap.pump(tester, controller: controller, onEvent: events.add);
    unawaited(controller.animateTo(zoom: 12));
    await tester.pumpAndSettle();
    controller.moveTo(zoom: 13);
    await tester.pump();
    expect(summary(), [
      'start animation',
      'move',
      'end animation',
      'start code',
      'move',
      'end code',
    ]);
  });

  testWidgets('the events stream carries the same events', (tester) async {
    await TestMap.pump(tester, controller: controller);
    final streamed = <OsmMapEvent>[];
    final subscription = controller.events.listen(streamed.add);
    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.hover(const Offset(400, 300)));
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, -100)));
    await tester.pump();
    // Not awaited: awaiting a broadcast cancel never completes inside
    // testWidgets' fake async zone.
    unawaited(subscription.cancel());
    expect(streamed.first, isA<OsmMapMoveStartEvent>());
    expect(
      (streamed.first as OsmMapMoveStartEvent).source,
      OsmMapMoveSource.gesture,
    );
    expect(streamed.last, isA<OsmMapMoveEndEvent>());
  });
}
