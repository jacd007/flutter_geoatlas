import 'dart:math' as math;
import 'dart:ui';

import '../map/osm_map_camera.dart';

/// Normalized-to-screen transform for one shape and one frame: the camera
/// values (a Mercator projection, a power of two and the rotation's sine
/// and cosine) are computed once in the constructor, then [apply] is a few
/// multiplications and additions.
final class OsmShapeTransform {
  /// Prepares the transform for a shape whose normalized box is [bounds],
  /// choosing the copy of the world closest to the camera.
  OsmShapeTransform(OsmMapCamera camera, Size viewport, Rect bounds)
    : _world = camera.worldSize,
      _centerX = viewport.width / 2,
      _centerY = viewport.height / 2,
      _cos = math.cos(camera.rotationRadians),
      _sin = math.sin(camera.rotationRadians),
      _offsetX = 0,
      _offsetY = 0 {
    final center = camera.centerPixel;
    final shift = (bounds.center.dx - center.dx / _world).roundToDouble();
    _offsetX = -shift * _world - center.dx;
    _offsetY = -center.dy;
  }

  final double _world;
  final double _centerX;
  final double _centerY;
  final double _cos;
  final double _sin;
  double _offsetX;
  double _offsetY;

  /// Screen position of a normalized point.
  Offset apply(Offset normalized) {
    final x = normalized.dx * _world + _offsetX;
    final y = normalized.dy * _world + _offsetY;
    return Offset(
      x * _cos - y * _sin + _centerX,
      x * _sin + y * _cos + _centerY,
    );
  }
}
