# flutter_geoatlas example

Three screens:

- **OsmMap.simple** (home): the one-line map that follows the user, with a
  compass that appears when the map is rotated. Tiles you see are kept on
  the device (`OsmOfflineTiles`), so it also works offline.
- **Layers**: tiles, an area, a route, markers with a
  `markerBuilder`, a circle in meters, the user position, zoom buttons and
  a compass. Tap shapes and
  markers, long-press the map, or twist two fingers to rotate it (the
  compass turns it back north).
- **GPS demo**: permission, single position and position stream, without a
  map.

```sh
flutter run
```

The example uses `material_ui` and `cupertino_ui` (Material and Cupertino
live in their own packages since Flutter 3.50). The `flutter_geoatlas`
package itself depends on neither.

The README code samples live in `lib/readme/`: they are compiled with the
example and checked against the README by the package tests.

Integration tests on a device or simulator (see each file for the setup):

```sh
flutter test integration_test/tiles_test.dart    # real tiles (network)
flutter test integration_test/gps_test.dart      # simulated GPS position
flutter test integration_test/compass_test.dart  # device compass
flutter test integration_test/offline_test.dart  # offline store (network)
```

`integration_test/showcase_test.dart` drives the app for the README
screenshots and GIF; run it through `tool/capture_showcase.sh` from the
package root, with an iOS simulator booted.
