// Every ```dart block of README.md is copied from this file, and
// test/readme_examples_test.dart checks that each one still appears here. The
// analyzer compiles this file, so the README cannot drift from the API.
// ignore_for_file: avoid_print, unused_local_variable

import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:material_ui/material_ui.dart';

import 'shop.dart';

/// README code samples, grouped as static methods so they compile.
abstract final class ReadmeExamples {
  /// Quick start.
  static Widget quickStart() =>
      // readme:quick-start
      Scaffold(body: OsmMap.simple(followUser: true));
  // readme:end

  /// A complete map.
  static Widget fullMap(OsmMapController controller, List<GeoLatLng> route) =>
      // readme:full-map
      OsmMap(
        controller: controller,
        options: const OsmMapOptions(
          initialCamera: OsmMapCamera(
            center: GeoLatLng(40.4168, -3.7038),
            zoom: 14,
          ),
          maxZoom: 19,
        ),
        onEvent: (event) {
          if (event case OsmMapLongPressEvent(:final position)) {
            print('Long press at $position');
          }
        },
        layers: [
          OsmTileLayer(server: OsmTileServer.openStreetMap()),
          OsmPolylineLayer(polylines: [OsmPolyline(points: route, width: 5)]),
          const OsmMarkerLayer(
            markers: [OsmMarker(position: GeoLatLng(40.4169, -3.7035))],
          ),
          const OsmUserLocationLayer(follow: OsmUserLocationFollow.always),
          const OsmZoomButtons(),
          const OsmLocateButton(),
          const OsmMapStatusBanner(),
        ],
      );
  // readme:end

  /// Markers with a builder.
  static Widget markers(List<Shop> shops) =>
      // readme:markers
      OsmMarkerLayer(
        markers: [
          for (final shop in shops)
            OsmMarker(
              position: shop.position,
              id: shop.id,
              data: shop,
              size: const Size(44, 44),
            ),
        ],
        // One look for every marker without its own builder or child.
        markerBuilder: (context, marker) {
          final shop = marker.data! as Shop;
          return Icon(
            Icons.store,
            color: shop.isOpen ? Colors.green : Colors.grey,
          );
        },
        onMarkerTap: (marker) => print('Tapped ${marker.id}'),
      );
  // readme:end

  /// One marker with its own builder.
  static OsmMarker singleMarker() =>
      // readme:single-marker
      OsmMarker(
        position: const GeoLatLng(40.4153, -3.6844),
        anchor: Alignment.center, // A dot, not a pin.
        builder: (context, marker) => const CircleAvatar(child: Text('JC')),
        onTap: () => print('Hello!'),
      );
  // readme:end

  /// Shapes.
  static List<Widget> shapes(List<GeoLatLng> route, List<GeoLatLng> park) => [
    // readme:shapes
    OsmPolylineLayer(
      polylines: [
        OsmPolyline(
          points: route,
          color: Colors.blue,
          width: 5,
          borderColor: Colors.white,
          borderWidth: 2,
          dashPattern: const [12, 6],
        ),
      ],
      onTap: (polyline, position) => print('Route tapped'),
    ),
    OsmPolygonLayer(
      polygons: [
        OsmPolygon(
          points: park,
          fillColor: Colors.green.withValues(alpha: 0.3),
          borderColor: Colors.green,
        ),
      ],
    ),
    // readme:end
  ];

  /// The user position.
  static Widget userLocation() =>
      // readme:user-location
      OsmUserLocationLayer(
        follow: OsmUserLocationFollow.always, // Until the user pans or zooms.
        followZoom: 17,
        settings: const GpsSettings(
          accuracy: GpsAccuracy.best,
          distanceFilterMeters: 3,
        ),
        style: const OsmUserLocationStyle(
          dotColor: Colors.deepPurple,
          headingSectorRadius: 70,
        ),
        // Optional: your own widget instead of the dot.
        markerBuilder: (context, position) => const Icon(Icons.navigation),
        onResult: (result) => print(result),
      );
  // readme:end

  /// Moving the camera.
  static Future<void> controller(OsmMapController controller) async {
    // readme:controller
    await controller.animateTo(
      center: const GeoLatLng(48.8566, 2.3522),
      zoom: 13,
    );
    controller.moveTo(zoom: 15); // Instant.
    await controller.zoomIn();
    await controller.fitBounds(
      GeoLatLngBounds.fromPoints(const [
        GeoLatLng(40.4168, -3.7038),
        GeoLatLng(41.3874, 2.1686),
      ]),
    );
    print(controller.visibleBounds);

    controller.events.listen((event) {
      if (event case OsmMapMoveEndEvent(:final camera, :final source)) {
        print('Stopped at zoom ${camera.zoom} after a ${source.name} move');
      }
    });
    // readme:end
  }

  /// Rotating the map.
  static List<Widget> rotation(OsmMapController controller) {
    // readme:rotation
    // Two-finger twist and trackpad rotation are on by default.
    const options = OsmMapOptions(
      initialCamera: OsmMapCamera(
        center: GeoLatLng(40.4168, -3.7038),
        zoom: 15,
        rotation: 30, // Degrees clockwise; 0 is north up.
      ),
      rotationThreshold: 15, // Twist needed before the map turns.
      // enableRotation: false, // Turn the gesture off.
    );

    // In heading mode the next heading overrides these: call resetNorth()
    // or set controller.isFollowingHeading.value = false first.
    controller.moveTo(rotation: 90); // North on the right.
    unawaited(controller.animateTo(rotation: 0)); // The short way round.
    unawaited(controller.resetNorth()); // Same, and stops heading mode.
    print(controller.rotation);

    // Navigation style: the direction the user faces points up. The
    // locate button switches between following and following with
    // heading; the compass appears while the map is rotated.
    final layers = [
      const OsmUserLocationLayer(
        follow: OsmUserLocationFollow.alwaysWithHeading,
      ),
      const OsmLocateButton(headingMode: true),
      const OsmCompassButton(),
    ];
    // readme:end
    return [OsmMap(options: options, controller: controller, layers: layers)];
  }

  /// GPS without a map.
  static Future<void> gps() async {
    // readme:gps
    switch (await GpsPermission.ensureGranted()) {
      case GpsPermissionGranted() || GpsPermissionGrantedApproximate():
        print('Location allowed');
      case GpsPermissionDenied():
        print('Explain why you need it, then ask again');
      case GpsPermissionDeniedForever():
        await GpsPermission.openAppSettings();
      case GpsServiceDisabled():
        await GpsPermission.openLocationSettings();
    }

    switch (await GpsLocator.instance.getCurrentPosition()) {
      case GpsPositionFound(:final position):
        print(
          '${position.latitude}, ${position.longitude} '
          '±${position.accuracyMeters} m',
        );
      case GpsPositionPermissionDenied(:final status):
        print('No permission: $status');
      case GpsPositionServiceDisabled():
        print('Location is off');
      case GpsPositionTimeout() || GpsPositionUnavailable():
        print('No fix, try again outdoors');
    }

    final subscription = GpsLocator.instance
        .watchPosition(
          settings: const GpsSettings(
            accuracy: GpsAccuracy.high,
            distanceFilterMeters: 10,
            interval: Duration(seconds: 2),
          ),
        )
        .listen((result) {
          if (result case GpsPositionFound(:final position)) {
            print(position.speedMetersPerSecond);
          }
        });
    // Cancel to stop the GPS hardware.
    await subscription.cancel();
    // readme:end
  }

  /// Compass.
  static Future<void> compass() async {
    // readme:compass
    if (await GpsCompass.isAvailable()) {
      GpsCompass.watchHeading().listen(
        (heading) => print('Facing ${heading.degrees}°'),
      );
    }
    // readme:end
  }

  /// Geographic calculations.
  static void geodesy() {
    // readme:geodesy
    const madrid = GeoLatLng(40.4168, -3.7038);
    const paris = GeoLatLng(48.8566, 2.3522);

    final meters = GeoCalculator.distanceBetween(madrid, paris); // Vincenty
    final km = GeoCalculator.distanceBetween(
      madrid,
      paris,
      unit: GeoDistanceUnit.kilometers,
    );
    final bearing = GeoCalculator.initialBearing(madrid, paris); // Degrees
    final halfway = GeoCalculator.midpoint(madrid, paris);
    final ahead = GeoCalculator.destination(madrid, 5000, 45); // 5 km NE

    final bounds = GeoLatLngBounds.fromPoints(const [madrid, paris]);
    print(bounds.contains(halfway));
    // readme:end
  }

  /// Another tile server.
  static OsmTileServer tileServer() =>
      // readme:tile-server
      OsmTileServer(
        urlTemplate: 'https://{s}.tiles.example.com/{z}/{x}/{y}{r}.png?key=KEY',
        subdomains: const ['a', 'b', 'c'],
        maxZoom: 20,
        retinaSuffix: '@2x',
        attribution: '© Example Maps © OpenStreetMap contributors',
        userAgent: 'com.example.myapp/1.0',
      );
  // readme:end

  /// Simple map options.
  static Widget simpleOptions() =>
      // readme:simple-options
      OsmMap.simple(
        followUser: true,
        followZoom: 17,
        messages: const OsmMapStatusMessages.spanish(),
        layers: const [
          OsmMarkerLayer(markers: [OsmMarker(position: GeoLatLng(40.4, -3.7))]),
        ],
      );
  // readme:end

  /// Cupertino icons on the controls.
  static List<Widget> cupertinoControls() => const [
    // readme:cupertino
    OsmZoomButtons(
      zoomInIcon: Icon(CupertinoIcons.plus),
      zoomOutIcon: Icon(CupertinoIcons.minus),
    ),
    OsmLocateButton(
      icon: Icon(CupertinoIcons.location),
      followingIcon: Icon(CupertinoIcons.location_fill),
    ),
    // readme:end
  ];
}
