// Pixel comparisons depend on the platform's rasterizer; the reference
// images were generated on macOS. Regenerate with:
//   flutter test --update-goldens test/goldens
@TestOn('mac-os')
@Tags(['golden'])
library;

import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_tile_downloader.dart';

void main() {
  const center = GeoLatLng(40.4168, -3.7038);
  const size = Size(320, 320);
  late OsmMapController controller;

  setUp(() => controller = OsmMapController());
  tearDown(() => controller.dispose());

  Future<void> pumpMap(
    WidgetTester tester,
    List<Widget> layers, {
    double zoom = 15,
    double rotation = 0,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: RepaintBoundary(
          key: const Key('map'),
          child: OsmMap(
            controller: controller,
            options: OsmMapOptions(
              initialCamera: OsmMapCamera(
                center: center,
                zoom: zoom,
                rotation: rotation,
              ),
            ),
            layers: layers,
          ),
        ),
      ),
    );
    await tester.pump();
  }

  /// A 256 px tile: red, green, blue and yellow quadrants.
  Future<ui.Image> quadrantTile() {
    const colors = [
      [0xFFE53935, 0xFF43A047],
      [0xFF1E88E5, 0xFFFDD835],
    ];
    final pixels = Uint8List(256 * 256 * 4);
    for (var y = 0; y < 256; y++) {
      for (var x = 0; x < 256; x++) {
        final color = colors[y ~/ 128][x ~/ 128];
        final i = (y * 256 + x) * 4;
        pixels
          ..[i] = (color >> 16) & 0xFF
          ..[i + 1] = (color >> 8) & 0xFF
          ..[i + 2] = color & 0xFF
          ..[i + 3] = 0xFF;
      }
    }
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      pixels,
      256,
      256,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    return completer.future;
  }

  testWidgets('user location: dot, accuracy circle and heading', (
    tester,
  ) async {
    final positions = StreamController<GpsPosition>();
    final headings = StreamController<double>();
    addTearDown(() {
      unawaited(positions.close());
      unawaited(headings.close());
    });
    await pumpMap(tester, [
      OsmUserLocationLayer(
        positionStream: positions.stream,
        headingStream: headings.stream,
        moveDuration: Duration.zero,
      ),
    ]);
    headings.add(45);
    positions.add(
      GpsPosition(
        coordinate: center,
        accuracyMeters: 120,
        timestamp: DateTime.utc(2026),
      ),
    );
    await tester.pump();
    await tester.pump();
    await expectLater(
      find.byKey(const Key('map')),
      matchesGoldenFile('user_location.png'),
    );
  });

  testWidgets('shapes and markers', (tester) async {
    const ring = [
      GeoLatLng(40.4200, -3.7080),
      GeoLatLng(40.4200, -3.7000),
      GeoLatLng(40.4140, -3.7000),
      GeoLatLng(40.4140, -3.7080),
    ];
    const hole = [
      GeoLatLng(40.4185, -3.7060),
      GeoLatLng(40.4185, -3.7020),
      GeoLatLng(40.4155, -3.7020),
      GeoLatLng(40.4155, -3.7060),
    ];
    await pumpMap(tester, [
      const OsmPolygonLayer(
        polygons: [
          OsmPolygon(points: ring, holes: [hole]),
        ],
      ),
      const OsmPolylineLayer(
        polylines: [
          OsmPolyline(
            points: [GeoLatLng(40.4130, -3.7095), GeoLatLng(40.4210, -3.6985)],
            width: 5,
            borderColor: Color(0xFFFFFFFF),
            borderWidth: 2,
            dashPattern: [12, 6],
          ),
        ],
      ),
      OsmMarkerLayer(
        markers: [
          const OsmMarker(position: GeoLatLng(40.4170, -3.7040)),
          OsmMarker(
            position: const GeoLatLng(40.4145, -3.6990),
            size: const Size(24, 24),
            anchor: Alignment.center,
            child: Container(
              decoration: const BoxDecoration(
                color: Color(0xFF43A047),
                shape: BoxShape.circle,
              ),
            ),
          ),
        ],
      ),
    ]);
    await expectLater(
      find.byKey(const Key('map')),
      matchesGoldenFile('shapes_and_markers.png'),
    );
  });

  testWidgets('a missing tile is drawn from its parent', (tester) async {
    // One zoom-9 tile split in four colored quadrants; the map shows zoom
    // 10, whose tiles are not loaded (downloads never finish).
    final parent = await tester.runAsync(quadrantTile);
    final memory = OsmTileMemoryCache();
    final server = OsmTileServer.openStreetMap(userAgent: 'test');
    final tile = OsmTileCalculator.tileAt(center, 9);
    memory.put('${server.cacheKey}|${tile.z}/${tile.x}/${tile.y}', parent!);
    addTearDown(memory.clear);
    await pumpMap(tester, zoom: 10, [
      OsmTileLayer(
        server: server,
        memoryCache: memory,
        diskCache: const OsmTileNoDiskCache(),
        downloader: FakeTileDownloader(),
        showAttribution: false,
      ),
    ]);
    await expectLater(
      find.byKey(const Key('map')),
      matchesGoldenFile('tile_fallback.png'),
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a rotated map: tiles and shapes turn, markers stay upright', (
    tester,
  ) async {
    final parent = await tester.runAsync(quadrantTile);
    final memory = OsmTileMemoryCache();
    final server = OsmTileServer.openStreetMap(userAgent: 'test');
    final tile = OsmTileCalculator.tileAt(center, 9);
    memory.put('${server.cacheKey}|${tile.z}/${tile.x}/${tile.y}', parent!);
    addTearDown(memory.clear);
    await pumpMap(tester, zoom: 10, rotation: 30, [
      OsmTileLayer(
        server: server,
        memoryCache: memory,
        diskCache: const OsmTileNoDiskCache(),
        downloader: FakeTileDownloader(),
        showAttribution: false,
      ),
      const OsmPolygonLayer(
        polygons: [
          OsmPolygon(
            points: [
              GeoLatLng(40.50, -3.80),
              GeoLatLng(40.50, -3.60),
              GeoLatLng(40.34, -3.60),
              GeoLatLng(40.34, -3.80),
            ],
          ),
        ],
      ),
      const OsmMarkerLayer(markers: [OsmMarker(position: center)]),
      const OsmCompassButton(),
    ]);
    await expectLater(
      find.byKey(const Key('map')),
      matchesGoldenFile('rotated_map.png'),
    );
    await tester.pumpWidget(const SizedBox());
  });

  for (final brightness in Brightness.values) {
    testWidgets('controls in ${brightness.name} mode', (tester) async {
      tester.view
        ..physicalSize = const Size(200, 260)
        ..devicePixelRatio = 1;
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await tester.pumpWidget(
        MediaQuery.fromView(
          view: tester.view,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: RepaintBoundary(
              key: const Key('map'),
              child: OsmMap(
                controller: controller,
                options: const OsmMapOptions(
                  initialCamera: OsmMapCamera(center: center, zoom: 12),
                ),
                layers: const [OsmZoomButtons(), OsmLocateButton()],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await expectLater(
        find.byKey(const Key('map')),
        matchesGoldenFile('controls_${brightness.name}.png'),
      );
    });
  }
}
