import 'dart:async';

import 'package:flutter/widgets.dart';

import '../gps/gps_locator.dart';
import '../gps/gps_position_result.dart';
import '../map/osm_map_overlay.dart';
import '../map/osm_map_scope.dart';
import 'osm_control_colors.dart';
import 'osm_icon.dart';
import 'osm_icon_shape.dart';
import 'osm_map_button.dart';
import 'osm_safe_area.dart';

/// Button that centers the map on the user and resumes following them.
/// While `OsmMapController.isFollowingUser` is `true` (initially, and after
/// a tap here; gestures clear it) the icon is [followingIcon] in the active
/// color; otherwise it is [icon].
///
/// Pairs with `OsmUserLocationLayer` with `OsmUserLocationFollow.always` or
/// `alwaysWithHeading`, which stop following when the user moves the map
/// by hand.
///
/// With [headingMode], a tap while already following switches
/// `OsmMapController.isFollowingHeading`: the map turns with the user's
/// heading and the icon becomes [headingIcon]; the next tap turns it back
/// to north up.
class OsmLocateButton extends StatelessWidget implements OsmMapOverlay {
  /// Creates the button.
  const OsmLocateButton({
    super.key,
    this.respectSafeArea = true,
    this.alignment = Alignment.bottomRight,
    this.padding = const EdgeInsets.fromLTRB(12, 12, 12, 148),
    this.size = 44,
    this.zoom,
    this.icon = const OsmIcon(OsmIconShape.locate),
    this.followingIcon = const OsmIcon(OsmIconShape.locateActive),
    this.followingColor,
    this.headingMode = false,
    this.semanticLabel = 'My location',
    this.headingIcon = const OsmIcon(OsmIconShape.locateHeading),
  });

  /// Add the system insets (notch, status bar, home indicator) from
  /// [MediaQuery] to the padding, so it stays visible on a full-screen map.
  /// Inside a `SafeArea` or a `Scaffold` body under an app bar those insets
  /// are already removed, so this changes nothing there. Turn it off when
  /// the map is inset by other means (padding, a card) and the insets still
  /// reach it.
  final bool respectSafeArea;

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

  /// Icon color while following; defaults to [OsmControlColors.active].
  final Color? followingColor;

  /// Whether a tap while following toggles turning the map with the
  /// user's heading.
  final bool headingMode;

  /// What screen readers announce for the button.
  final String semanticLabel;

  /// Icon while the map follows the user and their heading.
  final Widget headingIcon;

  @override
  Widget build(BuildContext context) {
    final controller = OsmMapScope.of(context).controller;
    final primary = followingColor ?? OsmControlColors.of(context).active;
    return Align(
      alignment: alignment,
      child: Padding(
        padding: OsmSafeArea.pad(context, padding, enabled: respectSafeArea),
        child: ListenableBuilder(
          listenable: Listenable.merge([
            controller.isFollowingUser,
            controller.isFollowingHeading,
          ]),
          builder: (context, _) {
            final following = controller.isFollowingUser.value;
            final withHeading =
                following && controller.isFollowingHeading.value;
            return OsmMapButton(
              icon: withHeading
                  ? headingIcon
                  : (following ? followingIcon : icon),
              iconColor: following ? primary : null,
              semanticLabel: semanticLabel,
              size: size,
              onPressed: () async {
                if (following && headingMode) {
                  final turnOn = !controller.isFollowingHeading.value;
                  if (turnOn) {
                    controller.isFollowingHeading.value = true;
                  } else {
                    unawaited(controller.resetNorth());
                  }
                  return;
                }
                controller.isFollowingUser.value = true;
                final cached = GpsLocator.instance.lastPosition;
                if (cached != null) {
                  unawaited(
                    controller.animateTo(center: cached.coordinate, zoom: zoom),
                  );
                  return;
                }
                final result = await GpsLocator.instance.getCurrentPosition();
                // The map may have closed while waiting for the fix.
                if (!context.mounted) return;
                if (result case GpsPositionFound(:final position)) {
                  unawaited(
                    controller.animateTo(
                      center: position.coordinate,
                      zoom: zoom,
                    ),
                  );
                }
              },
            );
          },
        ),
      ),
    );
  }
}
