import 'package:flutter/widgets.dart';
import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_geoatlas/testing.dart';

/// README sample for widget tests (kept here so the analyzer compiles it).
abstract final class TestingExample {
  /// What a test's setUp and body do.
  static Widget mapUnderTest() {
    // readme:testing
    // In setUp: a fake device in Madrid, no channels or permissions.
    final gps = GpsFakePlatform(
      position: const GeoLatLng(40.4168, -3.7038),
      compassAvailable: true, // Needed for emitHeading.
    );
    GpsPlatform.instance = gps;

    // In the test: move the user, or change permission and location.
    gps.moveTo(const GeoLatLng(40.42, -3.70));
    gps.permission = const GpsPermissionDenied();
    gps.serviceEnabled = false;
    gps.emitHeading(90); // Facing east.

    // Tiles without network: a tiny blank image per tile.
    final map = OsmMap(
      layers: [
        OsmTileLayer(
          server: OsmTileServer.openStreetMap(),
          downloader: OsmFakeTileDownloader.blank(),
          diskCache: const OsmTileNoDiskCache(),
          memoryCache: OsmTileMemoryCache(),
        ),
        const OsmUserLocationLayer(follow: OsmUserLocationFollow.always),
      ],
    );
    // readme:end
    return map;
  }
}
