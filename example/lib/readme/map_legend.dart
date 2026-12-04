import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:material_ui/material_ui.dart';

// readme:overlay
/// A legend in the top-left corner. Implementing OsmMapOverlay puts it
/// above the map gestures: taps on it respond at once and never pan the map.
class MapLegend extends StatelessWidget implements OsmMapOverlay {
  /// Creates the legend.
  const MapLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = OsmMapScope.of(context).controller;
    return Align(
      alignment: Alignment.topLeft,
      // The scope does not rebuild on camera moves: listen to the controller.
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) =>
            Card(child: Text('Zoom ${controller.zoom.toStringAsFixed(1)}')),
      ),
    );
  }
}
// readme:end
