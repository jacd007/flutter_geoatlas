import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/test_map.dart';

void main() {
  late OsmMapController controller;
  late StreamController<GpsPosition> positions;
  late StreamController<double> headings;

  setUp(() {
    controller = OsmMapController();
    positions = StreamController<GpsPosition>();
    headings = StreamController<double>();
  });
  tearDown(() {
    controller.dispose();
    // Not awaited: with no listener the done future never completes.
    unawaited(positions.close());
    unawaited(headings.close());
  });

  GpsPosition at(GeoLatLng coordinate) => GpsPosition(
    coordinate: coordinate,
    accuracyMeters: 10,
    timestamp: DateTime.utc(2026),
  );

  double opacityOf(WidgetTester tester) => tester
      .widget<AnimatedOpacity>(
        find.descendant(
          of: find.byType(OsmCompassButton),
          matching: find.byType(AnimatedOpacity),
        ),
      )
      .opacity;

  group('OsmCompassButton', () {
    testWidgets('appears when rotated and turns the map back north', (
      tester,
    ) async {
      await TestMap.pump(
        tester,
        controller: controller,
        layers: const [OsmCompassButton()],
      );
      expect(opacityOf(tester), 0);

      controller.moveTo(rotation: 45);
      await tester.pumpAndSettle();
      expect(opacityOf(tester), 1);
      final icon = tester.widget<Transform>(
        find.descendant(
          of: find.byType(OsmCompassButton),
          matching: find.byType(Transform),
        ),
      );
      // The needle turns with the map: 45° clockwise.
      expect(icon.transform.getRotation().entry(1, 0), closeTo(0.7071, 1e-4));

      controller.isFollowingHeading.value = true;
      await tester.tap(
        find.descendant(
          of: find.byType(OsmCompassButton),
          matching: find.byType(OsmMapButton),
        ),
      );
      await tester.pumpAndSettle();
      expect(controller.rotation, 0);
      expect(controller.isFollowingHeading.value, isFalse);
      expect(opacityOf(tester), 0);
    });

    testWidgets('can stay visible while north is up', (tester) async {
      await TestMap.pump(
        tester,
        controller: controller,
        layers: const [OsmCompassButton(hideWhenNorthUp: false)],
      );
      expect(opacityOf(tester), 1);
    });
  });

  group('heading mode', () {
    testWidgets('alwaysWithHeading turns the map so the heading points up', (
      tester,
    ) async {
      await TestMap.pump(
        tester,
        controller: controller,
        layers: [
          OsmUserLocationLayer(
            positionStream: positions.stream,
            headingStream: headings.stream,
            follow: OsmUserLocationFollow.alwaysWithHeading,
            moveDuration: Duration.zero,
          ),
        ],
      );
      expect(controller.isFollowingHeading.value, isTrue);
      positions.add(at(TestMap.madrid));
      headings.add(90);
      await tester.pumpAndSettle();
      // Facing east: east is up, so the map is turned 90° counter-clockwise.
      expect(controller.rotation, closeTo(270, 1e-9));

      headings.add(180);
      await tester.pumpAndSettle();
      expect(controller.rotation, closeTo(180, 1e-9));

      // Turned off: later headings no longer move the map.
      controller.isFollowingHeading.value = false;
      headings.add(30);
      await tester.pumpAndSettle();
      expect(controller.rotation, closeTo(180, 1e-9));

      // Turned back on: the latest heading applies at once.
      controller.isFollowingHeading.value = true;
      await tester.pump();
      expect(controller.rotation, closeTo(330, 1e-9));
    });

    testWidgets('leaving alwaysWithHeading stops turning the map', (
      tester,
    ) async {
      Future<void> pumpLayer(OsmUserLocationFollow follow) => TestMap.pump(
        tester,
        controller: controller,
        layers: [
          OsmUserLocationLayer(
            positionStream: positions.stream,
            headingStream: headings.stream,
            follow: follow,
            moveDuration: Duration.zero,
          ),
        ],
      );
      await pumpLayer(OsmUserLocationFollow.alwaysWithHeading);
      positions.add(at(TestMap.madrid));
      headings.add(90);
      await tester.pumpAndSettle();
      expect(controller.rotation, closeTo(270, 1e-9));

      await pumpLayer(OsmUserLocationFollow.always);
      expect(controller.isFollowingHeading.value, isFalse);
      headings.add(180);
      await tester.pumpAndSettle();
      expect(controller.rotation, closeTo(270, 1e-9));
    });

    testWidgets('resuming the follow turns the map without a new heading', (
      tester,
    ) async {
      await TestMap.pump(
        tester,
        controller: controller,
        layers: [
          OsmUserLocationLayer(
            positionStream: positions.stream,
            headingStream: headings.stream,
            follow: OsmUserLocationFollow.alwaysWithHeading,
            moveDuration: Duration.zero,
          ),
        ],
      );
      positions.add(at(TestMap.madrid));
      headings.add(90);
      await tester.pumpAndSettle();
      controller
        ..isFollowingUser.value = false
        ..moveTo(rotation: 0);
      expect(controller.rotation, 0);
      controller.isFollowingUser.value = true;
      await tester.pump();
      expect(controller.rotation, closeTo(270, 1e-9));
    });

    testWidgets('follow always does not turn the map by itself', (
      tester,
    ) async {
      await TestMap.pump(
        tester,
        controller: controller,
        layers: [
          OsmUserLocationLayer(
            positionStream: positions.stream,
            headingStream: headings.stream,
            follow: OsmUserLocationFollow.always,
            moveDuration: Duration.zero,
          ),
        ],
      );
      positions.add(at(TestMap.madrid));
      headings.add(90);
      await tester.pumpAndSettle();
      expect(controller.rotation, 0);
    });

    testWidgets('the locate button toggles heading mode while following', (
      tester,
    ) async {
      await TestMap.pump(
        tester,
        controller: controller,
        layers: [
          OsmUserLocationLayer(
            positionStream: positions.stream,
            headingStream: headings.stream,
            follow: OsmUserLocationFollow.always,
            moveDuration: Duration.zero,
          ),
          const OsmLocateButton(headingMode: true),
        ],
      );
      positions.add(at(TestMap.madrid));
      headings.add(90);
      await tester.pumpAndSettle();

      Finder icon(OsmIconShape shape) => find.byWidgetPredicate(
        (widget) => widget is OsmIcon && widget.shape == shape,
      );
      expect(icon(OsmIconShape.locateActive), findsOneWidget);

      await tester.tap(find.byType(OsmMapButton));
      await tester.pumpAndSettle();
      expect(controller.isFollowingHeading.value, isTrue);
      expect(controller.rotation, closeTo(270, 1e-9));
      expect(icon(OsmIconShape.locateHeading), findsOneWidget);

      await tester.tap(find.byType(OsmMapButton));
      await tester.pumpAndSettle();
      expect(controller.isFollowingHeading.value, isFalse);
      expect(controller.rotation, 0);
      expect(icon(OsmIconShape.locateActive), findsOneWidget);
    });
  });

  testWidgets('OsmMap.simple shows the compass above the other buttons', (
    tester,
  ) async {
    tester.view
      ..physicalSize = TestMap.size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: OsmMap.simple(
          controller: controller,
          followHeading: true,
          showStatusBanner: false,
          tileServer: OsmTileServer.openStreetMap(userAgent: 'test'),
          layers: const [],
        ),
      ),
    );
    final compass = tester.widget<OsmCompassButton>(
      find.byType(OsmCompassButton),
    );
    expect(compass.padding, const EdgeInsets.fromLTRB(12, 12, 12, 204));
    expect(
      tester.widget<OsmLocateButton>(find.byType(OsmLocateButton)).headingMode,
      isTrue,
    );
    expect(
      tester
          .widget<OsmUserLocationLayer>(find.byType(OsmUserLocationLayer))
          .follow,
      OsmUserLocationFollow.alwaysWithHeading,
    );
    await tester.pumpWidget(const SizedBox());
  });
}
