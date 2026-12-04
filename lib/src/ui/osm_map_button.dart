import 'package:flutter/widgets.dart';

import 'osm_control_colors.dart';
import 'osm_pressable.dart';

/// A round map control button showing an [icon]. Used by `OsmLocateButton`;
/// handy for your own controls.
///
/// Colors default to [OsmControlColors] for the system light or dark mode.
class OsmMapButton extends StatelessWidget {
  /// Creates a button. A `null` [onPressed] shows it disabled.
  const OsmMapButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.semanticLabel,
    this.size = 44,
    this.iconColor,
    this.backgroundColor,
  });

  /// Usually an `OsmIcon` or an [Icon], for example `Icon(Icons.layers)`
  /// from material_ui or `Icon(CupertinoIcons.location)`.
  final Widget icon;

  /// Called on tap; `null` disables the button.
  final VoidCallback? onPressed;

  /// Description for screen readers.
  final String semanticLabel;

  /// Diameter.
  final double size;

  /// Icon color; defaults to [OsmControlColors.foreground].
  final Color? iconColor;

  /// Button color; defaults to [OsmControlColors.background].
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final colors = OsmControlColors.of(context);
    final enabled = onPressed != null;
    final foreground = iconColor ?? colors.foreground;
    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: backgroundColor ?? colors.background,
          shape: BoxShape.circle,
          boxShadow: const [
            BoxShadow(
              color: Color(0x40000000),
              blurRadius: 4,
              offset: Offset(0, 1.5),
            ),
          ],
        ),
        child: ClipOval(
          child: OsmPressable(
            onTap: onPressed,
            pressedColor: colors.pressedOverlay,
            child: SizedBox.square(
              dimension: size,
              child: IconTheme.merge(
                data: IconThemeData(
                  size: size * 0.5,
                  color: enabled
                      ? foreground
                      : foreground.withValues(alpha: 0.38),
                ),
                child: Center(child: icon),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
