import 'package:flutter/widgets.dart';
import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_geoatlas/testing.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_map.dart';

void main() {
  late GpsFakePlatform gps;
  late OsmMapController controller;
  setUp(() {
    GpsPlatform.instance = gps = GpsFakePlatform(position: TestMap.madrid);
    controller = OsmMapController();
  });
  tearDown(() => controller.dispose());

  test('reports position, permission and service state', () async {
    expect(
      await GpsLocator.instance.getCurrentPosition(),
      isA<GpsPositionFound>(),
    );
    gps.serviceEnabled = false;
    expect(
      await GpsLocator.instance.getCurrentPosition(),
      isA<GpsPositionServiceDisabled>(),
    );
    gps
      ..serviceEnabled = true
      ..permission = const GpsPermissionDenied()
      ..permissionAfterRequest = const GpsPermissionGranted();
    expect(await GpsPermission.check(), const GpsPermissionDenied());
    expect(await GpsPermission.request(), const GpsPermissionGranted());
    expect(gps.permissionRequests, 1);
    expect(await GpsPermission.openAppSettings(), isTrue);
    expect(gps.appSettingsOpened, 1);
  });

  testWidgets('drives OsmUserLocationLayer and the tiles offline', (
    tester,
  ) async {
    final tiles = OsmFakeTileDownloader.blank();
    await TestMap.pump(
      tester,
      controller: controller,
      layers: [
        OsmTileLayer(
          server: OsmTileServer.openStreetMap(userAgent: 'test'),
          downloader: tiles,
          diskCache: const OsmTileNoDiskCache(),
          memoryCache: OsmTileMemoryCache(),
        ),
        const OsmUserLocationLayer(
          follow: OsmUserLocationFollow.always,
          moveDuration: Duration.zero,
        ),
      ],
    );
    await tester.pumpAndSettle();
    expect(controller.center.latitude, closeTo(TestMap.madrid.latitude, 1e-9));
    expect(gps.isWatching, isTrue);
    expect(tiles.requested, isNotEmpty);

    gps.moveTo(const GeoLatLng(41.39, 2.17));
    await tester.pumpAndSettle();
    expect(controller.center.latitude, closeTo(41.39, 1e-9));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('a failing downloader reports no connection', (tester) async {
    await TestMap.pump(
      tester,
      controller: controller,
      layers: [
        OsmTileLayer(
          server: OsmTileServer.openStreetMap(userAgent: 'test'),
          downloader: OsmFakeTileDownloader.failing(
            const OsmTileDownloadException('offline', isNetworkFailure: true),
          ),
          diskCache: const OsmTileNoDiskCache(),
          memoryCache: OsmTileMemoryCache(),
        ),
      ],
    );
    await tester.pump();
    await tester.pump();
    expect(controller.issues.value, contains(isA<OsmMapTilesUnavailable>()));
    await tester.pumpWidget(const SizedBox());
  });

  test('moveTo right after listen is delivered; not while denied', () async {
    final received = <GpsPositionResult>[];
    final sub = gps.positionUpdates(const GpsSettings()).listen(received.add);
    gps.moveTo(const GeoLatLng(41, 2));
    await Future<void>.delayed(Duration.zero);
    expect(received, hasLength(2)); // Current position, then the move.
    gps.permission = const GpsPermissionDenied();
    gps.moveTo(const GeoLatLng(42, 3));
    await Future<void>.delayed(Duration.zero);
    expect(received, hasLength(2));
    expect(gps.position!.coordinate.latitude, 42);
    await sub.cancel();
  });
}
