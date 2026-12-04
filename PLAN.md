# flutter_geoatlas — Plan de arquitectura

Librería Flutter 100 % pura para mapas OpenStreetMap + GPS del dispositivo.
Sin dependencias de terceros: solo paquetes del SDK (`flutter`,
`flutter_web_plugins`, `flutter_test`). Sin `flutter_lints`; reglas declaradas
a mano en `analysis_options.yaml`.

- Nombre verificado libre en pub.dev (2026-12-03).
- SDK: Dart >= 3.13, Flutter >= 3.47 (que exige iOS 15 y macOS 12).

## Versiones

| Versión | Contenido |
|---|---|
| 0.1.0 | Android (minSdk 24), iOS (15+), macOS (12+), web. Sin rotación |
| 0.1.1 | Rotación del mapa |
| 0.2.0 | Windows (10+) y Linux (GeoClue2), cuando exista CI con runners Windows/Ubuntu |

## Implementación por plataforma

| Plataforma | Teselas (red + caché) | GPS |
|---|---|---|
| Android | `dart:io` HttpClient + disco (`Directory.systemTemp`) | Kotlin, `LocationManager` |
| iOS / macOS | `dart:io` HttpClient + disco | Swift compartido (`sharedDarwinSource`), CoreLocation |
| Windows (0.2.0) | `dart:io` + disco (`LOCALAPPDATA`) | C++, `Windows.Devices.Geolocation` |
| Linux (0.2.0) | `dart:io` + disco (`XDG_CACHE_HOME`) | C, GeoClue2 vía GDBus |
| Web | `fetch` vía `dart:js_interop`; caché del navegador | `navigator.geolocation` vía `dart:js_interop` |

La elección io/web se hace con imports condicionales. Escritorio y web
añaden gestos de ratón (rueda, arrastre, cursor), trackpad y teclado.

## Convención de nombres

Tres prefijos, cada uno dice a qué parte pertenece la clase. El resto del
nombre es el término que el desarrollador ya conoce de flutter_map, latlong2
y geolocator, así que migrar consiste en añadir el prefijo.

| Prefijo | Significa | Ejemplo |
|---|---|---|
| `Geo` | coordenadas y cálculos geográficos | `GeoLatLng`, `GeoCalculator` |
| `Osm` | el mapa OpenStreetMap y sus capas | `OsmMap`, `OsmMarker` |
| `Gps` | la ubicación del dispositivo | `GpsPosition`, `GpsLocator` |

### Equivalencias con los paquetes conocidos

| Paquete | Nombre original | flutter_geoatlas |
|---|---|---|
| latlong2 | `LatLng` | `GeoLatLng` |
| flutter_map | `LatLngBounds` | `GeoLatLngBounds` |
| latlong2 | `Distance` | `GeoCalculator` |
| flutter_map | `FlutterMap` | `OsmMap` |
| flutter_map | `MapController` | `OsmMapController` |
| flutter_map | `MapCamera` | `OsmMapCamera` |
| flutter_map | `MapOptions` | `OsmMapOptions` |
| flutter_map | `TileLayer` | `OsmTileLayer` |
| flutter_map | `Marker` / `MarkerLayer` | `OsmMarker` / `OsmMarkerLayer` |
| flutter_map | `Polyline` / `PolylineLayer` | `OsmPolyline` / `OsmPolylineLayer` |
| flutter_map | `Polygon` / `PolygonLayer` | `OsmPolygon` / `OsmPolygonLayer` |
| flutter_map | `MapEvent` | `OsmMapEvent` |
| geolocator | `Position` | `GpsPosition` |
| geolocator | `Geolocator` | `GpsLocator` |
| geolocator | `LocationSettings` | `GpsSettings` |
| geolocator | `LocationAccuracy` | `GpsAccuracy` |
| geolocator | `LocationPermission` | `GpsPermissionStatus` |

## Estructura (una clase por archivo; subclases selladas con `part of`)

```
flutter_geoatlas/
├─ lib/flutter_geoatlas.dart                 archivo de exportación
├─ lib/src/
│  ├─ geo/
│  │  ├─ geo_lat_lng.dart                    GeoLatLng
│  │  ├─ geo_lat_lng_bounds.dart             GeoLatLngBounds
│  │  ├─ geo_calculator.dart                 GeoCalculator (abstract final, estática)
│  │  ├─ geo_distance_unit.dart              enum GeoDistanceUnit
│  │  └─ vincenty_formula.dart               VincentyFormula (interna, no exportada)
│  ├─ projection/
│  │  ├─ geo_web_mercator_projection.dart    GeoWebMercatorProjection (EPSG:3857)
│  │  ├─ osm_tile_calculator.dart            OsmTileCalculator (z/x/y <-> coord <-> píxel)
│  │  └─ osm_tile_coordinates.dart           OsmTileCoordinates (z, x, y)
│  ├─ tiles/
│  │  ├─ osm_tile_server.dart                OsmTileServer (+ .openStreetMap(userAgent:))
│  │  ├─ osm_tile_url_template.dart          OsmTileUrlTemplate (validación segura)
│  │  ├─ osm_tile_downloader.dart            OsmTileDownloader (interfaz)
│  │  ├─ osm_tile_io_downloader.dart         OsmTileIoDownloader (HttpClient, UA, timeouts)
│  │  ├─ osm_tile_web_downloader.dart        OsmTileWebDownloader (fetch)
│  │  ├─ osm_tile_cancel_token.dart          OsmTileCancelToken
│  │  ├─ osm_tile_response.dart              OsmTileResponse
│  │  ├─ osm_tile_download_exception.dart    OsmTileDownloadException
│  │  ├─ osm_tile_cache_policy.dart          OsmTileCachePolicy (Cache-Control/Expires; solo io)
│  │  ├─ osm_user_agent.dart                 OsmUserAgent (UA desde el id de la app)
│  │  ├─ osm_tile_memory_cache.dart          OsmTileMemoryCache (LRU de ui.Image)
│  │  ├─ osm_tile_disk_cache.dart            OsmTileDiskCache (interfaz)
│  │  ├─ osm_tile_io_disk_cache.dart         OsmTileIoDiskCache (LRU por bytes)
│  │  ├─ osm_tile_no_disk_cache.dart         OsmTileNoDiskCache (web / desactivada)
│  │  ├─ osm_tile_defaults(_web).dart        OsmTileDefaults (import condicional)
│  │  ├─ osm_tile_loader.dart                OsmTileLoader (dedupe, cancelación, prioridad, reintentos)
│  │  ├─ osm_tile_status.dart                sealed OsmTileStatus
│  │  ├─ osm_tile_loading.dart               part of
│  │  ├─ osm_tile_loaded.dart                part of
│  │  └─ osm_tile_error.dart                 part of
│  ├─ map/
│  │  ├─ osm_map.dart                        OsmMap (+ OsmMap.simple)
│  │  ├─ osm_map_controller.dart             OsmMapController
│  │  ├─ osm_map_camera.dart                 OsmMapCamera (center, zoom)
│  │  ├─ osm_map_options.dart                OsmMapOptions
│  │  ├─ osm_map_scope.dart                  OsmMapScope (acceso de las capas al mapa)
│  │  ├─ osm_map_overlay.dart                OsmMapOverlay (controles por encima de los gestos)
│  │  ├─ issues/                             sealed OsmMapIssue + 3 parts
│  │  ├─ osm_map_gesture_handler.dart        OsmMapGestureHandler (interna)
│  │  ├─ osm_map_camera_animator.dart        OsmMapCameraAnimator (interna: animaciones y fling)
│  │  └─ events/
│  │     ├─ osm_map_event.dart               sealed OsmMapEvent
│  │     ├─ osm_map_tap_event.dart           part of
│  │     ├─ osm_map_long_press_event.dart    part of
│  │     ├─ osm_map_move_start_event.dart    part of
│  │     ├─ osm_map_move_event.dart          part of (incluye el zoom)
│  │     ├─ osm_map_move_end_event.dart      part of
│  │     └─ osm_map_move_source.dart         enum OsmMapMoveSource
│  ├─ layers/
│  │  ├─ osm_tile_layer.dart                 OsmTileLayer
│  │  ├─ osm_tile_painter.dart               OsmTilePainter
│  │  ├─ osm_marker.dart                     OsmMarker (builder, child, anchor, onTap, id, data)
│  │  ├─ osm_marker_builder.dart             typedef OsmMarkerBuilder
│  │  ├─ osm_marker_layer.dart               OsmMarkerLayer (markerBuilder, culling)
│  │  ├─ osm_marker_flow_delegate.dart       OsmMarkerFlowDelegate (posición sin rebuild)
│  │  ├─ osm_polyline.dart                   OsmPolyline
│  │  ├─ osm_polyline_layer.dart             OsmPolylineLayer (onTap)
│  │  ├─ osm_polyline_painter.dart           OsmPolylinePainter
│  │  ├─ osm_polygon.dart                    OsmPolygon (con huecos)
│  │  ├─ osm_polygon_layer.dart              OsmPolygonLayer (onTap)
│  │  ├─ osm_polygon_painter.dart            OsmPolygonPainter
│  │  ├─ osm_shape_projector.dart            OsmShapeProjector (caché, antimeridiano)
│  │  ├─ osm_shape_transform.dart            OsmShapeTransform (cámara una vez por fotograma)
│  │  └─ osm_shape_hit_tester.dart           OsmShapeHitTester
│  ├─ gps/
│  │  ├─ gps_position.dart                   GpsPosition
│  │  ├─ gps_accuracy.dart                   enum GpsAccuracy
│  │  ├─ gps_settings.dart                   GpsSettings (precisión, distanceFilter, intervalo)
│  │  ├─ gps_compass.dart                    GpsCompass (brújula)
│  │  ├─ gps_heading.dart                    GpsHeading
│  │  ├─ gps_locator.dart                    GpsLocator (posición actual, stream, última conocida)
│  │  ├─ gps_permission.dart                 GpsPermission (abstract final, estática)
│  │  ├─ gps_permission_status.dart          sealed GpsPermissionStatus
│  │  ├─ gps_permission_granted.dart         part of
│  │  ├─ gps_permission_granted_approximate.dart  part of
│  │  ├─ gps_permission_denied.dart          part of
│  │  ├─ gps_permission_denied_forever.dart  part of
│  │  ├─ gps_service_disabled.dart           part of
│  │  ├─ gps_position_result.dart            sealed GpsPositionResult
│  │  ├─ gps_position_found.dart             part of
│  │  ├─ gps_position_unavailable.dart       part of
│  │  ├─ gps_position_permission_denied.dart part of
│  │  ├─ gps_position_service_disabled.dart  part of
│  │  ├─ gps_position_timeout.dart           part of
│  │  ├─ gps_position_watcher.dart           GpsPositionWatcher (interna: filtros por suscriptor)
│  │  └─ platform/
│  │     ├─ gps_platform.dart                GpsPlatform (base pública, sustituible en tests)
│  │     ├─ gps_default_platform(_web).dart  GpsDefaultPlatform (import condicional)
│  │     ├─ gps_method_channel_platform.dart GpsMethodChannelPlatform (nativas)
│  │     ├─ gps_web_platform.dart            GpsWebPlatform (navigator.geolocation)
│  │     └─ gps_position_codec.dart          GpsPositionCodec (saneado de datos nativos)
│  └─ ui/
│     ├─ osm_attribution.dart                OsmAttribution (© OpenStreetMap contributors)
│     ├─ osm_default_marker.dart             OsmDefaultMarker (+ painter)
│     ├─ osm_user_location_layer.dart        OsmUserLocationLayer (estilo flutter_map_location_marker)
│     ├─ osm_user_location_style.dart        OsmUserLocationStyle
│     ├─ osm_user_location_follow.dart       enum OsmUserLocationFollow
│     ├─ osm_user_location_marker_builder.dart typedef OsmUserLocationMarkerBuilder
│     ├─ osm_user_location_fix.dart          OsmUserLocationFix (interpolación)
│     ├─ osm_user_location_painter.dart      OsmUserLocationPainter
│     ├─ osm_user_location_flow_delegate.dart OsmUserLocationFlowDelegate
│     ├─ osm_zoom_buttons.dart               OsmZoomButtons
│     ├─ osm_locate_button.dart              OsmLocateButton
│     ├─ osm_map_button.dart                 OsmMapButton (iconos Material, colores del Theme)
│     ├─ osm_map_status_banner.dart          OsmMapStatusBanner
│     ├─ osm_map_status_banner_card.dart     OsmMapStatusBannerCard
│     └─ osm_map_status_messages.dart        OsmMapStatusMessages (inglés / .spanish())
├─ android/src/main/kotlin/com/geoatlas/flutter_geoatlas/
│     FlutterGeoatlasPlugin.kt, GpsLocationBridge.kt, GpsPermissionBridge.kt,
│     GpsPositionStreamHandler.kt, GpsSingleFixRequest.kt, GpsRequestOptions.kt,
│     GpsLocationEncoder.kt
├─ darwin/flutter_geoatlas/Sources/flutter_geoatlas/   (iOS + macOS)
│     FlutterGeoatlasPlugin.swift, GpsPermissionBridge.swift,
│     GpsSingleFixRequest.swift, GpsPositionStreamHandler.swift,
│     GpsRequestOptions.swift, GpsLocationEncoder.swift, PrivacyInfo.xcprivacy
├─ example/
└─ test/ (geo/, projection/, tiles/, map/, gps/)
```

## API de ejemplo

```dart
// Modo rápido
OsmMap.simple(followUser: true)

// Modo avanzado
OsmMap(
  controller: controller,
  options: OsmMapOptions(
    initialCamera: OsmMapCamera(center: GeoLatLng(40.41, -3.70), zoom: 13),
  ),
  onEvent: (event) => switch (event) {
    OsmMapTapEvent(:final position) => print(position),
    _ => null,
  },
  layers: [
    OsmTileLayer(server: OsmTileServer.openStreetMap(userAgent: 'com.miapp/1.0')),
    OsmPolylineLayer(polylines: [OsmPolyline(points: ruta, width: 4)]),
    OsmMarkerLayer(markers: [OsmMarker(position: destino, child: Icon(Icons.place))]),
    OsmUserLocationLayer(settings: GpsSettings(accuracy: GpsAccuracy.high, distanceFilter: 5)),
  ],
)

// GPS sin mapa
switch (await GpsLocator.instance.getCurrentPosition()) {
  case GpsPositionFound(:final position): ...
  case GpsPositionPermissionDenied(:final status): ...
  case GpsPositionUnavailable() || GpsPositionTimeout(): ...
}

final metros = GeoCalculator.distanceBetween(origen, destino);
```

## Decisiones técnicas

- Web: el navegador no permite fijar User-Agent; OSM acepta el `Referer`.
  Geolocalización solo en HTTPS. Servidores propios necesitan CORS.
- Escritorio: la posición suele venir de Wi-Fi/IP (precisión baja).
- Android usa `LocationManager` (`FUSED_PROVIDER` en API 31+, GPS/red antes):
  `FusedLocationProviderClient` exige `play-services-location`, dependencia externa.
- Política OSM: User-Agent obligatorio (error explícito en debug si falta),
  atribución siempre visible, sin descarga masiva contra `tile.openstreetmap.org`,
  caché que respeta `Cache-Control`.
- URLs de teselas: solo `https`, solo `{z}` `{x}` `{y}` `{s}` `{r}`, valores
  enteros, host fijo tras validar, certificados siempre validados.
- Privacidad: coordenadas nunca en logs, GPS activo solo con suscriptores,
  manifiesto de privacidad iOS.
- Rendimiento: el arrastre actualiza la cámara por `ValueListenable` (solo
  repintan los painters), `ui.Image.dispose()` al salir de la LRU, cancelación
  de teselas fuera de pantalla.

## Fases (criterio de paso: `dart analyze --fatal-infos` + `flutter test` limpios)

| Fase | Área | Entregable |
|---|---|---|
| 1 | Geodesia | esqueleto del paquete, `geo/` + `projection/` con tests contra valores de referencia |
| 2 | GPS | `gps/` + Kotlin, Swift (iOS/macOS) y web; tests con canales simulados |
| 3 | Renderizado | cámara, gestos (táctil, ratón, trackpad, teclado), `OsmTileLayer`, carga de teselas |
| 4 | Capas | marcadores, polilíneas, polígonos, `OsmMapEvent` |
| 5 | UI/UX | ubicación del usuario, botones de zoom, banners, `OsmMap.simple` |
| 6 | Rendimiento + seguridad | auditorías y correcciones |
| 7 | QA | tests de widgets con gestos, tests web (`--platform chrome`), cobertura |
| 8 | Documentación | README con ejemplos compilados en test, guía de migración, DartDoc |

## Verificación

`tool/verify.sh` ejecuta, y falla al primer error:

1. `dart format --set-exit-if-changed`
2. `dart analyze --fatal-infos`
3. `flutter test --coverage` (VM)
4. `flutter test --platform chrome` (omitible con `--skip-web`)
5. Cobertura de líneas mínima del 85 %

Tipos de prueba:

- Unitarias: geodesia, proyección, teselas, cachés, codecs, URL y User-Agent.
- Widgets: gestos (arrastre, fling, pellizco, doble toque, rueda, teclado),
  capas, eventos, controles, avisos y `OsmMap.simple`.
- Canales nativos simulados de extremo a extremo (mensajes binarios reales).
- Navegador (`@TestOn('browser')`): geolocalización, brújula y `fetch`.
- Goldens (`@Tags(['golden'])`, generados en macOS): marcador de posición,
  formas y marcadores, teselas de respaldo.
- Integración en dispositivo (`example/integration_test`): GPS, teselas
  reales y brújula.

## Documentación

- `README.md` se genera con `dart run tool/generate_readme.dart` a partir de
  `tool/README.template.md` y de los ejemplos compilados de `test/readme/`.
- `test/readme/readme_examples_test.dart` falla si un bloque de código del
  README no coincide con código compilado.
- `dart doc` sin avisos. `.pubignore` deja fuera este plan.
- Antes de publicar: quitar `publish_to: none`.
