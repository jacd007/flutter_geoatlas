# flutter_geoatlas example

Three screens:

- **OsmMap.simple** (home): the one-line map that follows the user.
- **Layers**: tiles, an area, a dashed route, markers with a
  `markerBuilder`, the user position and zoom buttons. Tap shapes and
  markers, or long-press the map.
- **GPS demo**: permission, single position and position stream, without a
  map.

```sh
flutter run
```

Integration tests on a device or simulator (see each file for the setup):

```sh
flutter test integration_test/tiles_test.dart    # real tiles (network)
flutter test integration_test/gps_test.dart      # simulated GPS position
flutter test integration_test/compass_test.dart  # device compass
```
