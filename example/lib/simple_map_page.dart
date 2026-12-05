import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:material_ui/material_ui.dart';

import 'gps_demo_page.dart';
import 'map_demo_page.dart';

/// Tiles the user sees are kept on the device, so the map works offline.
final OsmOfflineTiles offlineTiles = OsmOfflineTiles();

/// The one-line map: `OsmMap.simple(followUser: true)`.
class SimpleMapPage extends StatelessWidget {
  /// Creates the page.
  const SimpleMapPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('OsmMap.simple'),
      actions: [
        IconButton(
          tooltip: 'Layers demo',
          icon: const Icon(Icons.layers),
          onPressed: () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => const MapDemoPage())),
        ),
        IconButton(
          tooltip: 'GPS demo',
          icon: const Icon(Icons.gps_fixed),
          onPressed: () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => const GpsDemoPage())),
        ),
      ],
    ),
    body: OsmMap.simple(
      followUser: true,
      offline: offlineTiles,
      messages: const OsmMapStatusMessages.spanish(),
    ),
  );
}
