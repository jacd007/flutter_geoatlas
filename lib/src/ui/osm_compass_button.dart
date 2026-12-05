import 'dart:async';

import 'package:flutter/widgets.dart';

import '../map/osm_map_overlay.dart';
import '../map/osm_map_scope.dart';
import 'osm_icon.dart';
import 'osm_icon_shape.dart';
import 'osm_map_button.dart';
import 'osm_safe_area.dart';

/// Compass that shows where north is on a rotated map and turns it back to
/// north up when tapped (`OsmMapController.resetNorth`, which also stops
/// turning the map with the user's heading).
///
/// ```dart
/// OsmMap(layers: [tiles, const OsmCompassButton()]);
/// ```
///
/// By default it appears only while the map is rotated.
class OsmCompassButton extends StatelessWidget implements OsmMapOverlay {
  /// Creates the button.
  const OsmCompassButton({
    super.key,
    this.respectSafeArea = true,
    this.alignment = Alignment.topRight,
    this.padding = const EdgeInsets.all(12),
    this.size = 44,
    this.hideWhenNorthUp = true,
    this.icon = const OsmIcon(OsmIconShape.compass),
    this.iconColor,
    this.semanticLabel = 'Reset map to north',
  });

  /// Add the system insets (notch, status bar, home indicator) from
  /// [MediaQuery] to the padding, so it stays visible on a full-screen map.
  /// Inside a `SafeArea` or a `Scaffold` body under an app bar those insets
  /// are already removed, so this changes nothing there. Turn it off when
  /// the map is inset by other means (padding, a card) and the insets still
  /// reach it.
  final bool respectSafeArea;

  /// Corner of the map.
  final AlignmentGeometry alignment;

  /// Space between the button and the map edge.
  final EdgeInsetsGeometry padding;

  /// Diameter.
  final double size;

  /// Fade the button out while north points up.
  final bool hideWhenNorthUp;

  /// Icon pointing up, turned with the map so it points north. The default
  /// is a compass needle.
  final Widget icon;

  /// Icon color; defaults to `OsmControlColors.foreground`.
  final Color? iconColor;

  /// What screen readers announce for the button.
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final controller = OsmMapScope.of(context).controller;
    return Align(
      alignment: alignment,
      child: Padding(
        padding: OsmSafeArea.pad(context, padding, enabled: respectSafeArea),
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            final camera = controller.camera;
            final hidden = hideWhenNorthUp && camera.isNorthUp;
            return IgnorePointer(
              ignoring: hidden,
              child: AnimatedOpacity(
                opacity: hidden ? 0 : 1,
                duration: const Duration(milliseconds: 200),
                child: OsmMapButton(
                  icon: Transform.rotate(
                    angle: camera.rotationRadians,
                    child: icon,
                  ),
                  iconColor: iconColor,
                  semanticLabel: semanticLabel,
                  size: size,
                  onPressed: () => unawaited(controller.resetNorth()),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
