import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_geoatlas/src/ui/osm_user_location_fix.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/test_map.dart';

void main() {
  late OsmMapController controller;
  late StreamController<GpsPosition> positions;

  setUp(() {
    controller = OsmMapController();
    positions = StreamController<GpsPosition>();
  });
  tearDown(() {
    controller.dispose();
    // Not awaited: with no listener the done future never completes.
    unawaited(positions.close());
  });

  Matcher near(Offset expected) => isA<Offset>()
      .having((o) => o.dx, 'dx', closeTo(expected.dx, 0.5))
      .having((o) => o.dy, 'dy', closeTo(expected.dy, 0.5));

  GpsPosition at(GeoLatLng coordinate, {double? heading, double? speed}) =>
      GpsPosition(
        coordinate: coordinate,
        accuracyMeters: 25,
        timestamp: DateTime.utc(2026),
        headingDegrees: heading,
        speedMetersPerSecond: speed,
      );

  testWidgets('a custom marker widget follows the position smoothly', (
    tester,
  ) async {
    const start = GeoLatLng(40.42, -3.70);
    const end = GeoLatLng(40.43, -3.69);
    await TestMap.pump(
      tester,
      controller: controller,
      layers: [
        OsmUserLocationLayer(
          positionStream: positions.stream,
          markerSize: const Size(20, 20),
          markerBuilder: (context, position) => Container(key: const Key('me')),
        ),
      ],
    );
    positions.add(at(start));
    await tester.pump(); // Deliver the stream event.
    await tester.pump(); // Build the marker.
    expect(
      tester.getCenter(find.byKey(const Key('me'))),
      near(TestMap.screenOf(controller, start)),
    );

    positions.add(at(end));
    await tester.pump(); // Deliver the stream event.
    await tester.pump(); // First animation frame.
    await tester.pump(const Duration(milliseconds: 300));
    final halfway = tester.getCenter(find.byKey(const Key('me')));
    final startScreen = TestMap.screenOf(controller, start);
    final endScreen = TestMap.screenOf(controller, end);
    expect(halfway.dx, greaterThan(startScreen.dx));
    expect(halfway.dx, lessThan(endScreen.dx));

    await tester.pumpAndSettle();
    expect(tester.getCenter(find.byKey(const Key('me'))), near(endScreen));
  });

  testWidgets('follow always centers the map on every fix', (tester) async {
    await TestMap.pump(
      tester,
      controller: controller,
      layers: [
        OsmUserLocationLayer(
          positionStream: positions.stream,
          follow: OsmUserLocationFollow.always,
          followZoom: 15,
        ),
      ],
    );
    positions.add(at(const GeoLatLng(41.39, 2.17)));
    await tester.pumpAndSettle();
    expect(controller.center.latitude, closeTo(41.39, 1e-6));
    expect(controller.zoom, 15);

    positions.add(at(const GeoLatLng(41.40, 2.18)));
    await tester.pumpAndSettle();
    expect(controller.center.latitude, closeTo(41.40, 1e-6));
  });

  testWidgets('follow once centers only the first time', (tester) async {
    await TestMap.pump(
      tester,
      controller: controller,
      layers: [
        OsmUserLocationLayer(
          positionStream: positions.stream,
          follow: OsmUserLocationFollow.once,
        ),
      ],
    );
    positions.add(at(const GeoLatLng(41.39, 2.17)));
    await tester.pumpAndSettle();
    positions.add(at(const GeoLatLng(41.50, 2.30)));
    await tester.pumpAndSettle();
    expect(controller.center.latitude, closeTo(41.39, 1e-6));
  });

  test('fixes interpolate the short way round', () {
    const a = OsmUserLocationFix(
      coordinate: GeoLatLng(0, 179),
      accuracyMeters: 10,
      headingDegrees: 350,
    );
    const b = OsmUserLocationFix(
      coordinate: GeoLatLng(0, -179),
      accuracyMeters: 30,
      headingDegrees: 10,
    );
    final mid = OsmUserLocationFix.lerp(a, b, 0.5);
    // Short way round the antimeridian and the compass.
    expect(mid.coordinate.longitude.abs(), closeTo(180, 1e-9));
    expect(mid.headingDegrees, closeTo(0, 1e-9));
    expect(mid.accuracyMeters, 20);
  });
}
