import 'package:flutter/material.dart';

/// A round map control button showing an [icon]. Used by `OsmLocateButton`;
/// handy for your own controls.
///
/// Colors default to the app [Theme] (surface background, on-surface icon),
/// so dark mode works without configuration.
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

  /// Usually an [Icon], for example `Icon(Icons.layers)` or
  /// `Icon(CupertinoIcons.location)`.
  final Widget icon;

  /// Called on tap; `null` disables the button.
  final VoidCallback? onPressed;

  /// Description for screen readers.
  final String semanticLabel;

  /// Diameter.
  final double size;

  /// Icon color; defaults to the theme's on-surface color.
  final Color? iconColor;

  /// Button color; defaults to the theme's surface color.
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final enabled = onPressed != null;
    final foreground = iconColor ?? colors.onSurface;
    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel,
      excludeSemantics: true,
      child: Material(
        color: backgroundColor ?? colors.surface,
        shape: const CircleBorder(),
        elevation: 3,
        shadowColor: const Color(0x66000000),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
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
    );
  }
}
