import 'package:flutter/widgets.dart';

import 'osm_default_marker_painter.dart';

/// The pin shown for an `OsmMarker` without a widget. Its tip is at the
/// bottom center, matching the default marker anchor.
class OsmDefaultMarker extends StatelessWidget {
  /// Creates a pin.
  const OsmDefaultMarker({super.key, this.color = const Color(0xFFE53935)});

  /// Pin color.
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: OsmDefaultMarkerPainter(color: color),
    size: Size.infinite,
  );
}
