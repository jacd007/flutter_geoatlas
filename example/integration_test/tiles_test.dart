import 'package:flutter/widgets.dart';
import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// Downloads real tiles from tile.openstreetmap.org (network required).
/// Checks the native HTTP stack, the default User-Agent (OSM rejects
/// requests without a valid one) and image decoding.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the visible tiles download and decode', (tester) async {
    final memory = OsmTileMemoryCache();
    final controller = OsmMapController();
    const disk = OsmTileNoDiskCache();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: OsmMap(
          controller: controller,
          options: const OsmMapOptions(
            initialCamera: OsmMapCamera(
              center: GeoLatLng(40.4168, -3.7038),
              zoom: 12,
            ),
          ),
          layers: [
            OsmTileLayer(
              server: OsmTileServer.openStreetMap(),
              memoryCache: memory,
              diskCache: disk,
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
    controller.dispose();
  });
}
