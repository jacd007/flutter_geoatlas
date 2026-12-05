import 'dart:ui';

/// Ready-made color filters for `OsmTileLayer.colorFilter` and
/// `OsmTileLayer.darkModeFilter`.
///
/// ```dart
/// OsmTileLayer(
///   server: OsmTileServer.openStreetMap(),
///   darkModeFilter: OsmTileFilters.dark, // only in system dark mode
/// )
/// ```
///
/// They recolor standard light tiles. A tile server with its own dark style
/// looks better when you have one.
abstract final class OsmTileFilters {
  /// Dark map from light tiles: colors inverted and turned back to their
  /// hue, slightly dimmed, so water stays blue and parks green.
  static const ColorFilter dark = ColorFilter.matrix(<double>[
    // Inversion followed by a 180° hue rotation (luminance weights
    // 0.213, 0.715, 0.072), scaled to 90 %: white becomes black, OSM water
    // dark blue and parks dark green.
    0.5166, -1.287, -0.1296, 0, 229.5, //
    -0.3834, -0.387, -0.1296, 0, 229.5, //
    -0.3834, -1.287, 0.7704, 0, 229.5, //
    0, 0, 0, 1, 0, //
  ]);

  /// Grey map, handy under colorful data layers.
  static const ColorFilter grayscale = ColorFilter.matrix(<double>[
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0, 0, 0, 1, 0, //
  ]);
}
