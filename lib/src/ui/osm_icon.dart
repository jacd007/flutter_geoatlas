import 'package:flutter/widgets.dart';

import 'osm_icon_painter.dart';
import 'osm_icon_shape.dart';

/// A map control icon drawn with paths, so the package needs no icon font
/// and no Material or Cupertino library.
///
/// Like [Icon], it takes its size and color from the surrounding
/// [IconTheme] unless given, so it can be swapped for any [Icon] (for
/// example `Icon(Icons.add)` from material_ui) and the reverse.
class OsmIcon extends StatelessWidget {
  /// Creates an icon.
  const OsmIcon(this.shape, {super.key, this.size, this.color});

  /// What to draw.
  final OsmIconShape shape;

  /// Width and height; defaults to the [IconTheme] size (24).
  final double? size;

  /// Color; defaults to the [IconTheme] color.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final dimension = size ?? theme.size ?? 24;
    final opacity = theme.opacity ?? 1;
    final base = color ?? theme.color ?? const Color(0xFF000000);
    return SizedBox.square(
      dimension: dimension,
      child: CustomPaint(
        painter: OsmIconPainter(
          shape: shape,
          color: base.withValues(alpha: base.a * opacity),
        ),
      ),
    );
  }
}
