import 'package:flutter/foundation.dart' show Listenable, ValueListenable;
import 'package:flutter/rendering.dart';

import '../map/osm_map_controller.dart';
import 'osm_user_location_fix.dart';

/// Centers a custom user position widget on the animated fix, moving it
/// with paint transforms only.
final class OsmUserLocationFlowDelegate extends FlowDelegate {
  /// Creates the delegate for a widget of [markerSize].
  OsmUserLocationFlowDelegate({
    required this.controller,
    required this.fix,
    required this.markerSize,
  }) : super(repaint: Listenable.merge([controller, fix]));

  /// Source of the camera.
  final OsmMapController controller;

  /// Current (animated) fix.
  final ValueListenable<OsmUserLocationFix?> fix;

  /// Size of the custom widget.
  final Size markerSize;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      BoxConstraints.tight(markerSize);

  @override
  void paintChildren(FlowPaintingContext context) {
    final current = fix.value;
    if (current == null || context.childCount == 0) return;
    final point = controller.camera.toScreen(current.coordinate, context.size);
    final topLeft = point - markerSize.center(Offset.zero);
    context.paintChild(
      0,
      transform: Matrix4.translationValues(topLeft.dx, topLeft.dy, 0),
    );
  }

  @override
  bool shouldRepaint(OsmUserLocationFlowDelegate oldDelegate) =>
      oldDelegate.controller != controller ||
      oldDelegate.fix != fix ||
      oldDelegate.markerSize != markerSize;
}
