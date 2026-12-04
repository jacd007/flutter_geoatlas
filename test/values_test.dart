import 'dart:ui';

import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_test/flutter_test.dart';

/// Value semantics (==, hashCode, toString) of the public data types.
void main() {
  void expectValue(Object a, Object sameAsA, Object different) {
    expect(a, sameAsA);
    expect(a.hashCode, sameAsA.hashCode);
    expect(a, isNot(different));
    expect(a.toString(), isNotEmpty);
  }

  final position = GpsPosition(
    coordinate: const GeoLatLng(1, 2),
    accuracyMeters: 3,
    timestamp: DateTime.utc(2026),
    headingDegrees: 90,
    speedMetersPerSecond: 1,
  );

  test('GPS results and statuses', () {
    expectValue(
      GpsPositionFound(position),
      GpsPositionFound(position),
      const GpsPositionTimeout(),
    );
    expectValue(
      const GpsPositionPermissionDenied(GpsPermissionDenied()),
      const GpsPositionPermissionDenied(GpsPermissionDenied()),
      const GpsPositionPermissionDenied(GpsPermissionDeniedForever()),
    );
    expectValue(
      const GpsPositionUnavailable('a'),
      const GpsPositionUnavailable('a'),
      const GpsPositionUnavailable('b'),
    );
    expectValue(
      const GpsPositionServiceDisabled(),
      const GpsPositionServiceDisabled(),
      const GpsPositionTimeout(),
    );
    expectValue(
      const GpsPositionTimeout(),
      const GpsPositionTimeout(),
      const GpsPositionServiceDisabled(),
    );
    const statuses = <GpsPermissionStatus>[
      GpsPermissionGranted(),
      GpsPermissionGrantedApproximate(),
      GpsPermissionDenied(),
      GpsPermissionDeniedForever(),
      GpsServiceDisabled(),
    ];
    for (var i = 0; i < statuses.length; i++) {
      expectValue(
        statuses[i],
        statuses[i],
        statuses[(i + 1) % statuses.length],
      );
    }
  });

  test('GpsPosition, GpsHeading and GpsSettings', () {
    expectValue(
      position,
      GpsPosition(
        coordinate: const GeoLatLng(1, 2),
        accuracyMeters: 3,
        timestamp: DateTime.utc(2026),
        headingDegrees: 90,
        speedMetersPerSecond: 1,
      ),
      GpsPosition(
        coordinate: const GeoLatLng(1, 2),
        accuracyMeters: 4,
        timestamp: DateTime.utc(2026),
      ),
    );
    expect(position.latitude, 1);
    expect(position.longitude, 2);
    expectValue(
      const GpsHeading(degrees: 10, isTrueNorth: true),
      const GpsHeading(degrees: 10, isTrueNorth: true),
      const GpsHeading(degrees: 10),
    );
    expect(const GpsHeading(degrees: 10).toString(), contains('magnetic'));
    expectValue(
      const GpsSettings(distanceFilterMeters: 5),
      const GpsSettings(distanceFilterMeters: 5),
      const GpsSettings(),
    );
  });

  test('map values', () {
    const camera = OsmMapCamera(center: GeoLatLng(1, 2), zoom: 3);
    expectValue(
      camera,
      const OsmMapCamera(center: GeoLatLng(1, 2), zoom: 3),
      camera.copyWith(zoom: 4),
    );
    expectValue(
      const OsmMapOptions(maxZoom: 15),
      const OsmMapOptions(maxZoom: 15),
      const OsmMapOptions(),
    );
    expectValue(
      const GeoLatLngBounds(south: 0, west: 0, north: 1, east: 1),
      const GeoLatLngBounds(south: 0, west: 0, north: 1, east: 1),
      const GeoLatLngBounds(south: 0, west: 0, north: 2, east: 1),
    );
    expectValue(
      const OsmUserLocationStyle(dotRadius: 10),
      const OsmUserLocationStyle(dotRadius: 10),
      const OsmUserLocationStyle(),
    );
    const style = OsmUserLocationStyle(dotColor: Color(0xFF00FF00));
    expect(style.effectiveHeadingColor, const Color(0xFF00FF00));
    expect(style.effectiveAccuracyFillColor.a, closeTo(0.15, 0.01));
    expect(style.effectiveAccuracyBorderColor.a, closeTo(0.35, 0.01));
  });

  test('map issues and events', () {
    expectValue(
      const OsmMapNoLocationPermission(GpsPermissionDenied()),
      const OsmMapNoLocationPermission(GpsPermissionDenied()),
      const OsmMapNoLocationPermission(GpsPermissionDeniedForever()),
    );
    expect(
      const OsmMapNoLocationPermission(GpsPermissionDeniedForever())
          .needsSettings,
      isTrue,
    );
    expectValue(
      const OsmMapLocationDisabled(),
      const OsmMapLocationDisabled(),
      const OsmMapTilesUnavailable(),
    );
    expectValue(
      const OsmMapTilesUnavailable(),
      const OsmMapTilesUnavailable(),
      const OsmMapLocationDisabled(),
    );
    const camera = OsmMapCamera(center: GeoLatLng(0, 0));
    final events = <OsmMapEvent>[
      const OsmMapTapEvent(
        position: GeoLatLng(0, 0),
        screenPosition: Offset.zero,
      ),
      const OsmMapLongPressEvent(
        position: GeoLatLng(0, 0),
        screenPosition: Offset.zero,
      ),
      const OsmMapMoveStartEvent(camera: camera, source: OsmMapMoveSource.code),
      const OsmMapMoveEvent(camera: camera, source: OsmMapMoveSource.code),
      const OsmMapMoveEndEvent(camera: camera, source: OsmMapMoveSource.code),
    ];
    for (final event in events) {
      expect(event.toString(), isNot(contains('GeoLatLng')));
    }
  });

  test('tiles values', () {
    final server = OsmTileServer.openStreetMap(userAgent: 'test');
    expectValue(
      server,
      OsmTileServer.openStreetMap(userAgent: 'test'),
      OsmTileServer.openStreetMap(userAgent: 'other'),
    );
    expect(
      OsmTileUrlTemplate.parse('https://t.example.com/{z}/{x}/{y}.png')
          .toString(),
      'https://t.example.com/{z}/{x}/{y}.png',
    );
    expect(const OsmTileLoading(), const OsmTileLoading());
    expect(const OsmTileLoaded().hashCode, const OsmTileLoaded().hashCode);
    expect(
      const OsmTileDownloadException('x', statusCode: 500).toString(),
      contains('500'),
    );
    expect(const OsmTileDownloadException('x').toString(), contains('x'));
  });

  test('OsmMarker.copyWith keeps unchanged fields', () {
    const marker = OsmMarker(position: GeoLatLng(1, 1), id: 'a', data: 7);
    final moved = marker.copyWith(position: const GeoLatLng(2, 2));
    expect(moved.position, const GeoLatLng(2, 2));
    expect(moved.id, 'a');
    expect(moved.data, 7);
    expect(moved.anchor, marker.anchor);
  });
}
