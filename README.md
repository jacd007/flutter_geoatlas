# flutter_geoatlas

OpenStreetMap maps and device GPS for Flutter in one package, with **zero
third-party dependencies**: only the Flutter SDK and the package's own
Kotlin and Swift code.

```dart
Scaffold(body: OsmMap.simple(followUser: true));
```

That line shows an interactive OpenStreetMap map that asks for location
permission, centers on the user, follows them, and has zoom buttons, a
"my location" button and a banner for permission or connection problems.

## Features

- **Map**: OpenStreetMap (or any slippy-map) raster tiles; drag, fling,
  pinch, double tap, mouse wheel, trackpad and keyboard.
- **Layers**: markers built from any widget (`markerBuilder`), polylines
  (borders, dashes), polygons (holes), all tappable.
- **User location**: blue dot, accuracy circle at real scale, heading
  sector driven by the compass, smooth motion, follow mode.
- **GPS**: permissions, one-shot position, streams with distance and time
  filters, compass. Results are sealed classes: no exceptions to catch.
- **Geodesy**: Vincenty and Haversine distances, bearings, destinations,
  midpoints, bounds, Web Mercator and tile math.
- **Fast**: moving the map only repaints; tiles are cached in memory and
  on disk; off-screen work is skipped.
- **Safe**: validated tile URLs, TLS always on, size and time limits on
  downloads, validated native data, no coordinates in logs.

## Platform support

| | Android | iOS | macOS | Web | Windows / Linux |
|---|---|---|---|---|---|
| Map and tiles | ✅ | ✅ | ✅ | ✅ | planned (0.2.0) |
| GPS | ✅ | ✅ | ✅ | ✅ (HTTPS) | planned (0.2.0) |
| Compass | ✅ | ✅ | — | ✅ (mobile browsers) | — |
| Disk tile cache | ✅ | ✅ | ✅ | browser cache | — |

Minimums: Android 7.0 (API 24), iOS 15, macOS 12, Flutter 3.47.

## Contents

- [Installation](#installation)
- [Platform setup](#platform-setup)
- [Quick start](#quick-start)
- [Building your own map](#building-your-own-map)
- [Markers](#markers)
- [Routes and areas](#routes-and-areas)
- [User location](#user-location)
- [Controls and overlays](#controls-and-overlays)
- [Camera and events](#camera-and-events)
- [GPS without a map](#gps-without-a-map)
- [Geographic calculations](#geographic-calculations)
- [Tile servers and the OpenStreetMap policy](#tile-servers-and-the-openstreetmap-policy)
- [Privacy](#privacy)
- [Testing your app](#testing-your-app)
- [Migrating from flutter_map, latlong2 and geolocator](#migrating-from-flutter_map-latlong2-and-geolocator)
- [Limitations and roadmap](#limitations-and-roadmap)

## Installation

```yaml
dependencies:
  flutter_geoatlas: ^0.1.0
```

The map controls use Material icons, which ship with Flutter. Keep
`uses-material-design: true` in your app's `pubspec.yaml` (new projects
already have it).

## Platform setup

### Android

Nothing to add: the package's manifest already declares `INTERNET`,
`ACCESS_FINE_LOCATION` and `ACCESS_COARSE_LOCATION`, merged into your app.

If your app only needs approximate location (or no location at all),
remove the permissions you do not want in `android/app/src/main/AndroidManifest.xml`:

```xml
<manifest xmlns:android="http://schemas.android.com/apk/res/android"
    xmlns:tools="http://schemas.android.com/tools">
    <uses-permission
        android:name="android.permission.ACCESS_FINE_LOCATION"
        tools:node="remove" />
</manifest>
```

Google Play asks apps that declare location permissions to explain their
use in the Play Console.

### iOS

Add the reason shown in the permission dialog to `ios/Runner/Info.plist`.
Without it iOS never shows the dialog (the package then throws a
`StateError` that tells you so):

```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>Shows your position on the map.</string>
```

### macOS

`macos/Runner/Info.plist`:

```xml
<key>NSLocationUsageDescription</key>
<string>Shows your position on the map.</string>
<key>NSLocationWhenInUseUsageDescription</key>
<string>Shows your position on the map.</string>
```

Both `macos/Runner/DebugProfile.entitlements` and `Release.entitlements`
need network access for the tiles and, for the GPS, location access:

```xml
<key>com.apple.security.network.client</key>
<true/>
<key>com.apple.security.personal-information.location</key>
<true/>
```

### Web

- Browsers only give the location to pages served over **HTTPS** (or
  `localhost`).
- Safari on iOS only gives compass readings after
  `GpsCompass.requestPermission()` is called from a user gesture, such as a
  button tap.
- Tile servers must allow cross-origin requests (CORS);
  `tile.openstreetmap.org` does.

## Quick start

```dart
Scaffold(body: OsmMap.simple(followUser: true));
```

`OsmMap.simple` accepts a few options, and extra layers that are drawn
between the tiles and the user position:

```dart
OsmMap.simple(
  followUser: true,
  followZoom: 17,
  messages: const OsmMapStatusMessages.spanish(),
  layers: const [
    OsmMarkerLayer(markers: [OsmMarker(position: GeoLatLng(40.4, -3.7))]),
  ],
);
```

## Building your own map

`OsmMap` draws its `layers` bottom to top. Combine the ones you need:

```dart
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
    const OsmUserLocationLayer(follow: OsmUserLocationFollow.once),
    const OsmZoomButtons(),
    const OsmLocateButton(),
    const OsmMapStatusBanner(),
  ],
);
```

## Markers

Markers are widgets pinned to a coordinate. Give them a look in one place
with `markerBuilder`, or per marker with `builder` or `child`:

```dart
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
```

```dart
OsmMarker(
  position: const GeoLatLng(40.4153, -3.6844),
  anchor: Alignment.center, // A dot, not a pin.
  builder: (context, marker) => const CircleAvatar(child: Text('JC')),
  onTap: () => print('Hello!'),
);
```

- The widget comes from, in order: the marker's `builder`, its `child`, the
  layer's `markerBuilder`, or a default red pin.
- `anchor` is the point of the widget placed on the coordinate. The default,
  `Alignment.bottomCenter`, suits pins; use `Alignment.center` for dots.
- Only markers near the screen are built, and moving the map does not
  rebuild them.
- Give markers an `id` (unique within the layer) to keep their widget state.

## Routes and areas

```dart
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
```

Do not modify a `points` list after giving it to a layer: projected points
are cached per list. Create a new list instead.

## User location

```dart
OsmUserLocationLayer(
  follow: OsmUserLocationFollow.always, // Until the user drags the map.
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
```

- The heading sector follows the **compass** when the device has one, and
  otherwise the GPS direction of travel (only known while moving).
- With `OsmUserLocationFollow.always` the map follows the user until they
  move it by hand; an `OsmLocateButton` (or
  `controller.isFollowingUser.value = true`) resumes following.
- GPS and compass pause while the app is in the background.
- Permission problems and "location off" are reported to
  `controller.issues`; an `OsmMapStatusBanner` explains them with a button to
  fix them.

## Controls and overlays

`OsmZoomButtons`, `OsmLocateButton` and `OsmMapStatusBanner` use Material
icons and take their colors from your app's `Theme` (dark mode included).
Every icon can be replaced; for Cupertino icons add the `cupertino_icons`
package to your app:

```dart
OsmZoomButtons(
  zoomInIcon: Icon(CupertinoIcons.plus),
  zoomOutIcon: Icon(CupertinoIcons.minus),
),
OsmLocateButton(
  icon: Icon(CupertinoIcons.location),
  followingIcon: Icon(CupertinoIcons.location_fill),
),
```

Banner texts come in English (`OsmMapStatusMessages()`) and Spanish
(`OsmMapStatusMessages.spanish()`), or pass your own.

Your own controls should implement `OsmMapOverlay`: overlays sit above the
map gestures, so their taps respond at once and never move the map.
`OsmMapScope.of(context)` gives any layer the controller and map size:

```dart
/// A legend in the top-left corner. Implementing OsmMapOverlay puts it
/// above the map gestures: taps on it respond at once and never pan the map.
class MapLegend extends StatelessWidget implements OsmMapOverlay {
  const MapLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final zoom = OsmMapScope.of(context).controller.zoom;
    return Align(
      alignment: Alignment.topLeft,
      child: Card(child: Text('Zoom ${zoom.toStringAsFixed(1)}')),
    );
  }
}
```

## Camera and events

```dart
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
```

Events are a sealed `OsmMapEvent`: `OsmMapTapEvent`,
`OsmMapLongPressEvent`, `OsmMapMoveStartEvent`, `OsmMapMoveEvent` (every
frame) and `OsmMapMoveEndEvent`. Each move says whether it came from a
`gesture`, an `animation` or `code`. Get them from `OsmMap(onEvent: ...)` or
`controller.events`.

## GPS without a map

Every call returns a sealed class, so a `switch` must handle every case and
there are no exceptions to catch:

```dart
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
```

Several `watchPosition` streams can be open at once. They share one
platform stream with the most demanding settings, and each stream only
receives what its own `GpsSettings` ask for.

### Compass

```dart
if (await GpsCompass.isAvailable()) {
  GpsCompass.watchHeading().listen(
    (heading) => print('Facing ${heading.degrees}°'),
  );
}
```

## Geographic calculations

```dart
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
```

`distanceBetween` uses Vincenty's formula on the WGS84 ellipsoid
(sub-millimeter accuracy) and falls back to Haversine for nearly antipodal
points. Bearings, destinations and midpoints use a spherical model (about
0.5 % error).

## Tile servers and the OpenStreetMap policy

`OsmTileServer.openStreetMap()` uses the public OpenStreetMap servers, which
are run by volunteers. Their
[tile usage policy](https://operations.osmfoundation.org/policies/tiles/)
applies to your app. The package already follows it:

- Requests carry a User-Agent built from your app id
  (`com.example.app flutter_geoatlas/0.1.0 ...`).
- The attribution "© OpenStreetMap contributors" is shown. Only hide it
  (`showAttribution: false`) if you show it elsewhere.
- Cache headers are honored, and tiles are cached on disk (100 MB).
- At most 6 downloads at once and 2 rings of preloaded tiles: no bulk
  downloading.

For heavy traffic, use a commercial provider or your own server:

```dart
OsmTileServer(
  urlTemplate: 'https://{s}.tiles.example.com/{z}/{x}/{y}{r}.png?key=KEY',
  subdomains: const ['a', 'b', 'c'],
  maxZoom: 20,
  retinaSuffix: '@2x',
  attribution: '© Example Maps © OpenStreetMap contributors',
  userAgent: 'com.example.myapp/1.0',
);
```

Templates are validated when the server is created. They must use
`https://` and only the placeholders `{z}`, `{x}`, `{y}`, `{s}` and `{r}`,
and tile values can never change the host. Use `allowInsecureHttp: true`
only for a local development server.

## Privacy

- Positions never leave the device through this package, and
  `GpsPosition.toString()` and map events do not print coordinates.
- **Tile requests reveal the area being viewed.** When the map follows the
  user at street level, the tile server (and its CDN) can infer their
  approximate location, together with their IP address and your app id.
  Mention it in your privacy policy, and in the App Store and Google Play
  privacy forms if they apply to you.
- The iOS/macOS privacy manifest (`PrivacyInfo.xcprivacy`) is included.

## Testing your app

Replace `GpsPlatform.instance` to simulate locations without a device:

```dart
/// Pretends the device is in Madrid. Install it in your tests with
/// `GpsPlatform.instance = FakeLocation();`.
class FakeLocation extends GpsPlatform {
  static final GpsPosition madrid = GpsPosition(
    coordinate: const GeoLatLng(40.4168, -3.7038),
    accuracyMeters: 5,
    timestamp: DateTime.utc(2026),
  );

  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<GpsPermissionStatus> checkPermission() async =>
      const GpsPermissionGranted();

  @override
  Future<GpsPermissionStatus> requestPermission() async =>
      const GpsPermissionGranted();

  @override
  Future<GpsPositionResult> getCurrentPosition({
    required GpsAccuracy accuracy,
    required Duration timeout,
  }) async => GpsPositionFound(madrid);

  @override
  Future<GpsPosition?> getLastKnownPosition() async => madrid;

  @override
  Stream<GpsPositionResult> positionUpdates(GpsSettings settings) =>
      Stream.value(GpsPositionFound(madrid));

  @override
  Future<bool> openAppSettings() async => false;

  @override
  Future<bool> openLocationSettings() async => false;
}
```

For tiles, pass `downloader`, `diskCache: const OsmTileNoDiskCache()` and
`memoryCache` to `OsmTileLayer`.

## Migrating from flutter_map, latlong2 and geolocator

Names keep the words you know, with a prefix that says where they belong:
`Geo` (coordinates), `Osm` (map) and `Gps` (location). Both packages can be
imported in the same file while you migrate.

| Before | flutter_geoatlas |
|---|---|
| `LatLng` (latlong2) | `GeoLatLng` |
| `LatLngBounds` | `GeoLatLngBounds` |
| `Distance().as(...)` | `GeoCalculator.distanceBetween(..., unit:)` |
| `FlutterMap(options:, children:)` | `OsmMap(options:, layers:)` |
| `MapOptions(initialCenter:, initialZoom:)` | `OsmMapOptions(initialCamera: OsmMapCamera(center:, zoom:))` |
| `MapController.move(center, zoom)` | `OsmMapController.moveTo(center:, zoom:)` or `animateTo` |
| `MapCamera` | `OsmMapCamera` |
| `TileLayer(urlTemplate:, userAgentPackageName:)` | `OsmTileLayer(server: OsmTileServer(urlTemplate:, userAgent:))` |
| `MarkerLayer` / `Marker(point:, child:)` | `OsmMarkerLayer` / `OsmMarker(position:, child:)` |
| `PolylineLayer` / `Polyline` | `OsmPolylineLayer` / `OsmPolyline` |
| `PolygonLayer` / `Polygon` | `OsmPolygonLayer` / `OsmPolygon` |
| `MapEvent` | `OsmMapEvent` (sealed) |
| `Geolocator.getCurrentPosition()` | `GpsLocator.instance.getCurrentPosition()` |
| `Geolocator.getPositionStream()` | `GpsLocator.instance.watchPosition()` |
| `Geolocator.checkPermission()` / `requestPermission()` | `GpsPermission.check()` / `request()` / `ensureGranted()` |
| `LocationPermission` | `GpsPermissionStatus` (sealed) |
| `LocationSettings` / `LocationAccuracy` | `GpsSettings` / `GpsAccuracy` |
| `Position` | `GpsPosition` |
| `Geolocator.openAppSettings()` | `GpsPermission.openAppSettings()` |
| `flutter_map_location_marker` | `OsmUserLocationLayer` |
| `flutter_compass` | `GpsCompass` |

Differences to keep in mind:

- **Marker anchor**: `OsmMarker.anchor` defaults to `Alignment.bottomCenter`
  (the tip of a pin). Pass `Alignment.center` for markers that were
  centered.
- **No exceptions**: GPS calls return `GpsPositionResult` or
  `GpsPermissionStatus` instead of throwing. Replace `try/catch` with a
  `switch`.
- **Location off** is a status (`GpsServiceDisabled`), not an exception.
- **Heading**: `GpsPosition.headingDegrees` is the direction of travel and
  is `null` when unknown (no `-1` or `0` placeholders). The direction the
  phone faces comes from `GpsCompass`.
- **Permissions on Android** are already in the package manifest.
- **User-Agent**: no `userAgentPackageName` is needed; it is built from your
  app id.

## Limitations and roadmap

- No map rotation yet (planned for 0.1.1).
- Windows and Linux are planned for 0.2.0.
- Raster tiles only (no vector tiles) and no offline region download.
- Desktop computers usually locate through Wi-Fi or IP, so accuracy is
  often hundreds of meters.
- Taps on markers wait for the double-tap timeout (about 300 ms), because a
  double tap on a marker zooms the map. Controls marked as `OsmMapOverlay`
  respond at once.

## License

MIT. Map data © OpenStreetMap contributors, available under the
[Open Database License](https://www.openstreetmap.org/copyright).
