import 'dart:math' as math;

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/painting.dart';

import '../geo/geo_lat_lng.dart';
import '../geo/geo_lat_lng_bounds.dart';
import '../projection/geo_web_mercator_projection.dart';

/// What the map shows: the coordinate at the center of the screen and the
/// zoom level (0 = whole world in one 256 px tile, 19 = street detail).
///
/// Also converts between coordinates and screen positions for a viewport of
/// a given size, which is what custom layers and gestures need.
@immutable
final class OsmMapCamera {
  /// Creates a camera.
  const OsmMapCamera({required this.center, this.zoom = 2});

  /// Coordinate at the center of the map.
  final GeoLatLng center;

  /// Zoom level. Fractional values are allowed.
  final double zoom;

  /// Position of [center] in world pixels at [zoom].
  Offset get centerPixel => GeoWebMercatorProjection.toWorldPixel(center, zoom);

  /// Width (and height) of the world at [zoom], in pixels.
  double get worldSize => GeoWebMercatorProjection.worldSize(zoom);

  /// Screen position of [coordinate] in a [viewport], with `(0, 0)` at the
  /// top-left corner.
  ///
  /// The world repeats sideways; the copy nearest to the center is used, so
  /// a point at longitude 179 shows next to a center at -179.
  Offset toScreen(GeoLatLng coordinate, Size viewport) {
    final pixel = GeoWebMercatorProjection.toWorldPixel(coordinate, zoom);
    final center = centerPixel;
    final world = worldSize;
    var dx = pixel.dx - center.dx;
    if (dx > world / 2) dx -= world;
    if (dx < -world / 2) dx += world;
    return Offset(
      dx + viewport.width / 2,
      pixel.dy - center.dy + viewport.height / 2,
    );
  }

  /// Coordinate under the screen position [screen] in a [viewport].
  GeoLatLng toCoordinate(Offset screen, Size viewport) =>
      GeoWebMercatorProjection.fromWorldPixel(
        centerPixel + screen - viewport.center(Offset.zero),
        zoom,
      );

  /// Area visible in a [viewport]. Spans the whole longitude range when the
  /// viewport is wider than the world.
  GeoLatLngBounds visibleBounds(Size viewport) {
    final northWest = toCoordinate(Offset.zero, viewport);
    final southEast = toCoordinate(
      Offset(viewport.width, viewport.height),
      viewport,
    );
    final wholeWorld = viewport.width >= worldSize;
    return GeoLatLngBounds(
      south: southEast.latitude,
      west: wholeWorld ? -180 : northWest.longitude,
      north: northWest.latitude,
      east: wholeWorld ? 180 : southEast.longitude,
    );
  }

  /// Camera moved so the content shifts by [screenDelta] pixels, as when a
  /// finger drags the map.
  OsmMapCamera panBy(Offset screenDelta) => OsmMapCamera(
    center: GeoWebMercatorProjection.fromWorldPixel(
      centerPixel - screenDelta,
      zoom,
    ),
    zoom: zoom,
  );

  /// Camera at [newZoom] that keeps the coordinate under [focal] in place,
  /// as when pinching or scrolling over a point.
  OsmMapCamera zoomAround(Offset focal, double newZoom, Size viewport) {
    final anchor = toCoordinate(focal, viewport);
    final anchorPixel = GeoWebMercatorProjection.toWorldPixel(anchor, newZoom);
    final newCenter = anchorPixel - (focal - viewport.center(Offset.zero));
    return OsmMapCamera(
      center: GeoWebMercatorProjection.fromWorldPixel(newCenter, newZoom),
      zoom: newZoom,
    );
  }

  /// Camera that shows all of [bounds] inside a [viewport], leaving
  /// [padding] free, at no more than [maxZoom].
  static OsmMapCamera fitBounds(
    GeoLatLngBounds bounds,
    Size viewport, {
    EdgeInsets padding = EdgeInsets.zero,
    double maxZoom = 19,
  }) {
    final northWest = GeoWebMercatorProjection.toWorldPixel(
      bounds.northWest,
      0,
    );
    var southEast = GeoWebMercatorProjection.toWorldPixel(bounds.southEast, 0);
    if (bounds.crossesAntimeridian) {
      southEast = southEast.translate(GeoWebMercatorProjection.worldSize(0), 0);
    }
    final contentWidth = math.max(southEast.dx - northWest.dx, 1e-9);
    final contentHeight = math.max(southEast.dy - northWest.dy, 1e-9);
    final availableWidth = math.max(viewport.width - padding.horizontal, 1);
    final availableHeight = math.max(viewport.height - padding.vertical, 1);
    final scale = math.min(
      availableWidth / contentWidth,
      availableHeight / contentHeight,
    );
    final zoom = math.min(math.log(scale) / math.ln2, maxZoom);
    final factor = math.pow(2, zoom).toDouble();
    final middle = (northWest + southEast) / 2 * factor;
    final shift = Offset(
      (padding.right - padding.left) / 2,
      (padding.bottom - padding.top) / 2,
    );
    return OsmMapCamera(
      center: GeoWebMercatorProjection.fromWorldPixel(middle + shift, zoom),
      zoom: zoom,
    );
  }

  /// Returns a copy with the given fields replaced.
  OsmMapCamera copyWith({GeoLatLng? center, double? zoom}) =>
      OsmMapCamera(center: center ?? this.center, zoom: zoom ?? this.zoom);

  @override
  bool operator ==(Object other) =>
      other is OsmMapCamera && other.center == center && other.zoom == zoom;

  @override
  int get hashCode => Object.hash(center, zoom);

  @override
  String toString() => 'OsmMapCamera($center, zoom: $zoom)';
}
