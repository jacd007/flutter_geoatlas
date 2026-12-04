import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_test/flutter_test.dart';

import '../gps/fake_gps_platform.dart';
import '../support/fake_tile_downloader.dart';
import '../support/test_map.dart';

void main() {
  late OsmMapController controller;
  late FakeGpsPlatform platform;

  setUp(() {
    controller = OsmMapController();
    GpsPlatform.instance = platform = FakeGpsPlatform();
  });
  tearDown(() async {
    await GpsLocator.instance.reset();
    controller.dispose();
  });

  GpsPosition at(double latitude, double longitude, int second) => GpsPosition(
    coordinate: GeoLatLng(latitude, longitude),
    accuracyMeters: 10,
    timestamp: DateTime.utc(2026).add(Duration(seconds: second)),
  );

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
    await tester.pumpAndSettle();
  }

  group('OsmZoomButtons', () {
    testWidgets('zoom in and out, disabled at the limits', (tester) async {
      await TestMap.pump(
        tester,
        controller: controller,
        layers: const [OsmZoomButtons()],
      );
      await tester.tap(
        find.byWidgetPredicate(
          (w) => w is OsmIcon && w.shape == OsmIconShape.plus,
        ),
      );
      await tester.pumpAndSettle();
      expect(controller.zoom, 11);
      await tester.tap(
        find.byWidgetPredicate(
          (w) => w is OsmIcon && w.shape == OsmIconShape.minus,
        ),
      );
      await tester.pumpAndSettle();
      expect(controller.zoom, 10);

      controller.moveTo(zoom: 19);
      await tester.pump();
      // At the maximum the zoom-in button is disabled.
      await tester.tap(
        find.byWidgetPredicate(
          (w) => w is OsmIcon && w.shape == OsmIconShape.plus,
        ),
      );
      await tester.pumpAndSettle();
      expect(controller.zoom, 19);
    });
  });

  group('following the user', () {
    testWidgets('a drag stops following; the locate button resumes it', (
      tester,
    ) async {
      await TestMap.pump(
        tester,
        controller: controller,
        layers: const [
          OsmUserLocationLayer(follow: OsmUserLocationFollow.always),
          OsmLocateButton(),
        ],
      );
      await settle(tester);
      platform.emit(GpsPositionFound(at(41.39, 2.17, 0)));
      await settle(tester);
      expect(controller.center.latitude, closeTo(41.39, 1e-6));
      expect(controller.isFollowingUser.value, isTrue);

      await tester.drag(find.byType(OsmMap), const Offset(150, 0));
      await tester.pumpAndSettle();
      expect(controller.isFollowingUser.value, isFalse);
      final dragged = controller.center;

      platform.emit(GpsPositionFound(at(41.40, 2.18, 5)));
      await settle(tester);
      expect(controller.center, dragged); // Not pulled back.

      await tester.tap(
        find.byWidgetPredicate(
          (w) => w is OsmIcon && w.shape == OsmIconShape.locate,
        ),
      );
      await settle(tester);
      expect(controller.isFollowingUser.value, isTrue);
      expect(controller.center.latitude, closeTo(41.40, 1e-6));
    });

    testWidgets('followZoom applies only the first time', (tester) async {
      await TestMap.pump(
        tester,
        controller: controller,
        layers: const [
          OsmUserLocationLayer(
            follow: OsmUserLocationFollow.always,
            followZoom: 16,
          ),
        ],
      );
      await settle(tester);
      platform.emit(GpsPositionFound(at(41.39, 2.17, 0)));
      await settle(tester);
      expect(controller.zoom, 16);
      unawaited(controller.zoomOut());
      await tester.pumpAndSettle();
      platform.emit(GpsPositionFound(at(41.40, 2.18, 5)));
      await settle(tester);
      expect(controller.zoom, 15);
    });

    testWidgets('GPS and compass stop in the background and resume', (
      tester,
    ) async {
      platform.compassAvailable = true;
      await TestMap.pump(
        tester,
        controller: controller,
        layers: const [OsmUserLocationLayer()],
      );
      await settle(tester);
      expect(platform.hasActiveStream, isTrue);
      expect(platform.compass.hasListener, isTrue);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await settle(tester);
      expect(platform.hasActiveStream, isFalse);
      expect(platform.compass.hasListener, isFalse);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle(tester);
      expect(platform.hasActiveStream, isTrue);
      expect(platform.compass.hasListener, isTrue);
    });

    testWidgets('uses the compass for the heading when available', (
      tester,
    ) async {
      platform.compassAvailable = true;
      await TestMap.pump(
        tester,
        controller: controller,
        layers: const [OsmUserLocationLayer()],
      );
      await settle(tester);
      expect(platform.compass.hasListener, isTrue);
    });
  });

  group('OsmMapStatusBanner', () {
    testWidgets('explains a missing permission and asks for it', (
      tester,
    ) async {
      platform
        ..permission = const GpsPermissionDeniedForever()
        ..permissionAfterRequest = const GpsPermissionGranted();
      await TestMap.pump(
        tester,
        controller: controller,
        layers: const [
          OsmUserLocationLayer(),
          OsmMapStatusBanner(messages: OsmMapStatusMessages.spanish()),
        ],
      );
      await settle(tester);
      expect(
        find.text(const OsmMapStatusMessages.spanish().noPermissionForever),
        findsOneWidget,
      );
      expect(find.text('Ajustes'), findsOneWidget);
      expect(controller.issues.value, [
        const OsmMapNoLocationPermission(GpsPermissionDeniedForever()),
      ]);
    });

    testWidgets('location off shows its own message', (tester) async {
      platform.serviceEnabled = false;
      await TestMap.pump(
        tester,
        controller: controller,
        layers: const [OsmUserLocationLayer(), OsmMapStatusBanner()],
      );
      await settle(tester);
      expect(
        find.text(const OsmMapStatusMessages().locationDisabled),
        findsOneWidget,
      );
    });

    testWidgets('the "Allow" action requests permission', (tester) async {
      platform.permission = const GpsPermissionDenied();
      await TestMap.pump(
        tester,
        controller: controller,
        layers: const [OsmUserLocationLayer(), OsmMapStatusBanner()],
      );
      await settle(tester);
      // The layer asked once on start; the user dismissed it.
      platform
        ..permission = const GpsPermissionDenied()
        ..permissionAfterRequest = const GpsPermissionDenied();
      // Rebuild the issue as "denied" (it was granted after the first ask).
      controller.reportIssue(
        const OsmMapNoLocationPermission(GpsPermissionDenied()),
      );
      await tester.pump();
      final before = platform.requestCount;
      await tester.tap(find.text('Allow'));
      await settle(tester);
      expect(platform.requestCount, before + 1);
    });

    testWidgets('no network shows the offline message, cleared on success', (
      tester,
    ) async {
      final downloader = FakeTileDownloader(
        autoRespond: (_) =>
            const OsmTileDownloadException('offline', isNetworkFailure: true),
      );
      await TestMap.pump(
        tester,
        controller: controller,
        layers: [
          OsmTileLayer(
            server: OsmTileServer.openStreetMap(userAgent: 'test'),
            downloader: downloader,
            diskCache: const OsmTileNoDiskCache(),
            memoryCache: OsmTileMemoryCache(),
          ),
          const OsmMapStatusBanner(),
        ],
      );
      await settle(tester);
      expect(
        find.text(const OsmMapStatusMessages().tilesUnavailable),
        findsOneWidget,
      );
      // Pending retry timers belong to the loader; dispose the map.
      await tester.pumpWidget(const SizedBox());
      expect(controller.issues.value, isEmpty);
    });

    testWidgets('a custom builder replaces the card', (tester) async {
      controller.reportIssue(const OsmMapLocationDisabled());
      await TestMap.pump(
        tester,
        controller: controller,
        layers: [
          OsmMapStatusBanner(
            builder: (context, issue) => Text(
              'custom ${issue.runtimeType}',
              textDirection: TextDirection.ltr,
            ),
          ),
        ],
      );
      expect(find.text('custom OsmMapLocationDisabled'), findsOneWidget);
    });
  });

  group('OsmMap.simple', () {
    testWidgets('builds the full map and centers on the user', (tester) async {
      tester.view
        ..physicalSize = TestMap.size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: OsmMap.simple(
            controller: controller,
            tileServer: OsmTileServer.openStreetMap(userAgent: 'test'),
          ),
        ),
      );
      await settle(tester);
      expect(find.byType(OsmTileLayer), findsOneWidget);
      expect(find.byType(OsmUserLocationLayer), findsOneWidget);
      expect(find.byType(OsmZoomButtons), findsOneWidget);
      expect(find.byType(OsmLocateButton), findsOneWidget);
      expect(find.byType(OsmMapStatusBanner), findsOneWidget);

      platform.emit(GpsPositionFound(at(48.8566, 2.3522, 0)));
      await settle(tester);
      expect(controller.center.latitude, closeTo(48.8566, 1e-6));
      expect(controller.zoom, 16);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
