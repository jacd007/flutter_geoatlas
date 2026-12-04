import 'dart:ui';

import '../map/osm_map_camera.dart';

/// Normalized-to-screen transform for one shape and one frame: the camera
/// values (a Mercator projection and a power of two) are computed once in
/// the constructor, then [apply] is a multiply and an add.
final class OsmShapeTransform {
  /// Prepares the transform for a shape whose normalized box is [bounds],
  /// choosing the copy of the world closest to the camera.
  OsmShapeTransform(OsmMapCamera camera, Size viewport, Rect bounds)
    : _world = camera.worldSize,
      _offsetX = 0,
      _offsetY = 0 {
    final center = camera.centerPixel;
    final shift = (bounds.center.dx - center.dx / _world).roundToDouble();
    _offsetX = -shift * _world - center.dx + viewport.width / 2;
    _offsetY = -center.dy + viewport.height / 2;
  }

  final double _world;
  double _offsetX;
  double _offsetY;

  /// Screen position of a normalized point.
  Offset apply(Offset normalized) => Offset(
    normalized.dx * _world + _offsetX,
    normalized.dy * _world + _offsetY,
  );
}
