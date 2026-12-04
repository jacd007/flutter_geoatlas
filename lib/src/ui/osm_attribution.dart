import 'package:flutter/widgets.dart';

/// Small credit label on the map, such as "© OpenStreetMap contributors".
///
/// Tile providers require it: `OsmTileLayer` shows one automatically with
/// the server's attribution. Use this widget directly to place it yourself.
class OsmAttribution extends StatelessWidget {
  /// Creates the label.
  const OsmAttribution({
    super.key,
    required this.text,
    this.alignment = Alignment.bottomRight,
  });

  /// Credit text.
  final String text;

  /// Corner of the map where the label sits.
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) => Align(
    alignment: alignment,
    child: Padding(
      padding: const EdgeInsets.all(4),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: Color(0xD9FFFFFF),
          borderRadius: BorderRadius.all(Radius.circular(4)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          child: Text(
            text,
            style: const TextStyle(fontSize: 11, color: Color(0xFF333333)),
          ),
        ),
      ),
    ),
  );
}
