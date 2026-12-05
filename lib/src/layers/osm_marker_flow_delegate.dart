import 'dart:math' as math;

import 'package:flutter/rendering.dart';

import '../map/osm_map_controller.dart';
import 'osm_marker.dart';
import 'osm_shape_projector.dart';

/// Positions the marker widgets of an `OsmMarkerLayer`.
///
/// Markers are moved with paint transforms when the camera changes: no
/// rebuild and no relayout, so dragging stays smooth with many markers.
/// Markers stay upright when the map is rotated.
final class OsmMarkerFlowDelegate extends FlowDelegate {
  /// Creates the delegate for [markers], one per child, in order.
  OsmMarkerFlowDelegate({required this.controller, required this.markers})
    : super(repaint: controller);

  /// Source of the camera.
  final OsmMapController controller;

  /// Marker of each child.
  final List<OsmMarker> markers;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      BoxConstraints.tight(markers[i].size);

  @override
  void paintChildren(FlowPaintingContext context) {
    final camera = controller.camera;
    // Camera values once per frame, not per marker.
    final world = camera.worldSize;
    final center = camera.centerPixel;
    final cos = math.cos(camera.rotationRadians);
    final sin = math.sin(camera.rotationRadians);
    for (var i = 0; i < context.childCount; i++) {
      final marker = markers[i];
      final point = OsmShapeProjector.pointToScreen(
        OsmShapeProjector.normalizedPoint(marker.position),
        world,
        center,
        context.size,
        cos: cos,
        sin: sin,
      );
      final topLeft = point - marker.anchor.alongSize(marker.size);
      context.paintChild(
        i,
        transform: Matrix4.translationValues(topLeft.dx, topLeft.dy, 0),
      );
    }
  }

  @override
  bool shouldRepaint(OsmMarkerFlowDelegate oldDelegate) =>
      oldDelegate.controller != controller || oldDelegate.markers != markers;
}
