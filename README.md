# flutter_geoatlas

OpenStreetMap maps and device GPS for Flutter in one package, with **zero
third-party dependencies**: only the Flutter SDK and the package's own
Kotlin and Swift code.

```dart
Scaffold(body: OsmMap.simple(followUser: true));
```

That line shows an interactive OpenStreetMap map that asks for location
permission, centers on the user and follows them, with zoom buttons, a
"my location" button and a banner for permission or connection problems.
(`followUser` is `true` by default; it is written out here for clarity.)

<p align="center">
  <img src="https://raw.githubusercontent.com/jacd007/flutter_geoatlas/main/doc/screenshots/showcase.gif" width="260" alt="The example app: dragging and zooming the map, centering on the user and opening the layers page">
  <img src="https://raw.githubusercontent.com/jacd007/flutter_geoatlas/main/doc/screenshots/simple_map.png" width="260" alt="OsmMap.simple centered on the user, with zoom and my-location buttons">
  <img src="https://raw.githubusercontent.com/jacd007/flutter_geoatlas/main/doc/screenshots/layers.png" width="260" alt="Markers, a walking route and a park area drawn over OpenStreetMap tiles">
</p>

The [example app](example/) on an iOS simulator: `OsmMap.simple` following
the user, then markers, a route and an area. Regenerate these images with
`tool/capture_showcase.sh`.

## Features

- **Map**: OpenStreetMap (or any slippy-map) raster tiles; drag, fling,
  pinch, double tap, mouse wheel, trackpad and keyboard.
- **Layers**: markers built from any widget (`markerBuilder`), polylines
  (borders, dashes), polygons (holes), all tappable.
- **Rotation**: two-finger twist and trackpad rotation, a compass button
  that turns the map back north, and a navigation mode where the map turns
  with the user's heading.
- **User location**: blue dot, accuracy circle at real scale, heading
  sector driven by the compass, smooth motion, follow mode.
- **GPS**: permissions, one-shot position, streams with distance and time
  filters, compass. Positions and permission statuses are sealed classes:
  a `switch` handles every outcome.
- **Geodesy**: Vincenty and Haversine distances, bearings, destinations,
  midpoints, bounds, Web Mercator and tile math.
- **Fast**: moving the map only repaints; tiles are cached in memory and
  on disk; off-screen work is skipped.
- **Safe**: validated tile URLs, HTTPS required (plain HTTP only when you
  opt in), TLS certificates always validated, size and time limits on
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
- [Rotation](#rotation)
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
  flutter_geoatlas: ^0.1.1
```

The package does not use Material or Cupertino: the map controls draw
their own icons, so it works the same in Material, Cupertino or plain
widget apps.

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

- `followUser` (default `true`): center on the user at `followZoom`
  (default 16) and keep following them. The "my location" button is shown
  only in this mode.
- `followHeading` (default `false`): also turn the map so the direction
  the user faces points up; the "my location" button then switches this
  mode on and off.
- `showUserLocation` (default `true`): show the user position without
  following. It only matters with `followUser: false`.
- `showCompass` (default `true`): a compass above the other buttons while
  the map is rotated; tapping it turns the map back north.
- `showZoomButtons` and `showStatusBanner` (default `true`), `tileServer`
  (default OpenStreetMap) and `messages` (banner texts).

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
    const OsmUserLocationLayer(follow: OsmUserLocationFollow.always),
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
```

- The heading sector follows the **compass** when the device has one, and
  otherwise the GPS direction of travel (only known while moving).
- With `OsmUserLocationFollow.always` (or `alwaysWithHeading`, see
  [Rotation](#rotation)) the map follows the user until they move it
  themselves (drag, pinch, twist, double tap, mouse wheel or keyboard); the
  zoom buttons do not stop it. An `OsmLocateButton` centers
  the map at once and resumes following. Setting
  `controller.isFollowingUser.value = true` resumes it from the next
  position update.
- The layer pauses GPS and compass while the app is in the background.
  Streams you open yourself with `GpsLocator.watchPosition` keep running
  until you cancel them.
- Permission problems and "location off" are reported to
  `controller.issues`; an `OsmMapStatusBanner` explains them with a button to
  fix them. On the web the button cannot open the browser settings; users
  change the permission in the site settings.

## Controls and overlays

`OsmZoomButtons`, `OsmLocateButton` and `OsmCompassButton` draw their own
icons (`OsmIcon`) and follow the system light or dark mode
(`OsmControlColors`). To match your app, pass `iconColor` and
`backgroundColor` to `OsmZoomButtons`, `iconColor` to `OsmCompassButton`,
or `followingColor` to `OsmLocateButton`; for full control, change
`OsmControlColors` or build your own button with `OsmMapButton`.
Every icon can be replaced by any widget, such as an `Icon` from
`material_ui` or `cupertino_ui` (Cupertino icons also need the
`cupertino_icons` package):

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

`OsmMapStatusBanner` is a fixed dark card; use its `builder` for your own
look. Its texts come in English (`OsmMapStatusMessages()`) and Spanish
(`OsmMapStatusMessages.spanish()`), or pass your own.

The "my location" icon shows the following state while
`controller.isFollowingUser` is `true`. That flag starts as `true` and
gestures clear it, so use the button with `OsmUserLocationFollow.always`
or `alwaysWithHeading`.

Your own controls should implement `OsmMapOverlay`: overlays sit above the
map gestures, so their taps respond at once and never move the map.
`OsmMapScope.of(context)` gives any layer the controller and map size.
The scope does not rebuild on camera moves; listen to the controller when
you need them:

```dart
/// A legend in the top-left corner. Implementing OsmMapOverlay puts it
/// above the map gestures: taps on it respond at once and never pan the map.
class MapLegend extends StatelessWidget implements OsmMapOverlay {
  /// Creates the legend.
  const MapLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = OsmMapScope.of(context).controller;
    return Align(
      alignment: Alignment.topLeft,
      // The scope does not rebuild on camera moves: listen to the controller.
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) =>
            Card(child: Text('Zoom ${controller.zoom.toStringAsFixed(1)}')),
      ),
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
`controller.events`. In heading mode every heading update turns the map
with a `code` move, so expect a steady flow of move events.

## Rotation

```dart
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
```

- `rotation` is in degrees **clockwise**: at 90 north points right. To put
  a compass heading at the top, use `-heading` (facing east, 90°, needs a
  rotation of -90°, stored as 270). `OsmUserLocationFollow.alwaysWithHeading`
  does this for you.
- Markers, the attribution and the controls stay upright; tiles, routes,
  areas and the heading sector turn with the map. `toScreen`,
  `toCoordinate` and tap events account for the rotation.
- `visibleBounds` is the north-up box around the turned screen, so it is
  larger than the screen while the map is rotated.
- Heading mode stops when the user twists the map, taps the compass or
  `resetNorth` runs. Panning pauses it with the follow; the locate button
  resumes both. `moveTo` and `animateTo` with a rotation do not stop it,
  so the next heading overrides them: call `resetNorth()` or set
  `controller.isFollowingHeading.value = false` first.
- Heading mode needs a heading: a `headingStream`, the compass or, without
  one, the GPS direction of travel, which is only known while moving.
  Without any of them (for example on desktop browsers) the map keeps its
  last rotation.

## GPS without a map

Positions and permission statuses are sealed classes, so a `switch`
handles every outcome without `try`/`catch`. Only setup mistakes throw: a
missing `Info.plist` key raises a `StateError` that says which one.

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
points. Bearings, destinations and midpoints use a spherical model:
positions and distances are within about 0.5 %.

## Tile servers and the OpenStreetMap policy

`OsmTileServer.openStreetMap()` uses the public OpenStreetMap servers, which
are run by volunteers. Their
[tile usage policy](https://operations.osmfoundation.org/policies/tiles/)
applies to your app. The package already follows it:

- Requests carry a User-Agent built from your app id
  (`com.example.app flutter_geoatlas/0.1.1 ...`). On the web the browser
  sets its own User-Agent and sends the page as `Referer`, which the policy
  accepts.
- The attribution "© OpenStreetMap contributors" is shown. Only hide it
  (`showAttribution: false`) if you show it elsewhere.
- Cache headers are honored, and tiles are cached on disk (100 MB); on the
  web the browser's HTTP cache stores them.
- By default 4 downloads at once and 1 ring of preloaded tiles around the
  screen. Even when raised, a layer never exceeds 6 downloads and 2 rings:
  no bulk downloading.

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
  /// The position it reports.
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
`Geo` (coordinates), `Osm` (map) and `Gps` (location). Any of those
packages can be imported alongside flutter_geoatlas while you migrate.

| Before | flutter_geoatlas |
|---|---|
| `LatLng` (latlong2) | `GeoLatLng` |
| `LatLngBounds` | `GeoLatLngBounds` |
| `Distance().as(...)` | `GeoCalculator.distanceBetween(..., unit:)` |
| `FlutterMap(options:, children:)` | `OsmMap(options:, layers:)` |
| `MapOptions(initialCenter:, initialZoom:)` | `OsmMapOptions(initialCamera: OsmMapCamera(center:, zoom:))` |
| `MapController.move(center, zoom)` | `OsmMapController.moveTo(center:, zoom:)` or `animateTo` |
| `MapCamera` | `OsmMapCamera` |
| `MapOptions(initialRotation:)` | `OsmMapCamera(rotation:)` |
| `MapController.rotate(degrees)` | `OsmMapController.moveTo(rotation:)` or `animateTo` |
| `InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate)` | `OsmMapOptions(enableRotation: false)` |
| `TileLayer(urlTemplate:, userAgentPackageName:)` | `OsmTileLayer(server: OsmTileServer(urlTemplate:))` (User-Agent automatic) |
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
- **Rotation**: `rotation` is in degrees clockwise (90 puts north on the
  right). If a migrated map turns the wrong way, negate the value.
- **User-Agent**: no `userAgentPackageName` is needed; it is built from your
  app id. `OsmTileServer(userAgent:)` replaces the whole header, so only use
  it when you need a specific value.

## Limitations and roadmap

- Windows and Linux are planned for 0.2.0.
- Raster tiles only (no vector tiles) and no offline region download.
- Desktop computers usually locate through Wi-Fi or IP, so accuracy is
  often hundreds of meters.
- Taps on the map, markers and shapes wait for the double-tap timeout
  (about 300 ms), because a double tap zooms the map. Controls marked as
  `OsmMapOverlay` respond at once.
- On desktop browsers `GpsCompass.isAvailable()` usually returns `true` (the
  browser supports orientation events) although there is no compass, so no
  heading ever arrives.

## License

MIT. Map data © OpenStreetMap contributors, available under the
[Open Database License](https://www.openstreetmap.org/copyright).
