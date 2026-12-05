import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// Offline tiles on a device: the native side gives a persistent folder,
/// tiles the map shows are saved there and read back (network required for
/// the first part).
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the offline store keeps the tiles the map shows', (
    tester,
  ) async {
    final store = OsmOfflineTiles(name: 'integration_test');
    await store.clear();
    await store.write(
      'probe',
      Uint8List.fromList([1, 2, 3]),
      DateTime.utc(2100),
    );
    expect((await store.read('probe'))?.bytes, [1, 2, 3]);

    final memory = OsmTileMemoryCache();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: OsmMap(
          options: const OsmMapOptions(
            initialCamera: OsmMapCamera(
              center: GeoLatLng(40.4168, -3.7038),
              zoom: 12,
            ),
          ),
          layers: [
            OsmTileLayer(
              server: OsmTileServer.openStreetMap(),
              offline: store,
              memoryCache: memory,
            ),
          ],
        ),
      ),
    );
    for (var i = 0; i < 100 && memory.length < 4; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
    }
    expect(memory.length, greaterThanOrEqualTo(4));
    // Writes finish shortly after the tiles appear.
    var size = 0;
    for (var i = 0; i < 50 && size < 10000; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      size = await store.sizeInBytes();
    }
    expect(size, greaterThan(10000));
    await store.clear();
  });
}
