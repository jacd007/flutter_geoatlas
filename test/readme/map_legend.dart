import 'package:flutter/material.dart';
import 'package:flutter_geoatlas/flutter_geoatlas.dart';

// readme:overlay
/// A legend in the top-left corner. Implementing OsmMapOverlay puts it
/// above the map gestures: taps on it respond at once and never pan the map.
class MapLegend extends StatelessWidget implements OsmMapOverlay {
  const MapLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final zoom = OsmMapScope.of(context).controller.zoom;
    return Align(
      alignment: Alignment.topLeft,
      child: Card(child: Text('Zoom ${zoom.toStringAsFixed(1)}')),
    );
  }
}
// readme:end
