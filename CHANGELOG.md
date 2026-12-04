## 0.1.0

* `GeoLatLng` and `GeoLatLngBounds`: validated, immutable coordinates and
  bounding boxes (antimeridian aware).
* `GeoCalculator`: Haversine and Vincenty distances, bearing, destination,
  midpoint and path length, with `GeoDistanceUnit` conversions.
* `GeoWebMercatorProjection`: EPSG:3857 projection between coordinates,
  world pixels and meters.
* `OsmTileCalculator` and `OsmTileCoordinates`: slippy-map `z/x/y` tile math
  and visible-tile computation for a viewport.
* Device location on Android (LocationManager, no Play Services), iOS and
  macOS (CoreLocation, shared Swift code) and the web (Geolocation API):
  * `GpsPermission`: `check`, `request`, `ensureGranted`, `openAppSettings`,
    `openLocationSettings`, returning the sealed `GpsPermissionStatus`.
  * `GpsLocator`: `getCurrentPosition`, `getLastKnownPosition` and
    `watchPosition`, returning the sealed `GpsPositionResult` instead of
    throwing. Several streams share one platform stream; each applies its
    own `GpsSettings` distance filter and interval.
  * `GpsPlatform`: replaceable in tests.
  * Platform data is validated before reaching the app; `GpsPosition`
    never prints its coordinate.
* Interactive map:
  * `OsmMap` with drag, fling, pinch, double tap, mouse wheel, trackpad and
    keyboard (arrows, `+`/`-`), configured by `OsmMapOptions`.
  * `OsmMapController`: `moveTo`, `animateTo`, `zoomIn`, `zoomOut`,
    `fitBounds`, `visibleBounds`. `OsmMapCamera` converts between
    coordinates and screen positions; `OsmMapScope` exposes both to layers.
  * Dragging repaints only the tile painter; no widget is rebuilt.
* Tiles:
  * `OsmTileLayer` and `OsmTileServer` (`OsmTileServer.openStreetMap()`),
    with the attribution shown by default.
  * `OsmTileUrlTemplate` validates templates: https only, no credentials,
    only `{z} {x} {y} {s} {r}`, nothing but `{s}` in the host.
  * Downloads with a User-Agent built from the app id (OSM policy), TLS
    validation, same-host redirects only, image content type and a 2 MB
    limit. `fetch` on the web.
  * Memory cache (LRU by decoded bytes, images disposed on eviction) and
    disk cache (100 MB LRU, honors `Cache-Control`/`Expires`, stale tiles
    shown while refreshing). The browser cache is used on the web.
  * Priority loading from the center, cancellation of off-screen tiles,
    retries with backoff for transient errors, parent tiles shown while
    children load.
* Layers:
  * `OsmMarkerLayer` and `OsmMarker`: any widget at a coordinate, with a
    per-marker `builder`/`child`, a layer-wide `markerBuilder`, an `anchor`
    (bottom center by default, for pins), tap callbacks, `id` and `data`.
    Only markers near the screen are built; moving the map only repaints.
    `OsmDefaultMarker` is the pin used when no widget is given.
  * `OsmPolylineLayer` / `OsmPolyline`: width, border, dashes, caps and
    joins; tap detection with tolerance.
  * `OsmPolygonLayer` / `OsmPolygon`: fill, border and holes; tap
    detection that excludes holes.
  * Shapes are projected once and cached, cross the antimeridian
    correctly, merge sub-pixel points and skip off-screen shapes.
  * `OsmUserLocationLayer`: blue dot with white border and shadow,
    accuracy circle at real scale, heading sector, smooth motion between
    fixes, `OsmUserLocationFollow` (never/once/always), custom
    `markerBuilder`, `OsmUserLocationStyle`, and `positionStream` /
    `headingStream` inputs.
* Events: sealed `OsmMapEvent` (`OsmMapTapEvent`, `OsmMapLongPressEvent`,
  `OsmMapMoveStartEvent`, `OsmMapMoveEvent`, `OsmMapMoveEndEvent`) with
  `OsmMapMoveSource`, through `OsmMap.onEvent` and
  `OsmMapController.events`.
* `OsmMap.simple(followUser: true)`: tiles, user position, zoom and
  "my location" buttons and a status banner in one line.
* `GpsCompass` and `GpsHeading`: device compass on Android (rotation vector,
  screen rotation and true north), iOS (`CLHeading`) and mobile browsers.
  `OsmUserLocationLayer` points its heading sector with it by default.
* Following the user stops when the map is moved by hand
  (`OsmMapController.isFollowingUser`) and resumes with `OsmLocateButton`.
  The first centering jumps instead of animating, avoiding downloads for
  every zoom level in between.
* `OsmZoomButtons` (rounded `+`/`−` column), `OsmLocateButton` and
  `OsmMapButton`: Material icons and colors from the app `Theme` (dark mode
  included); every icon can be replaced, for example with `CupertinoIcons`.
* `OsmMapOverlay`: controls placed above the map's gestures, so their taps
  respond at once.
* `OsmMapIssue` (`OsmMapNoLocationPermission`, `OsmMapLocationDisabled`,
  `OsmMapTilesUnavailable`) reported to `OsmMapController.issues` and shown
  by `OsmMapStatusBanner` with fix actions; texts in English or Spanish
  (`OsmMapStatusMessages.spanish()`), or a custom builder. The user location
  layer retries when the app returns from the settings.
* Security (audit):
  * Tile URL templates must start with a literal `https://`; backslashes,
    spaces and control characters are rejected (a backslash trick could
    move tile values into the host); the host and port must be identical
    for different tiles; subdomains must be DNS labels; `{s}` cannot be the
    whole host or the port.
  * Tile images are size-checked before decoding (max 1024 px per side):
    a small file declaring a huge image can no longer exhaust memory.
  * Downloads have an overall deadline (30 s); the web downloader checks
    `Content-Length` and refuses redirects to another host.
  * Disk cache: per-user directory on Linux and Windows instead of the
    shared `/tmp`; random temporary file names; corrupted expiry dates are
    ignored instead of breaking the tile; leftover temp files are removed.
  * Cache keys include the subdomains, so two servers never share tiles.
  * GPS data with impossible timestamps no longer throws.
  * iOS requires `NSLocationWhenInUseUsageDescription` (the macOS key alone
    made the permission request hang).
  * `preloadBuffer` is limited to 0..2 and concurrent downloads to 1..6,
    so a layer can never bulk-download from a tile server.
* Performance (audit):
  * Failed tiles are retried for as long as they are needed (transient
    errors back off up to 60 s; 404s after 10 min) and immediately when the
    network comes back; error records are bounded.
  * Shapes and markers compute the camera transform once per frame instead
    of once per point; shape bounds are cached.
  * Dashed lines are dashed only near the screen, keeping the dash phase.
  * The memory cache grows to fit every tile on screen (no reload loops on
    large screens with retina tiles).
  * Unchanged tile sets skip all loader work; zoom buttons rebuild only
    when a button is enabled or disabled; markers are built once and keyed
    by identity.
  * The user location layer pauses GPS and compass in the background and
    ignores heading jitter under 1°.
  * Fixed a debug assertion when swapping the map controller.
