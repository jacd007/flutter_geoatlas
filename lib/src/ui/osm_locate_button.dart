import 'dart:async';

import 'package:flutter/material.dart';

import '../gps/gps_locator.dart';
import '../gps/gps_position_result.dart';
import '../map/osm_map_overlay.dart';
import '../map/osm_map_scope.dart';
import 'osm_map_button.dart';

/// Button that centers the map on the user and resumes following them.
/// While `OsmMapController.isFollowingUser` is `true` (initially, and after
/// a tap here; gestures clear it) the icon is [followingIcon] in the
/// theme's primary color; otherwise it is [icon].
///
/// Pairs with `OsmUserLocationLayer(follow: OsmUserLocationFollow.always)`,
/// which stops following when the user moves the map by hand.
class OsmLocateButton extends StatelessWidget implements OsmMapOverlay {
  /// Creates the button.
  const OsmLocateButton({
    super.key,
    this.alignment = Alignment.bottomRight,
    this.padding = const EdgeInsets.fromLTRB(12, 12, 12, 148),
    this.size = 44,
    this.zoom,
    this.icon = const Icon(Icons.location_searching),
    this.followingIcon = const Icon(Icons.my_location),
    this.followingColor,
  });

  /// Corner of the map. The default padding leaves room for
  /// `OsmZoomButtons` below it.
  final AlignmentGeometry alignment;

  /// Space between the button and the map edge.
  final EdgeInsetsGeometry padding;

  /// Diameter.
  final double size;

  /// Zoom to use when centering, or `null` to keep the current zoom.
  final double? zoom;

  /// Icon while the map is not following the user.
  final Widget icon;

  /// Icon while the map follows the user.
  final Widget followingIcon;

  /// Icon color while following; defaults to the theme's primary color.
  final Color? followingColor;

  @override
  Widget build(BuildContext context) {
    final controller = OsmMapScope.of(context).controller;
    final primary = followingColor ?? Theme.of(context).colorScheme.primary;
    return Align(
      alignment: alignment,
      child: Padding(
        padding: padding,
        child: ValueListenableBuilder<bool>(
          valueListenable: controller.isFollowingUser,
          builder: (context, following, _) => OsmMapButton(
            icon: following ? followingIcon : icon,
            iconColor: following ? primary : null,
            semanticLabel: 'My location',
            size: size,
            onPressed: () async {
              controller.isFollowingUser.value = true;
              final cached = GpsLocator.instance.lastPosition;
              if (cached != null) {
                unawaited(
                  controller.animateTo(center: cached.coordinate, zoom: zoom),
                );
                return;
              }
              final result = await GpsLocator.instance.getCurrentPosition();
              if (result case GpsPositionFound(:final position)) {
                unawaited(
                  controller.animateTo(center: position.coordinate, zoom: zoom),
                );
              }
            },
          ),
        ),
      ),
    );
  }
}
