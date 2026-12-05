import 'package:flutter/widgets.dart';

/// Keeps map controls clear of the notch, status bar and home indicator.
/// Internal to the package's controls.
abstract final class OsmSafeArea {
  /// [padding] plus the system insets around the app ([MediaQuery]
  /// padding) when [enabled], so a control in a corner of a full-screen map
  /// stays visible and tappable.
  static EdgeInsetsGeometry pad(
    BuildContext context,
    EdgeInsetsGeometry padding, {
    required bool enabled,
  }) {
    if (!enabled) return padding;
    final insets = MediaQuery.maybePaddingOf(context);
    return insets == null || insets == EdgeInsets.zero
        ? padding
        : padding.add(insets);
  }
}
