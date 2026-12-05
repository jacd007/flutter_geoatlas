import 'dart:math' as math;

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/painting.dart';

import '../geo/geo_lat_lng.dart';
import '../geo/geo_lat_lng_bounds.dart';
import '../projection/geo_web_mercator_projection.dart';

/// What the map shows: the coordinate at the center of the screen, the
/// zoom level (0 = whole world in one 256 px tile, 19 = street detail) and
/// the rotation.
///
/// Also converts between coordinates and screen positions for a viewport of
/// a given size, which is what custom layers and gestures need.
@immutable
final class OsmMapCamera {
  /// Creates a camera.
  const OsmMapCamera({required this.center, this.zoom = 2, this.rotation = 0});

  /// Coordinate at the center of the map.
  final GeoLatLng center;

  /// Zoom level. Fractional values are allowed.
  final double zoom;

  /// Degrees the map is turned clockwise around the center of the screen.
  /// `0` puts north up; `90` puts north on the right (west up).
  ///
  /// To show a compass heading at the top of the screen, use `-heading`:
  /// facing east (90°) needs a rotation of -90°.
  ///
  /// The camera keeps the value it is given (so `rotation: -90` stays -90
  /// and is not `==` to 270); `OsmMapController` and
  /// `OsmMapOptions.constrain` normalize it to `[0, 360)`.
  final double rotation;

  /// [rotation] in radians.
  double get rotationRadians => rotation * math.pi / 180;

  /// Whether north points straight up (rotation within 0.01° of zero).
  bool get isNorthUp {
    final normalized = normalizeRotation(rotation);
    return normalized < 0.01 || normalized > 359.99;
  }

  /// [degrees] wrapped into `[0, 360)`.
  static double normalizeRotation(double degrees) {
    final wrapped = degrees % 360;
    return wrapped == 360 ? 0 : wrapped;
  }

  /// Size of the axis-aligned box, in the map's unrotated (north-up) frame,
  /// that contains a [viewport] turned by [rotation]. Equal to [viewport]
  /// when the map is not rotated.
  Size rotatedViewportSize(Size viewport) =>
      _turnedSize(viewport, rotationRadians);

  static Size _turnedSize(Size size, double radians) {
    if (radians == 0) return size;
    final cos = math.cos(radians).abs();
    final sin = math.sin(radians).abs();
    return Size(
      size.width * cos + size.height * sin,
      size.width * sin + size.height * cos,
    );
  }

  /// [offset] turned clockwise by [rotation]: from the north-up frame to
  /// the screen.
  Offset rotateToScreen(Offset offset) => _rotate(offset, rotationRadians);

  /// [offset] turned counter-clockwise by [rotation]: from the screen to
  /// the north-up frame.
  Offset rotateFromScreen(Offset offset) => _rotate(offset, -rotationRadians);

  static Offset _rotate(Offset offset, double radians) {
    if (radians == 0) return offset;
    final cos = math.cos(radians);
    final sin = math.sin(radians);
    return Offset(
      offset.dx * cos - offset.dy * sin,
      offset.dx * sin + offset.dy * cos,
    );
  }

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
    return rotateToScreen(Offset(dx, pixel.dy - center.dy)) +
        viewport.center(Offset.zero);
  }

  /// Coordinate under the screen position [screen] in a [viewport].
  GeoLatLng toCoordinate(Offset screen, Size viewport) =>
      GeoWebMercatorProjection.fromWorldPixel(
        centerPixel + rotateFromScreen(screen - viewport.center(Offset.zero)),
        zoom,
      );

  /// Smallest north-up area containing everything visible in a [viewport].
  /// When the map is rotated it is larger than the screen. Spans the whole
  /// longitude range when the visible area is wider than the world.
  GeoLatLngBounds visibleBounds(Size viewport) {
    final box = rotatedViewportSize(viewport);
    final center = centerPixel;
    final northWest = GeoWebMercatorProjection.fromWorldPixel(
      center - Offset(box.width / 2, box.height / 2),
      zoom,
    );
    final southEast = GeoWebMercatorProjection.fromWorldPixel(
      center + Offset(box.width / 2, box.height / 2),
      zoom,
    );
    final wholeWorld = box.width >= worldSize;
    return GeoLatLngBounds(
      south: southEast.latitude,
      west: wholeWorld ? -180 : northWest.longitude,
      north: northWest.latitude,
      east: wholeWorld ? 180 : southEast.longitude,
    );
  }

  /// Camera moved so the content shifts by [screenDelta] pixels, as when a
  /// finger drags the map.
  OsmMapCamera panBy(Offset screenDelta) => copyWith(
    center: GeoWebMercatorProjection.fromWorldPixel(
      centerPixel - rotateFromScreen(screenDelta),
      zoom,
    ),
  );

  /// Camera at [newZoom] that keeps the coordinate under [focal] in place,
  /// as when pinching or scrolling over a point.
  OsmMapCamera zoomAround(Offset focal, double newZoom, Size viewport) {
    final anchor = toCoordinate(focal, viewport);
    final anchorPixel = GeoWebMercatorProjection.toWorldPixel(anchor, newZoom);
    final newCenter =
        anchorPixel - rotateFromScreen(focal - viewport.center(Offset.zero));
    return copyWith(
      center: GeoWebMercatorProjection.fromWorldPixel(newCenter, newZoom),
      zoom: newZoom,
    );
  }

  /// Camera turned to [newRotation] degrees around the screen point
  /// [focal], which keeps the coordinate under it, as when twisting two
  /// fingers.
  OsmMapCamera rotateAround(Offset focal, double newRotation, Size viewport) {
    final anchor = toCoordinate(focal, viewport);
    final rotated = copyWith(rotation: newRotation);
    final newCenter =
        GeoWebMercatorProjection.toWorldPixel(anchor, zoom) -
        rotated.rotateFromScreen(focal - viewport.center(Offset.zero));
    return rotated.copyWith(
      center: GeoWebMercatorProjection.fromWorldPixel(newCenter, zoom),
    );
  }

  /// Camera that shows all of [bounds] inside a [viewport], leaving
  /// [padding] free, at no more than [maxZoom]. With a [rotation] the
  /// bounding box of the turned area must fit, so the zoom is usually
  /// lower than unrotated.
  static OsmMapCamera fitBounds(
    GeoLatLngBounds bounds,
    Size viewport, {
    EdgeInsets padding = EdgeInsets.zero,
    double maxZoom = 19,
    double rotation = 0,
  }) {
    final northWest = GeoWebMercatorProjection.toWorldPixel(
      bounds.northWest,
      0,
    );
    var southEast = GeoWebMercatorProjection.toWorldPixel(bounds.southEast, 0);
    if (bounds.crossesAntimeridian) {
      southEast = southEast.translate(GeoWebMercatorProjection.worldSize(0), 0);
    }
    final radians = rotation * math.pi / 180;
    final turned = _turnedSize(
      Size(
        math.max(southEast.dx - northWest.dx, 1e-9),
        math.max(southEast.dy - northWest.dy, 1e-9),
      ),
      radians,
    );
    final contentWidth = turned.width;
    final contentHeight = turned.height;
    final availableWidth = math.max(viewport.width - padding.horizontal, 1);
    final availableHeight = math.max(viewport.height - padding.vertical, 1);
    final scale = math.min(
      availableWidth / contentWidth,
      availableHeight / contentHeight,
    );
    final zoom = math.min(math.log(scale) / math.ln2, maxZoom);
    final factor = math.pow(2, zoom).toDouble();
    final middle = (northWest + southEast) / 2 * factor;
    // The padding is measured on screen; turn it into the north-up frame.
    final shift = _rotate(
      Offset(
        (padding.right - padding.left) / 2,
        (padding.bottom - padding.top) / 2,
      ),
      -radians,
    );
    return OsmMapCamera(
      center: GeoWebMercatorProjection.fromWorldPixel(middle + shift, zoom),
      zoom: zoom,
      rotation: rotation,
    );
  }

  /// Returns a copy with the given fields replaced.
  OsmMapCamera copyWith({GeoLatLng? center, double? zoom, double? rotation}) =>
      OsmMapCamera(
        center: center ?? this.center,
        zoom: zoom ?? this.zoom,
        rotation: rotation ?? this.rotation,
      );

  @override
  bool operator ==(Object other) =>
      other is OsmMapCamera &&
      other.center == center &&
      other.zoom == zoom &&
      other.rotation == rotation;

  @override
  int get hashCode => Object.hash(center, zoom, rotation);

  @override
  String toString() => rotation == 0
      ? 'OsmMapCamera($center, zoom: $zoom)'
      : 'OsmMapCamera($center, zoom: $zoom, rotation: $rotation)';
}
