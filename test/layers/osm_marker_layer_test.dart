import 'package:flutter/widgets.dart';
import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/test_map.dart';

void main() {
  late OsmMapController controller;
  const cafe = GeoLatLng(40.42, -3.70);

  setUp(() => controller = OsmMapController());
  tearDown(() => controller.dispose());

  testWidgets('places the anchor of the widget on the coordinate', (
    tester,
  ) async {
    await TestMap.pump(
      tester,
      controller: controller,
      layers: [
        OsmMarkerLayer(
          markers: [
            OsmMarker(
              position: cafe,
              size: const Size(30, 50),
              child: Container(key: const Key('cafe')),
            ),
          ],
        ),
      ],
    );
    final point = TestMap.screenOf(controller, cafe);
    final rect = tester.getRect(find.byKey(const Key('cafe')));
    expect(rect.size, const Size(30, 50));
    // Default anchor: bottom center.
    expect(rect.bottomCenter.dx, closeTo(point.dx, 1e-6));
    expect(rect.bottomCenter.dy, closeTo(point.dy, 1e-6));
  });

  testWidgets('moves with the map without rebuilding the marker', (
    tester,
  ) async {
    var builds = 0;
    await TestMap.pump(
      tester,
      controller: controller,
      layers: [
        OsmMarkerLayer(
          markers: [
            OsmMarker(
              position: cafe,
              anchor: Alignment.center,
              builder: (context, marker) {
                builds++;
                return Container(key: const Key('cafe'));
              },
            ),
          ],
        ),
      ],
    );
    final buildsBefore = builds;
    controller.moveTo(
      center: controller.camera.panBy(const Offset(50, 20)).center,
    );
    await tester.pump();
    final point = TestMap.screenOf(controller, cafe);
    expect(
      tester.getCenter(find.byKey(const Key('cafe'))).dx,
      closeTo(point.dx, 1e-6),
    );
    expect(builds, buildsBefore);
  });

  testWidgets('builder precedence: marker builder, child, layer builder, pin', (
    tester,
  ) async {
    await TestMap.pump(
      tester,
      controller: controller,
      layers: [
        OsmMarkerLayer(
          markerBuilder: (context, marker) =>
              Text('layer ${marker.id}', textDirection: TextDirection.ltr),
          markers: [
            OsmMarker(
              position: cafe,
              id: 1,
              builder: (context, marker) =>
                  Text('own ${marker.id}', textDirection: TextDirection.ltr),
              child: const Text('child 1', textDirection: TextDirection.ltr),
            ),
            const OsmMarker(
              position: cafe,
              id: 2,
              child: Text('child 2', textDirection: TextDirection.ltr),
            ),
            const OsmMarker(position: cafe, id: 3),
          ],
        ),
        const OsmMarkerLayer(markers: [OsmMarker(position: cafe)]),
      ],
    );
    expect(find.text('own 1'), findsOneWidget);
    expect(find.text('child 1'), findsNothing);
    expect(find.text('child 2'), findsOneWidget);
    expect(find.text('layer 3'), findsOneWidget);
    expect(find.byType(OsmDefaultMarker), findsOneWidget);
  });

  testWidgets('a marker tap calls both callbacks and not the map tap', (
    tester,
  ) async {
    final taps = <String>[];
    final events = <OsmMapEvent>[];
    await TestMap.pump(
      tester,
      controller: controller,
      onEvent: events.add,
      layers: [
        OsmMarkerLayer(
          onMarkerTap: (marker) => taps.add('layer ${marker.id}'),
          markers: [
            OsmMarker(
              position: cafe,
              id: 'cafe',
              onTap: () => taps.add('marker'),
              child: Container(key: const Key('cafe')),
            ),
          ],
        ),
      ],
    );
    await TestMap.tapAt(
      tester,
      tester.getCenter(find.byKey(const Key('cafe'))),
    );
    expect(taps, ['marker', 'layer cafe']);
    expect(events.whereType<OsmMapTapEvent>(), isEmpty);
  });

  testWidgets('only builds markers near the screen', (tester) async {
    await TestMap.pump(
      tester,
      controller: controller,
      layers: [
        OsmMarkerLayer(
          markers: [
            OsmMarker(
              position: cafe,
              child: Container(key: const Key('near')),
            ),
            OsmMarker(
              position: const GeoLatLng(-33.86, 151.2),
              child: Container(key: const Key('sydney')),
            ),
          ],
        ),
      ],
    );
    expect(find.byKey(const Key('near')), findsOneWidget);
    expect(find.byKey(const Key('sydney')), findsNothing);

    controller.moveTo(center: const GeoLatLng(-33.86, 151.2));
    await tester.pump();
    expect(find.byKey(const Key('sydney')), findsOneWidget);
    expect(find.byKey(const Key('near')), findsNothing);
  });
}
