import 'package:flutter/widgets.dart';

/// Default colors of the map controls, for the current light or dark mode.
///
/// The controls use these unless given colors explicitly. Brightness comes
/// from [MediaQuery.platformBrightnessOf], so controls follow the system
/// setting; pass colors to the controls to match a custom app theme.
@immutable
final class OsmControlColors {
  /// Creates a palette.
  const OsmControlColors({
    required this.background,
    required this.foreground,
    required this.active,
    required this.pressedOverlay,
  });

  /// Light mode palette.
  static const OsmControlColors light = OsmControlColors(
    background: Color(0xFFFFFFFF),
    foreground: Color(0xFF3C4043),
    active: Color(0xFF1A73E8),
    pressedOverlay: Color(0x1F000000),
  );

  /// Dark mode palette.
  static const OsmControlColors dark = OsmControlColors(
    background: Color(0xFF2D2F31),
    foreground: Color(0xFFE3E3E3),
    active: Color(0xFF8AB4F8),
    pressedOverlay: Color(0x29FFFFFF),
  );

  /// Palette for the brightness of [context].
  static OsmControlColors of(BuildContext context) =>
      MediaQuery.maybePlatformBrightnessOf(context) == Brightness.dark
      ? dark
      : light;

  /// Button surface.
  final Color background;

  /// Icons.
  final Color foreground;

  /// Icons showing an active state (following the user).
  final Color active;

  /// Shade laid over a button while it is pressed.
  final Color pressedOverlay;
}
