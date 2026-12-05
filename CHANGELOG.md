## 0.1.2

Fixes from a bug hunt, offline maps and quality-of-life features.

### Fixes

* Pinching two fingers onto the same point no longer throws.
* Mouse wheel, double tap and pinch at the zoom limits no longer pan the
  map.
* The initial camera is kept within `minZoom`/`maxZoom` and its rotation is
  normalized.
* Changing `OsmMap.options` (for example a lower `maxZoom`) or the map size
  now notifies listeners and sends a `code` move when the camera has to
  move.
* Removing the map during a drag or animation ends the move (`isMoving` no
  longer stays `true`); the end event goes to `OsmMapController.events`,
  not to `OsmMap.onEvent`, which must not run during disposal. With two
  maps sharing a controller, removing a map no longer detaches the
  controller from a map attached after it (`detach` takes the map's
  animator).
* A camera far below the server's `minZoom` no longer loads thousands of
  tiny tiles: below about `minZoom - 1.5` that server shows no tiles
  (`OsmTileCalculator.visibleTiles` returns none,
  `OsmTileCalculator.maxDownscaleLevels`).
* Long dashed polylines at high zoom only dash the visible part (one frame
  could take over a second).
* A one-point polyline, which is not drawn, no longer receives taps.
* GPS stream errors keep their order relative to positions; cancelling the
  stream while an error is decoded no longer throws, and an error that
  cannot be decoded no longer stops later positions.
* The locate button no longer uses the controller after the map closed
  while waiting for a fix.
* A tile that failed permanently (404) is retried after
  `OsmTileLoader.permanentErrorCooldown` on the next camera change, even
  when the visible tiles are the same.
* Docs: a heading update during a follow animation is part of that
  animation move.

### Offline maps

* `OsmOfflineTiles`: `OsmTileLayer(offline: ...)` or
  `OsmMap.simple(offline: ...)` saves the tiles the map downloads in the
  app's private storage, excluded from backups (200 MB by default, least
  recently used deleted first), and shows them without a connection. It
  replaces the layer's regular disk cache.
* `OsmOfflineTiles.downloadRegion` downloads an area for a zoom range with
  progress (`OsmOfflineProgress`), resume and cancel; refused for hosts
  ending in `openstreetmap.org`. Region tiles never expire. `tileCount`,
  `sizeInBytes`, `clear` and `clearViewed`.
* After a failed download, a missing tile is drawn from the nearest saved
  tile up to 4 zoom levels lower (`OsmTileLoader.maxSavedAncestorLevels`).
* Android, iOS and macOS (new native method for the storage folder);
  elsewhere `OsmOfflineTiles.isSupported` is `false`.
* `OsmTileIoDiskCache`: `trims`, `contains`, `sizeInBytes` and
  `writeOrThrow`; `OsmTileLoader.keyFor`.

### New

* `OsmCircleLayer` and `OsmCircle`: circles with a radius in meters,
  tappable.
* `GeoCalculator.containsPoint`, `distanceToPath` and `nearestPointOnPath`;
  `GeoPolylineCodec` decodes and encodes encoded polylines (OSRM, Valhalla,
  GraphHopper, Google).
* `OsmTileLayer`: `colorFilter`, `darkModeFilter`, `opacity` and
  `fadeInDuration`; `OsmTileFilters.dark` and `grayscale`.
* `OsmAttribution` follows the system dark mode; `backgroundColor` and
  `textColor`.
* Controls, the status banner and the attribution keep clear of the notch
  and system bars (`respectSafeArea`, on by default; also on
  `OsmTileLayer` for its attribution).
* Accessibility: `OsmMap.semanticLabel` with zoom by screen-reader gestures
  (when zooming is enabled), `OsmMarker.semanticLabel`, and translatable
  control labels (`OsmZoomButtons.zoomInLabel`/`zoomOutLabel`,
  `OsmLocateButton.semanticLabel`, `OsmCompassButton.semanticLabel`).
* `package:flutter_geoatlas/testing.dart`: `GpsFakePlatform` and
  `OsmFakeTileDownloader` for widget tests.

## 0.1.1

Map rotation.

* `OsmMapCamera.rotation`: degrees clockwise. The controller normalizes it
  to `[0, 360)`; the camera itself keeps the value it is given. `toScreen`,
  `toCoordinate`, `panBy`, `zoomAround`, `visibleBounds` and
  `fitBounds(rotation:)` account for it. New: `rotateAround`, `isNorthUp`,
  `rotatedViewportSize`, `rotationRadians`, `normalizeRotation`,
  `rotateToScreen`, `rotateFromScreen` and `copyWith(rotation:)`. Equality,
  `hashCode` and `toString` include the rotation.
* Two-finger twist and trackpad rotation, on by default.
  `OsmMapOptions.enableRotation` turns them off; `rotationThreshold`
  (10°) keeps a pinch from turning the map by accident.
* `OsmMapController`: `rotation`, `moveTo(rotation:)`,
  `animateTo(rotation:)` (the short way round) and `resetNorth()`.
  `fitBounds` keeps the rotation.
* Tiles, polylines, polygons and the heading sector turn with the map;
  markers, the attribution and the controls stay upright.
* `OsmCompassButton`: shows where north is while the map is rotated and
  turns it back north when tapped (`hideWhenNorthUp: false` keeps it
  always visible).
* Heading mode: `OsmUserLocationFollow.alwaysWithHeading` turns the map so
  the direction the user faces points up.
  `OsmMapController.isFollowingHeading` tells whether it is on;
  `OsmLocateButton(headingMode: true, headingIcon: ...)` switches it while
  following. Rotating from code does not stop it.
  New icons: `OsmIconShape.compass` and `OsmIconShape.locateHeading`.
* `OsmMap.simple`: `showCompass` (default `true`) and `followHeading`
  (default `false`).
* An animated move only changes the values it animates, so the compass can
  keep turning the map while it centers on the user.

## 0.1.0

First release. OpenStreetMap maps and device location for Flutter with zero
third-party dependencies, for Android, iOS, macOS and the web.

### Map

* `OsmMap` with drag, fling, pinch, double tap, mouse wheel, trackpad and
  keyboard (arrows, `+`/`-`), configured by `OsmMapOptions`.
* `OsmMap.simple()`: tiles, user position, zoom buttons, a "my location"
  button and a status banner in one widget.
* `OsmMapController`: `moveTo`, `animateTo`, `zoomIn`, `zoomOut`,
  `fitBounds`, `visibleBounds`, `isFollowingUser`, `issues` and an `events`
  stream. `OsmMapCamera` converts between coordinates and screen positions;
  `OsmMapScope` gives layers access to the map.
* Sealed `OsmMapEvent`: `OsmMapTapEvent`, `OsmMapLongPressEvent`,
  `OsmMapMoveStartEvent`, `OsmMapMoveEvent` and `OsmMapMoveEndEvent`, each
  move tagged with an `OsmMapMoveSource`.
* Moving the map repaints the layers without rebuilding their widgets.

### Tiles

* `OsmTileLayer` and `OsmTileServer` (`OsmTileServer.openStreetMap()`), with
  the attribution shown by default.
* Tile URL templates are validated: `https://` required (plain `http://`
  only with `allowInsecureHttp`), no backslashes, spaces, control
  characters, credentials or fragments, only `{z} {x} {y} {s} {r}`, and the
  host and port must not depend on the tile. Subdomains must be DNS labels.
* Native downloads send a User-Agent built from the app id (OpenStreetMap
  policy), always validate TLS certificates, follow redirects only to the
  same host, accept only images up to 2 MB, and stop after 30 s. The web
  uses `fetch`, checks `Content-Length` and refuses redirects to another
  host.
* Tile images larger than 1024 px per side are rejected before decoding.
* Memory cache (LRU by decoded bytes, grown to fit the tiles on screen)
  and disk cache (100 MB LRU, honors `Cache-Control` and `Expires`, stale
  tiles shown while refreshing, written atomically under random temporary
  names). The browser cache is used on the web.
* Loading from the center outwards, cancellation of off-screen tiles,
  parent tiles shown while children load. Network failures are retried
  with backoff up to once a minute, and at once when a download succeeds
  again; other failures (404, invalid image) are retried when the tile is
  needed again after 10 minutes.
* At most 6 concurrent downloads and 2 rings of preloaded tiles per layer
  (defaults: 4 and 1).

### Layers and controls

* `OsmMarkerLayer` and `OsmMarker`: any widget at a coordinate, with a
  per-marker `builder` or `child`, a layer-wide `markerBuilder`, an
  `anchor` (bottom center by default, for pins), tap callbacks, `id` and
  `data`. Only markers near the screen are built. `OsmDefaultMarker` is the
  pin used when no widget is given.
* `OsmPolylineLayer` / `OsmPolyline` (width, border, dashes, caps, joins)
  and `OsmPolygonLayer` / `OsmPolygon` (fill, border, holes), both tappable.
  Lines crossing the antimeridian stay continuous.
* `OsmUserLocationLayer`: blue dot with white border, accuracy circle at
  real scale, heading sector from the compass (or the direction of travel),
  smooth motion, `OsmUserLocationFollow` (never, once, always),
  `OsmUserLocationStyle`, a custom `markerBuilder`, and `positionStream` /
  `headingStream` inputs. It pauses GPS and compass in the background.
* `OsmZoomButtons`, `OsmLocateButton` and `OsmMapButton`, with their own
  path-drawn icons (`OsmIcon`), light and dark colors (`OsmControlColors`)
  and press feedback (`OsmPressable`), without Material or Cupertino. Every
  icon can be replaced by any widget.
* `OsmMapStatusBanner` shows `OsmMapIssue`s (`OsmMapNoLocationPermission`,
  `OsmMapLocationDisabled`, `OsmMapTilesUnavailable`) with actions to fix
  them, in English or Spanish (`OsmMapStatusMessages.spanish()`), or with a
  custom `builder`.
* `OsmMapOverlay`: controls placed above the map gestures, so their taps
  respond at once.

### Location

* Android (`LocationManager`, no Google Play services), iOS and macOS
  (CoreLocation, shared Swift code) and the web (Geolocation API).
* `GpsPermission`: `check`, `request`, `ensureGranted`, `openAppSettings`,
  `openLocationSettings`, returning the sealed `GpsPermissionStatus`.
* `GpsLocator`: `getCurrentPosition` and `watchPosition` return the sealed
  `GpsPositionResult`; `getLastKnownPosition` returns the cached fix or
  `null`. Several streams share one platform stream and each applies its
  own `GpsSettings` distance filter and interval.
* `GpsCompass` and `GpsHeading`: device compass on Android (rotation
  vector, adjusted to the screen rotation and to true north), iOS
  (`CLHeading`) and mobile browsers.
* `GpsPlatform` can be replaced in tests.
* Native data is validated before reaching the app, and `GpsPosition`,
  map events and `GpsHeading` never print coordinates.

### Geodesy

* `GeoLatLng`, `GeoLatLngBounds` (antimeridian aware), `GeoCalculator`
  (Vincenty and Haversine distances, bearings, destination, midpoint, path
  length) and `GeoDistanceUnit`.
* `GeoWebMercatorProjection` (EPSG:3857), `OsmTileCalculator` and
  `OsmTileCoordinates`.
