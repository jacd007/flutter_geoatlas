import 'package:material_ui/material_ui.dart';

import 'simple_map_page.dart';

void main() => runApp(const GeoatlasExampleApp());

/// Example app for flutter_geoatlas.
class GeoatlasExampleApp extends StatelessWidget {
  /// Creates the app.
  const GeoatlasExampleApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'flutter_geoatlas',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorSchemeSeed: Colors.teal),
    home: const SimpleMapPage(),
  );
}
