import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_geoatlas/src/layers/osm_polyline_painter.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_tile_downloader.dart';
import '../support/test_map.dart';

void main() {
  test('L1 a long dashed line only dashes the visible part', () {
    // Two-point line Madrid -> Moscow, camera at zoom 19 on Madrid end so
    // the segment crosses the screen.
    final controller = OsmMapController();
    addTearDown(controller.dispose);
    controller.moveTo(center: const GeoLatLng(40.4168, -3.7038), zoom: 19);
    final painter = OsmPolylinePainter(
      controller: controller,
      polylines: [
        const OsmPolyline(
          points: [GeoLatLng(40.4168, -3.7038), GeoLatLng(35.68, 139.69)],
          dashPattern: [1, 1],
        ),
      ],
    );
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final watch = Stopwatch()..start();
    painter.paint(canvas, const Size(800, 600));
    watch.stop();
    recorder.endRecording().dispose();
    // Dashing the whole segment took over a second; the visible part
    // takes a few milliseconds. The margin keeps slow CI machines green.
    expect(watch.elapsedMilliseconds, lessThan(400));
  });

  testWidgets('L2 a 1-point polyline is not drawn, so it is not tappable', (
    tester,
  ) async {
    final controller = OsmMapController();
    addTearDown(controller.dispose);
    OsmPolyline? tapped;
    const line = OsmPolyline(points: [TestMap.madrid]);
    await TestMap.pump(
      tester,
      controller: controller,
      layers: [
        OsmPolylineLayer(polylines: [line], onTap: (p, _) => tapped = p),
      ],
    );
    await TestMap.tapAt(tester, const Offset(400, 300));
    expect(tapped, isNull);
  });

  test('L3 no flood of tiles when the camera is far below server minZoom', () {
    final tiles = OsmTileCalculator.visibleTiles(
      center: const GeoLatLng(0, 0),
      zoom: 2,
      tileZoom: OsmTileCalculator.tileZoomFor(2, minZoom: 10, maxZoom: 19),
      viewport: const Size(800, 600),
    );
    // Whole world at z10 is 1024*1024 tiles.
    expect(tiles.length, lessThan(5000));
  });

  testWidgets('L4 server minZoom 5 at map zoom 0 does not download the whole '
      'z5 world', (tester) async {
    final controller = OsmMapController();
    addTearDown(controller.dispose);
    final downloader = FakeTileDownloader(autoRespond: (_) => null);
    tester.view
      ..physicalSize = const Size(800, 600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: OsmMap(
          controller: controller,
          options: const OsmMapOptions(
            initialCamera: OsmMapCamera(center: GeoLatLng(0, 0), zoom: 0),
          ),
          layers: [
            OsmTileLayer(
              server: OsmTileServer(
                urlTemplate: 'https://t.example.com/{z}/{x}/{y}.png',
                minZoom: 5,
              ),
              preloadBuffer: 0,
              downloader: downloader,
              diskCache: const OsmTileNoDiskCache(),
              memoryCache: OsmTileMemoryCache(),
            ),
          ],
        ),
      ),
    );
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }
    final unique = downloader.requested.toSet().length;
    // 800x600 viewport -> a handful of 256 px tiles on screen.
    expect(unique, lessThan(100));
  });
}
