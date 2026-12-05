import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_geoatlas/src/layers/osm_shape_projector.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/test_map.dart';

void main() {
  const viewport = Size(400, 300);
  const madrid = GeoLatLng(40.4168, -3.7038);
  const rotated = OsmMapCamera(center: madrid, zoom: 12, rotation: 37);

  Matcher near(Offset expected, [double tolerance = 1e-6]) => isA<Offset>()
      .having((o) => o.dx, 'dx', closeTo(expected.dx, tolerance))
      .having((o) => o.dy, 'dy', closeTo(expected.dy, tolerance));

  group('OsmMapCamera with rotation', () {
    test('a point north of the center moves right at 90°', () {
      const camera = OsmMapCamera(center: madrid, zoom: 12, rotation: 90);
      final north = camera.toScreen(const GeoLatLng(40.43, -3.7038), viewport);
      expect(north.dx, greaterThan(200));
      expect(north.dy, closeTo(150, 1e-6));
    });

    test('toScreen and toCoordinate are inverse', () {
      const point = GeoLatLng(40.43, -3.69);
      final back = rotated.toCoordinate(
        rotated.toScreen(point, viewport),
        viewport,
      );
      expect(back.latitude, closeTo(point.latitude, 1e-9));
      expect(back.longitude, closeTo(point.longitude, 1e-9));
    });

    test('panBy moves the content with the finger', () {
      const point = GeoLatLng(40.42, -3.70);
      final before = rotated.toScreen(point, viewport);
      final after = rotated
          .panBy(const Offset(30, -50))
          .toScreen(point, viewport);
      expect(after, near(before + const Offset(30, -50)));
    });

    test('zoomAround and rotateAround keep the focal coordinate', () {
      const focal = Offset(60, 240);
      final under = rotated.toCoordinate(focal, viewport);
      for (final camera in [
        rotated.zoomAround(focal, 14, viewport),
        rotated.rotateAround(focal, 300, viewport),
      ]) {
        final after = camera.toCoordinate(focal, viewport);
        expect(after.latitude, closeTo(under.latitude, 1e-9));
        expect(after.longitude, closeTo(under.longitude, 1e-9));
      }
      expect(rotated.rotateAround(focal, 300, viewport).rotation, 300);
      expect(rotated.zoomAround(focal, 14, viewport).rotation, 37);
    });

    test('visibleBounds contains every corner of the turned screen', () {
      final bounds = rotated.visibleBounds(viewport);
      for (final corner in const [
        Offset.zero,
        Offset(400, 0),
        Offset(0, 300),
        Offset(400, 300),
      ]) {
        expect(bounds.contains(rotated.toCoordinate(corner, viewport)), isTrue);
      }
    });

    test('rotatedViewportSize is the box around the turned screen', () {
      expect(
        rotated.copyWith(rotation: 0).rotatedViewportSize(viewport),
        viewport,
      );
      final quarter = rotated
          .copyWith(rotation: 90)
          .rotatedViewportSize(viewport);
      expect(quarter.width, closeTo(300, 1e-9));
      expect(quarter.height, closeTo(400, 1e-9));
    });

    test('fitBounds keeps a turned area inside the padding', () {
      const area = GeoLatLngBounds(
        south: 40.38,
        west: -3.75,
        north: 40.45,
        east: -3.65,
      );
      const padding = EdgeInsets.all(20);
      final fitted = OsmMapCamera.fitBounds(
        area,
        viewport,
        padding: padding,
        rotation: 30,
      );
      expect(fitted.rotation, 30);
      for (final corner in [
        area.northWest,
        area.southEast,
        GeoLatLng(area.north, area.east),
        GeoLatLng(area.south, area.west),
      ]) {
        final screen = fitted.toScreen(corner, viewport);
        expect(screen.dx, inInclusiveRange(20 - 1e-6, 380 + 1e-6));
        expect(screen.dy, inInclusiveRange(20 - 1e-6, 280 + 1e-6));
      }
    });

    test('rotation helpers, equality and toString', () {
      expect(OsmMapCamera.normalizeRotation(-90), 270);
      expect(OsmMapCamera.normalizeRotation(720), 0);
      expect(const OsmMapCamera(center: madrid).isNorthUp, isTrue);
      expect(rotated.copyWith(rotation: 359.999).isNorthUp, isTrue);
      expect(rotated.isNorthUp, isFalse);
      expect(rotated, rotated.copyWith());
      expect(rotated, isNot(rotated.copyWith(rotation: 38)));
      expect(rotated.hashCode, rotated.copyWith().hashCode);
      expect(rotated.toString(), contains('rotation: 37'));
      expect(rotated.copyWith(rotation: 0).toString(), isNot(contains('rot')));
    });
  });

  group('OsmMapOptions with rotation', () {
    test('constrain normalizes the rotation', () {
      const options = OsmMapOptions();
      final camera = options.constrain(
        rotated.copyWith(rotation: -45),
        viewport,
      );
      expect(camera.rotation, 315);
    });

    test('constrain keeps the turned corners inside the world', () {
      const options = OsmMapOptions();
      // A quarter turn shows 400 px vertically (the viewport width), so the
      // center must stay 200 px below the top of the world.
      const nearPole = OsmMapCamera(
        center: GeoLatLng(80, 0),
        zoom: 2,
        rotation: 90,
      );
      final camera = options.constrain(nearPole, viewport);
      expect(camera.centerPixel.dy, closeTo(200, 1e-6));
    });

    test('equality includes the rotation options', () {
      expect(
        const OsmMapOptions(),
        isNot(const OsmMapOptions(enableRotation: false)),
      );
      expect(
        const OsmMapOptions().hashCode,
        isNot(const OsmMapOptions(rotationThreshold: 20).hashCode),
      );
    });
  });

  group('projection of shapes and markers', () {
    test('shape and marker projection match the camera', () {
      const points = [GeoLatLng(40.43, -3.69), GeoLatLng(40.40, -3.72)];
      final normalized = OsmShapeProjector.normalized(points);
      final screen = OsmShapeProjector.toScreen(
        normalized,
        rotated,
        viewport,
        simplify: false,
      );
      for (var i = 0; i < points.length; i++) {
        expect(screen[i], near(rotated.toScreen(points[i], viewport), 1e-6));
      }
      final marker = OsmShapeProjector.pointToScreen(
        OsmShapeProjector.normalizedPoint(points.first),
        rotated.worldSize,
        rotated.centerPixel,
        viewport,
        cos: 0.7986355100472928, // cos 37°
        sin: 0.6018150231520483, // sin 37°
      );
      expect(marker, near(rotated.toScreen(points.first, viewport), 1e-6));
    });

    test('screenBounds contains the turned shape', () {
      const points = [GeoLatLng(40.43, -3.69), GeoLatLng(40.40, -3.72)];
      final bounds = OsmShapeProjector.screenBounds(
        OsmShapeProjector.normalizedBounds(points),
        rotated,
        viewport,
      );
      for (final corner in const [
        GeoLatLng(40.43, -3.69),
        GeoLatLng(40.40, -3.72),
        GeoLatLng(40.43, -3.72),
        GeoLatLng(40.40, -3.69),
      ]) {
        expect(
          bounds.inflate(1e-6).contains(rotated.toScreen(corner, viewport)),
          isTrue,
        );
      }
    });
  });

  group('OsmMapController rotation', () {
    late OsmMapController controller;
    setUp(() => controller = OsmMapController());
    tearDown(() => controller.dispose());

    testWidgets('moveTo, animateTo and resetNorth', (tester) async {
      await TestMap.pump(tester, controller: controller);
      controller.moveTo(rotation: -90);
      expect(controller.rotation, 270);

      // 270 → 10 turns the short way, through north.
      final done = controller.animateTo(rotation: 10);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 175));
      final halfway = controller.rotation;
      expect(halfway > 300 || halfway < 10, isTrue, reason: '$halfway');
      await tester.pumpAndSettle();
      await tester.runAsync(() => done);
      expect(controller.rotation, closeTo(10, 1e-9));

      controller.isFollowingHeading.value = true;
      unawaited(controller.resetNorth());
      await tester.pumpAndSettle();
      expect(controller.rotation, 0);
      expect(controller.isFollowingHeading.value, isFalse);
    });

    testWidgets('an animated move keeps a rotation changed meanwhile', (
      tester,
    ) async {
      await TestMap.pump(tester, controller: controller);
      unawaited(controller.animateTo(center: const GeoLatLng(41, -3)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      controller.setCamera(controller.camera.copyWith(rotation: 45));
      await tester.pumpAndSettle();
      expect(controller.rotation, 45);
      expect(controller.center.latitude, closeTo(41, 1e-9));
    });

    testWidgets('fitBounds keeps the rotation', (tester) async {
      await TestMap.pump(tester, controller: controller);
      controller.moveTo(rotation: 30);
      await controller.fitBounds(
        const GeoLatLngBounds(south: 40, west: -4, north: 41, east: -3),
        animate: false,
      );
      expect(controller.rotation, 30);
    });
  });

  group('twist gesture', () {
    late OsmMapController controller;
    setUp(() => controller = OsmMapController());
    tearDown(() => controller.dispose());

    Future<void> pump(WidgetTester tester, OsmMapOptions options) async {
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
            layers: const [],
          ),
        ),
      );
      await tester.pump();
    }

    /// Two fingers 200 px apart around the center, turned by [degrees]
    /// clockwise in small steps.
    Future<void> twist(WidgetTester tester, double degrees) async {
      const center = Offset(400, 300);
      final first = await tester.startGesture(center - const Offset(100, 0));
      final second = await tester.startGesture(center + const Offset(100, 0));
      await tester.pump();
      const steps = 10;
      for (var i = 1; i <= steps; i++) {
        final angle = degrees * i / steps * 3.141592653589793 / 180;
        final arm = Offset.fromDirection(angle, 100);
        await first.moveTo(center - arm);
        await second.moveTo(center + arm);
        await tester.pump();
      }
      await first.up();
      await second.up();
      await tester.pumpAndSettle();
    }

    const start = OsmMapOptions(
      initialCamera: OsmMapCamera(center: madrid, zoom: 10),
    );

    testWidgets('turns the map once past the threshold', (tester) async {
      await pump(tester, start);
      controller.isFollowingHeading.value = true;
      await twist(tester, 40);
      // Clockwise, by the twist minus the 10° threshold (and minus the few
      // degrees turned before the gesture is recognized).
      expect(controller.rotation, inExclusiveRange(10, 30.5));
      expect(controller.zoom, closeTo(10, 0.01));
      expect(controller.isFollowingHeading.value, isFalse);
    });

    testWidgets('a small twist does not turn the map', (tester) async {
      await pump(tester, start);
      await twist(tester, 8);
      expect(controller.rotation, 0);
    });

    testWidgets('turning counter-clockwise and disabled rotation', (
      tester,
    ) async {
      await pump(tester, start);
      await twist(tester, -30);
      expect(controller.rotation, inExclusiveRange(339.5, 355));

      controller.moveTo(rotation: 0);
      await pump(
        tester,
        const OsmMapOptions(
          initialCamera: OsmMapCamera(center: madrid, zoom: 10),
          enableRotation: false,
        ),
      );
      await twist(tester, 60);
      expect(controller.rotation, 0);
    });

    testWidgets('dragging a rotated map moves it with the finger', (
      tester,
    ) async {
      await pump(tester, start);
      controller.moveTo(rotation: 60);
      const point = GeoLatLng(40.45, -3.65);
      final finger = await tester.startGesture(const Offset(300, 300));
      // Past the touch slop: the drag starts here.
      await finger.moveBy(const Offset(20, 0));
      final before = controller.camera.toScreen(point, const Size(800, 600));
      await finger.moveBy(const Offset(60, 30));
      await finger.up();
      // No fling: compare before it glides.
      final after = controller.camera.toScreen(point, const Size(800, 600));
      expect(after, near(before + const Offset(60, 30), 1e-6));
      await tester.pumpAndSettle();
    });
  });
}
