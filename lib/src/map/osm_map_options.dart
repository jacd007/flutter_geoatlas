import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/painting.dart';

import '../geo/geo_lat_lng.dart';
import '../projection/geo_web_mercator_projection.dart';
import 'osm_map_camera.dart';

/// How an `OsmMap` starts and which interactions it allows.
@immutable
final class OsmMapOptions {
  /// Creates map options.
  const OsmMapOptions({
    this.initialCamera = const OsmMapCamera(center: GeoLatLng(0, 0)),
    this.minZoom = 0,
    this.maxZoom = 19,
    this.enablePan = true,
    this.enablePinchZoom = true,
    this.enableDoubleTapZoom = true,
    this.enableScrollWheelZoom = true,
    this.enableKeyboard = true,
    this.enableFling = true,
    this.backgroundColor = const Color(0xFFE5E3DF),
  }) : assert(minZoom >= 0, 'minZoom must not be negative'),
       assert(minZoom <= maxZoom, 'minZoom must not exceed maxZoom');

  /// Camera when the map first appears.
  final OsmMapCamera initialCamera;

  /// Lowest zoom the user can reach.
  final double minZoom;

  /// Highest zoom the user can reach. Tiles beyond the server's own maximum
  /// are drawn enlarged.
  final double maxZoom;

  /// Drag with one finger or the mouse to move the map.
  final bool enablePan;

  /// Pinch with two fingers or the trackpad to zoom.
  final bool enablePinchZoom;

  /// Double-tap to zoom in one level around the tapped point.
  final bool enableDoubleTapZoom;

  /// Mouse wheel zooms around the cursor (desktop and web).
  final bool enableScrollWheelZoom;

  /// Arrow keys move the map and `+` / `-` zoom, once the map has focus.
  final bool enableKeyboard;

  /// Keep gliding after a quick drag.
  final bool enableFling;

  /// Color shown where tiles are missing or still loading.
  final Color backgroundColor;

  /// Returns [camera] with its zoom inside `[minZoom, maxZoom]` and its
  /// center moved so no empty space shows above or below the world.
  OsmMapCamera constrain(OsmMapCamera camera, Size viewport) {
    final zoom = camera.zoom.clamp(minZoom, maxZoom);
    final world = GeoWebMercatorProjection.worldSize(zoom);
    final pixel = GeoWebMercatorProjection.toWorldPixel(camera.center, zoom);
    final half = viewport.height / 2;
    final y = world <= viewport.height
        ? world / 2
        : pixel.dy.clamp(half, world - half);
    if (zoom == camera.zoom && y == pixel.dy) return camera;
    return OsmMapCamera(
      center: GeoWebMercatorProjection.fromWorldPixel(
        Offset(pixel.dx, y),
        zoom,
      ),
      zoom: zoom,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is OsmMapOptions &&
      other.initialCamera == initialCamera &&
      other.minZoom == minZoom &&
      other.maxZoom == maxZoom &&
      other.enablePan == enablePan &&
      other.enablePinchZoom == enablePinchZoom &&
      other.enableDoubleTapZoom == enableDoubleTapZoom &&
      other.enableScrollWheelZoom == enableScrollWheelZoom &&
      other.enableKeyboard == enableKeyboard &&
      other.enableFling == enableFling &&
      other.backgroundColor == backgroundColor;

  @override
  int get hashCode => Object.hash(
    initialCamera,
    minZoom,
    maxZoom,
    enablePan,
    enablePinchZoom,
    enableDoubleTapZoom,
    enableScrollWheelZoom,
    enableKeyboard,
    enableFling,
    backgroundColor,
  );
}
