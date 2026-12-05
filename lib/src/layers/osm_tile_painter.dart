import 'dart:math' as math;

import 'package:flutter/foundation.dart' show Listenable;
import 'package:flutter/rendering.dart';

import '../map/osm_map_controller.dart';
import '../projection/geo_web_mercator_projection.dart';
import '../projection/osm_tile_calculator.dart';
import '../projection/osm_tile_coordinates.dart';
import '../tiles/osm_tile_loader.dart';
import '../tiles/osm_tile_server.dart';
import 'osm_tile_fade.dart';

/// Paints the tiles of an `OsmTileLayer`.
///
/// Repaints on camera changes and tile arrivals without rebuilding any
/// widget. A tile not loaded yet is drawn from an ancestor tile (up to
/// [maxFallbackLevels] zoom levels up), enlarged, so the map never shows
/// empty holes while zooming in. A rotated map is painted north up and
/// turned around the center of the viewport.
final class OsmTilePainter extends CustomPainter {
  /// Creates the painter.
  OsmTilePainter({
    required this.controller,
    required this.loader,
    required this.server,
    this.colorFilter,
    this.opacity = 1,
    this.fade,
  }) : super(repaint: Listenable.merge([controller, loader, fade?.animation]));

  /// Source of the camera.
  final OsmMapController controller;

  /// Source of the images.
  final OsmTileLoader loader;

  /// Server, for its zoom range.
  final OsmTileServer server;

  /// Recolors the tiles, or `null` to draw them as they are.
  final ColorFilter? colorFilter;

  /// Opacity of the whole layer, 0..1.
  final double opacity;

  /// Fade-in of new tiles, or `null` for none.
  final OsmTileFade? fade;

  /// How many zoom levels up a fallback tile may come from.
  static const int maxFallbackLevels = 4;

  static const int _tileSize = GeoWebMercatorProjection.defaultTileSize;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final camera = controller.camera;
    final tileZoom = OsmTileCalculator.tileZoomFor(
      camera.zoom,
      minZoom: server.minZoom,
      maxZoom: server.maxZoom,
    );
    final tiles = OsmTileCalculator.visibleTiles(
      center: camera.center,
      zoom: camera.zoom,
      tileZoom: tileZoom,
      viewport: camera.rotatedViewportSize(size),
    );
    final scale = math.pow(2, camera.zoom - tileZoom).toDouble();
    final centerPixel = GeoWebMercatorProjection.toWorldPixel(
      camera.center,
      tileZoom.toDouble(),
    );
    final halfWidth = size.width / 2;
    final halfHeight = size.height / 2;
    final paint = Paint()
      ..filterQuality = FilterQuality.medium
      ..colorFilter = colorFilter
      ..color = Color.fromRGBO(0, 0, 0, opacity.clamp(0.0, 1.0));
    final rotated = camera.rotation != 0;
    if (rotated) {
      canvas
        ..save()
        ..translate(halfWidth, halfHeight)
        ..rotate(camera.rotationRadians)
        ..translate(-halfWidth, -halfHeight);
    }

    for (final tile in tiles) {
      // Rounded edges avoid hairline seams between tiles. On a turned
      // canvas the edges are antialiased, so tiles overlap half a pixel.
      final rect = Rect.fromLTRB(
        ((tile.x * _tileSize - centerPixel.dx) * scale + halfWidth)
            .roundToDouble(),
        ((tile.y * _tileSize - centerPixel.dy) * scale + halfHeight)
            .roundToDouble(),
        (((tile.x + 1) * _tileSize - centerPixel.dx) * scale + halfWidth)
            .roundToDouble(),
        (((tile.y + 1) * _tileSize - centerPixel.dy) * scale + halfHeight)
            .roundToDouble(),
      );
      final destination = rotated ? rect.inflate(0.5) : rect;
      final image = loader.imageFor(tile);
      if (image != null) {
        final wrapped = tile.wrapped();
        final alpha = fade?.opacityOf(loader.keyOf(wrapped)) ?? 1;
        if (alpha < 1) {
          // Fade in over the enlarged parent, not over the background.
          _paintFallback(canvas, wrapped, destination, paint);
        }
        canvas.drawImageRect(
          image,
          Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
          destination,
          alpha < 1
              ? (Paint()
                  ..filterQuality = paint.filterQuality
                  ..colorFilter = colorFilter
                  ..color = Color.fromRGBO(0, 0, 0, paint.color.a * alpha))
              : paint,
        );
        continue;
      }
      _paintFallback(canvas, tile.wrapped(), destination, paint);
    }
    if (rotated) canvas.restore();
    fade?.endFrame();
  }

  void _paintFallback(
    Canvas canvas,
    OsmTileCoordinates tile,
    Rect destination,
    Paint paint,
  ) {
    OsmTileCoordinates? ancestor = tile;
    for (var level = 1; level <= maxFallbackLevels; level++) {
      ancestor = ancestor?.parent;
      if (ancestor == null) return;
      final image = loader.imageFor(ancestor);
      if (image == null) continue;
      final parts = 1 << level;
      final part = image.width / parts;
      final source = Rect.fromLTWH(
        (tile.x % parts) * part,
        (tile.y % parts) * part,
        part,
        part,
      );
      canvas.drawImageRect(image, source, destination, paint);
      return;
    }
  }

  /// Lets taps through to the layers below and the map.
  @override
  bool? hitTest(Offset position) => false;

  @override
  bool shouldRepaint(OsmTilePainter oldDelegate) =>
      oldDelegate.controller != controller ||
      oldDelegate.loader != loader ||
      oldDelegate.server != server ||
      oldDelegate.colorFilter != colorFilter ||
      oldDelegate.opacity != opacity ||
      oldDelegate.fade != fade;
}
