import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_geoatlas/src/layers/osm_tile_painter.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_tile_downloader.dart';
import '../support/test_images.dart';
import '../support/test_map.dart';

void main() {
  late OsmMapController controller;
  setUp(() => controller = OsmMapController());
  tearDown(() => controller.dispose());

  OsmTilePainter painterOf(WidgetTester tester) => tester
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .map((paint) => paint.painter)
      .whereType<OsmTilePainter>()
      .single;

  OsmTileLayer layer({
    ColorFilter? colorFilter,
    ColorFilter? darkModeFilter,
    double opacity = 1,
    Duration fadeIn = Duration.zero,
    OsmTileDownloader? downloader,
  }) => OsmTileLayer(
    server: OsmTileServer.openStreetMap(userAgent: 'test'),
    downloader: downloader ?? FakeTileDownloader(autoRespond: (_) => null),
    diskCache: const OsmTileNoDiskCache(),
    memoryCache: OsmTileMemoryCache(),
    colorFilter: colorFilter,
    darkModeFilter: darkModeFilter,
    opacity: opacity,
    fadeInDuration: fadeIn,
  );

  testWidgets('darkModeFilter replaces colorFilter in system dark mode', (
    tester,
  ) async {
    // Set explicitly: a browser may start in dark mode.
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await TestMap.pump(
      tester,
      controller: controller,
      layers: [
        layer(
          colorFilter: OsmTileFilters.grayscale,
          darkModeFilter: OsmTileFilters.dark,
          opacity: 0.5,
        ),
      ],
    );
    expect(painterOf(tester).colorFilter, OsmTileFilters.grayscale);
    expect(painterOf(tester).opacity, 0.5);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpWidget(
      MediaQuery.fromView(
        view: tester.view,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: OsmMap(
            controller: controller,
            layers: [
              layer(
                colorFilter: OsmTileFilters.grayscale,
                darkModeFilter: OsmTileFilters.dark,
              ),
            ],
          ),
        ),
      ),
    );
    expect(painterOf(tester).colorFilter, OsmTileFilters.dark);
  });

  testWidgets('a new tile fades in, then the animation stops', (tester) async {
    final png = await tester.runAsync(TestImages.png);
    final downloader = FakeTileDownloader(
      autoRespond: (_) => OsmTileResponse(
        bytes: Uint8List.fromList(png!),
        expiresAt: DateTime.utc(2100),
      ),
    );
    await TestMap.pump(
      tester,
      controller: controller,
      layers: [
        layer(
          fadeIn: const Duration(milliseconds: 200),
          downloader: downloader,
        ),
      ],
    );
    // Decoding needs real asynchronous work.
    for (var i = 0; i < 50 && !tester.binding.hasScheduledFrame; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
    }
    await tester.pump();
    await tester.pump();
    final fade = painterOf(tester).fade!;
    expect(fade.animation.isAnimating, isTrue);
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump(const Duration(milliseconds: 250));
    expect(fade.animation.isAnimating, isFalse);
  });

  test('OsmTileFilters turn white into black and keep water blue', () {
    List<double> apply(ColorFilter filter, List<double> rgb) {
      // ColorFilter does not expose its matrix; recompute from toString.
      final values = RegExp(r'-?\d+(\.\d+)?')
          .allMatches(filter.toString())
          .map((m) => double.parse(m.group(0)!))
          .toList();
      final m = values.sublist(values.length - 20);
      return [
        for (var row = 0; row < 3; row++)
          (m[row * 5] * rgb[0] +
                  m[row * 5 + 1] * rgb[1] +
                  m[row * 5 + 2] * rgb[2] +
                  m[row * 5 + 4])
              .clamp(0, 255)
              .toDouble(),
      ];
    }

    expect(
      apply(OsmTileFilters.dark, [255, 255, 255]),
      everyElement(lessThan(1)),
    );
    final water = apply(OsmTileFilters.dark, [170, 211, 223]);
    expect(water[2], greaterThan(water[0]));
    final grey = apply(OsmTileFilters.grayscale, [255, 0, 0]);
    expect(grey[0], closeTo(grey[1], 1e-9));
  });
}
