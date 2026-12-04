import 'package:flutter/widgets.dart';
import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/test_map.dart';

void main() {
  late OsmMapController controller;
  setUp(() => controller = OsmMapController());
  tearDown(() => controller.dispose());

  const route = [
    GeoLatLng(40.40, -3.75),
    GeoLatLng(40.43, -3.70),
    GeoLatLng(40.41, -3.65),
  ];
  const zone = [
    GeoLatLng(40.30, -3.90),
    GeoLatLng(40.30, -3.80),
    GeoLatLng(40.38, -3.80),
    GeoLatLng(40.38, -3.90),
  ];
  const hole = [
    GeoLatLng(40.33, -3.87),
    GeoLatLng(40.33, -3.83),
    GeoLatLng(40.35, -3.83),
    GeoLatLng(40.35, -3.87),
  ];

  testWidgets('tapping near a polyline reports it', (tester) async {
    final tapped = <Object?>[];
    await TestMap.pump(
      tester,
      controller: controller,
      layers: [
        OsmPolylineLayer(
          polylines: const [
            OsmPolyline(points: route, id: 'route', dashPattern: [8, 4]),
          ],
          onTap: (polyline, position) => tapped.add(polyline.id),
        ),
      ],
    );
    final onLine = TestMap.screenOf(controller, route[1]);
    await TestMap.tapAt(tester, onLine.translate(0, 8));
    expect(tapped, ['route']);
    await TestMap.tapAt(tester, onLine.translate(0, 80));
    expect(tapped, ['route']);
  });

  testWidgets('tapping a polygon reports it, except inside a hole', (
    tester,
  ) async {
    final tapped = <Object?>[];
    await TestMap.pump(
      tester,
      controller: controller,
      layers: [
        OsmPolygonLayer(
          polygons: const [
            OsmPolygon(points: zone, holes: [hole], id: 'zone'),
          ],
          onTap: (polygon, position) => tapped.add(polygon.id),
        ),
      ],
    );
    await TestMap.tapAt(
      tester,
      TestMap.screenOf(controller, const GeoLatLng(40.31, -3.89)),
    );
    expect(tapped, ['zone']);
    await TestMap.tapAt(
      tester,
      TestMap.screenOf(controller, const GeoLatLng(40.34, -3.85)),
    );
    expect(tapped, ['zone']);
  });

  testWidgets('shape layers on top do not block markers below', (tester) async {
    var markerTaps = 0;
    await TestMap.pump(
      tester,
      controller: controller,
      layers: [
        OsmMarkerLayer(
          markers: [
            OsmMarker(
              position: TestMap.madrid,
              anchor: Alignment.center,
              onTap: () => markerTaps++,
              child: Container(key: const Key('m')),
            ),
          ],
        ),
        const OsmPolygonLayer(polygons: [OsmPolygon(points: zone)]),
        const OsmPolylineLayer(polylines: [OsmPolyline(points: route)]),
      ],
    );
    await TestMap.tapAt(tester, tester.getCenter(find.byKey(const Key('m'))));
    expect(markerTaps, 1);
  });
}
