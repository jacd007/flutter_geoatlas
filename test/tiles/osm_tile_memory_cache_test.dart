import 'dart:ui' as ui;

import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/test_images.dart';

void main() {
  testWidgets('evicts the least recently used image and disposes it', (
    tester,
  ) async {
    final images = await tester.runAsync(
      () => Future.wait([
        for (var i = 0; i < 3; i++) TestImages.create(width: 10, height: 10),
      ]),
    );
    final [a, b, c] = images!;
    // Room for two 10x10 images (400 bytes each).
    final cache = OsmTileMemoryCache(maxBytes: 800)
      ..put('a', a)
      ..put('b', b);
    expect(cache.bytesUsed, 800);

    cache.get('a'); // a is now more recent than b.
    cache.put('c', c);

    expect(cache.contains('b'), isFalse);
    expect(b.debugDisposed, isTrue);
    expect(cache.contains('a'), isTrue);
    expect(cache.contains('c'), isTrue);
    expect(cache.bytesUsed, 800);

    cache.clear();
    expect(a.debugDisposed, isTrue);
    expect(c.debugDisposed, isTrue);
    expect(cache.length, 0);
  });

  testWidgets('replacing a key disposes the old image', (tester) async {
    final images = await tester.runAsync(
      () => Future.wait([
        TestImages.create(width: 4, height: 4),
        TestImages.create(width: 4, height: 4),
      ]),
    );
    final [ui.Image first, ui.Image second] = images!;
    final cache = OsmTileMemoryCache()
      ..put('k', first)
      ..put('k', second);
    expect(first.debugDisposed, isTrue);
    expect(cache.peek('k'), same(second));
    cache.clear();
  });

  testWidgets('reserve makes room for every tile on screen', (tester) async {
    final images = await tester.runAsync(
      () => Future.wait([
        for (var i = 0; i < 3; i++) TestImages.create(width: 10, height: 10),
      ]),
    );
    final cache = OsmTileMemoryCache(maxBytes: 400)..reserve(1200);
    for (var i = 0; i < 3; i++) {
      cache.put('$i', images![i]);
    }
    expect(cache.length, 3);
    cache.reserve(0); // Back to the normal limit: oldest evicted.
    expect(cache.length, 1);
    expect(cache.contains('2'), isTrue);
    cache.clear();
  });
}
