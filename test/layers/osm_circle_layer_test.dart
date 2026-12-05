import 'package:flutter/widgets.dart';
import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_geoatlas/src/layers/osm_circle_painter.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/test_map.dart';

void main() {
  late OsmMapController controller;
  setUp(() => controller = OsmMapController());
  tearDown(() => controller.dispose());

  test('the radius in pixels follows meters per pixel and zoom', () {
    const circle = OsmCircle(center: TestMap.madrid, radiusMeters: 1000);
    const camera = OsmMapCamera(center: TestMap.madrid, zoom: 15);
    final (center, radius) = OsmCirclePainter.project(
      circle,
      camera,
      TestMap.size,
    );
    expect(center.dx, closeTo(400, 1e-6));
    final metersPerPixel = GeoWebMercatorProjection.metersPerPixel(
      TestMap.madrid.latitude,
      15,
    );
    expect(radius, closeTo(1000 / metersPerPixel, 1e-9));
    final (_, zoomedOut) = OsmCirclePainter.project(
      circle,
      camera.copyWith(zoom: 14),
      TestMap.size,
    );
    expect(zoomedOut, closeTo(radius / 2, 1e-9));
  });

  testWidgets('taps inside the topmost circle are reported', (tester) async {
    final tapped = <Object?>[];
    await TestMap.pump(
      tester,
      controller: controller,
      layers: [
        OsmCircleLayer(
          circles: const [
            OsmCircle(center: TestMap.madrid, radiusMeters: 20000, id: 'big'),
            OsmCircle(center: TestMap.madrid, radiusMeters: 3000, id: 'small'),
          ],
          onTap: (circle, _) => tapped.add(circle.id),
        ),
      ],
    );
    expect(find.byType(CustomPaint), findsWidgets);
    await TestMap.tapAt(tester, const Offset(400, 300));
    // Zoom 10: 3 km is about 25 px, 20 km about 170 px.
    await TestMap.tapAt(tester, const Offset(400, 400));
    await TestMap.tapAt(tester, const Offset(790, 590));
    expect(tapped, ['small', 'big']);
  });
}
