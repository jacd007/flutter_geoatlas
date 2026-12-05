import 'package:flutter/widgets.dart';

import 'osm_safe_area.dart';

/// Small credit label on the map, such as "© OpenStreetMap contributors".
///
/// Tile providers require it: `OsmTileLayer` shows one automatically with
/// the server's attribution. Use this widget directly to place it yourself.
///
/// It is light in light mode and dark in system dark mode, unless given
/// [backgroundColor] and [textColor].
class OsmAttribution extends StatelessWidget {
  /// Creates the label.
  const OsmAttribution({
    super.key,
    required this.text,
    this.alignment = Alignment.bottomRight,
    this.respectSafeArea = true,
    this.backgroundColor,
    this.textColor,
  });

  /// Credit text.
  final String text;

  /// Corner of the map where the label sits.
  final AlignmentGeometry alignment;

  /// Label color; translucent white, or dark grey in dark mode, by default.
  final Color? backgroundColor;

  /// Text color; dark grey, or light grey in dark mode, by default.
  final Color? textColor;

  /// Add the system insets (notch, status bar, home indicator) to the
  /// padding, so it stays visible on a full-screen map. Turn it off when
  /// the map does not reach the screen edges.
  final bool respectSafeArea;

  @override
  Widget build(BuildContext context) {
    final dark =
        MediaQuery.maybePlatformBrightnessOf(context) == Brightness.dark;
    return Align(
      alignment: alignment,
      child: Padding(
        padding: OsmSafeArea.pad(
          context,
          const EdgeInsets.all(4),
          enabled: respectSafeArea,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color:
                backgroundColor ??
                (dark ? const Color(0xD92D2F31) : const Color(0xD9FFFFFF)),
            borderRadius: const BorderRadius.all(Radius.circular(4)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: Text(
              text,
              style: TextStyle(
                fontSize: 11,
                color:
                    textColor ??
                    (dark ? const Color(0xFFE3E3E3) : const Color(0xFF333333)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
