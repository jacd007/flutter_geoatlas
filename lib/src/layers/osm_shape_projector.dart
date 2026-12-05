import 'dart:math' as math;
import 'dart:ui';

import '../geo/geo_lat_lng.dart';
import '../map/osm_map_camera.dart';
import '../projection/geo_web_mercator_projection.dart';
import 'osm_shape_transform.dart';

/// Projects lists of coordinates (polylines, polygons) to screen points,
/// fast enough to run every frame.
///
/// Each list is converted once to normalized Web Mercator coordinates
/// (`0..1` across the world), with its bounding box, and cached by
/// identity. Drawing a frame is then a multiply and an add per point: the
/// camera values are computed once per call, not per point. Longitudes are
/// unwrapped, so a line crossing the antimeridian stays continuous.
abstract final class OsmShapeProjector {
  static final Expando<(List<Offset>, Rect)> _cache = Expando(
    'OsmShapeProjector',
  );
  static final Expando<Offset> _pointCache = Expando('OsmShapeProjector.point');

  /// Normalized position of a single [point] (for markers), cached per
  /// instance.
  static Offset normalizedPoint(GeoLatLng point) => _pointCache[point] ??=
      GeoWebMercatorProjection.toWorldPixel(point, 0, tileSize: 1);

  /// Screen position of a normalized single point, using the world copy
  /// nearest to the camera. [world] and [center] are `camera.worldSize`
  /// and `camera.centerPixel`; [cos] and [sin] are those of
  /// `camera.rotationRadians`. The caller computes them once per frame.
  static Offset pointToScreen(
    Offset normalized,
    double world,
    Offset center,
    Size viewport, {
    double cos = 1,
    double sin = 0,
  }) {
    var dx = normalized.dx * world - center.dx;
    if (dx > world / 2) dx -= world;
    if (dx < -world / 2) dx += world;
    final dy = normalized.dy * world - center.dy;
    return Offset(
      dx * cos - dy * sin + viewport.width / 2,
      dx * sin + dy * cos + viewport.height / 2,
    );
  }

  /// Normalized coordinates of [points], cached while the list exists.
  /// Lists must not be mutated after being given to a layer.
  static List<Offset> normalized(List<GeoLatLng> points) => _entry(points).$1;

  /// Normalized bounding box of [points], cached like [normalized].
  static Rect normalizedBounds(List<GeoLatLng> points) => _entry(points).$2;

  static (List<Offset>, Rect) _entry(List<GeoLatLng> points) =>
      _cache[points] ??= _build(points);

  static (List<Offset>, Rect) _build(List<GeoLatLng> points) {
    final result = <Offset>[];
    double? previousX;
    for (final point in points) {
      final pixel = GeoWebMercatorProjection.toWorldPixel(
        point,
        0,
        tileSize: 1,
      );
      var x = pixel.dx;
      if (previousX != null) {
        // Take the short way round: a jump over half the world means the
        // line crosses the antimeridian.
        while (x - previousX > 0.5) {
          x -= 1;
        }
        while (x - previousX < -0.5) {
          x += 1;
        }
      }
      previousX = x;
      result.add(Offset(x, pixel.dy));
    }
    return (List.unmodifiable(result), boundsOf(result));
  }

  /// Bounding box of [normalizedPoints].
  static Rect boundsOf(List<Offset> normalizedPoints) {
    if (normalizedPoints.isEmpty) return Rect.zero;
    var left = normalizedPoints.first.dx;
    var right = left;
    var top = normalizedPoints.first.dy;
    var bottom = top;
    for (final point in normalizedPoints) {
      if (point.dx < left) left = point.dx;
      if (point.dx > right) right = point.dx;
      if (point.dy < top) top = point.dy;
      if (point.dy > bottom) bottom = point.dy;
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }

  /// Horizontal world offset (in whole worlds) that brings a shape with
  /// normalized [bounds] closest to the camera.
  static double worldShift(Rect bounds, OsmMapCamera camera) {
    final centerX = camera.centerPixel.dx / camera.worldSize;
    return (bounds.center.dx - centerX).roundToDouble();
  }

  /// Screen rectangle containing normalized [bounds] for [camera] in
  /// [viewport] (larger than the shape when the map is rotated).
  static Rect screenBounds(Rect bounds, OsmMapCamera camera, Size viewport) {
    final transform = OsmShapeTransform(camera, viewport, bounds);
    final corners = [
      transform.apply(bounds.topLeft),
      transform.apply(bounds.topRight),
      transform.apply(bounds.bottomLeft),
      transform.apply(bounds.bottomRight),
    ];
    return Rect.fromLTRB(
      corners.map((c) => c.dx).reduce(math.min),
      corners.map((c) => c.dy).reduce(math.min),
      corners.map((c) => c.dx).reduce(math.max),
      corners.map((c) => c.dy).reduce(math.max),
    );
  }

  /// Screen points of [normalizedPoints] whose normalized box is [bounds]
  /// (computed when omitted). Consecutive points closer than half a pixel
  /// are merged, which keeps zoomed-out long tracks cheap.
  static List<Offset> toScreen(
    List<Offset> normalizedPoints,
    OsmMapCamera camera,
    Size viewport, {
    Rect? bounds,
    bool simplify = true,
  }) {
    if (normalizedPoints.isEmpty) return const [];
    final transform = OsmShapeTransform(
      camera,
      viewport,
      bounds ?? boundsOf(normalizedPoints),
    );
    final result = <Offset>[];
    for (final point in normalizedPoints) {
      final screen = transform.apply(point);
      if (simplify &&
          result.isNotEmpty &&
          (screen - result.last).distanceSquared < 0.25) {
        continue;
      }
      result.add(screen);
    }
    if (simplify && result.length == 1 && normalizedPoints.length > 1) {
      result.add(transform.apply(normalizedPoints.last));
    }
    return result;
  }
}
