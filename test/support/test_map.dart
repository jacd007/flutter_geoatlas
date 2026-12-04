import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pumps an 800x600 [OsmMap] centered on Madrid at zoom 10, without tiles.
abstract final class TestMap {
  /// Center of the test map.
  static const GeoLatLng madrid = GeoLatLng(40.4168, -3.7038);

  /// Size of the test map.
  static const Size size = Size(800, 600);

  /// Pumps the map with [layers].
  static Future<void> pump(
    WidgetTester tester, {
    required OsmMapController controller,
    List<Widget> layers = const [],
    void Function(OsmMapEvent event)? onEvent,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: OsmMap(
          controller: controller,
          onEvent: onEvent,
          options: const OsmMapOptions(
            initialCamera: OsmMapCamera(center: madrid, zoom: 10),
          ),
          layers: layers,
        ),
      ),
    );
    await tester.pump();
  }

  /// Screen position of [point] on the test map.
  static Offset screenOf(OsmMapController controller, GeoLatLng point) =>
      controller.camera.toScreen(point, size);

  /// Waits for a tap to be confirmed (past the double-tap timeout).
  static Future<void> tapAt(WidgetTester tester, Offset position) async {
    await tester.tapAt(position);
    await tester.pump(kDoubleTapTimeout + const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
  }
}
