import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:material_ui/material_ui.dart';

/// Full-screen map showing every layer type: tiles, an area, a route,
/// custom markers and the user position.
class MapDemoPage extends StatefulWidget {
  /// Creates the page.
  const MapDemoPage({super.key});

  @override
  State<MapDemoPage> createState() => _MapDemoPageState();
}

class _MapDemoPageState extends State<MapDemoPage> {
  final OsmMapController _controller = OsmMapController();
  final OsmTileServer _server = OsmTileServer.openStreetMap();

  static const List<GeoLatLng> _route = [
    GeoLatLng(40.4169, -3.7035),
    GeoLatLng(40.4153, -3.6977),
    GeoLatLng(40.4140, -3.6922),
    GeoLatLng(40.4137, -3.6883),
  ];

  static const List<GeoLatLng> _retiro = [
    GeoLatLng(40.4205, -3.6880),
    GeoLatLng(40.4198, -3.6795),
    GeoLatLng(40.4085, -3.6790),
    GeoLatLng(40.4075, -3.6870),
    GeoLatLng(40.4140, -3.6895),
  ];

  static const List<OsmMarker> _places = [
    OsmMarker(position: GeoLatLng(40.4169, -3.7035), id: 'Puerta del Sol'),
    OsmMarker(position: GeoLatLng(40.4138, -3.6921), id: 'Museo del Prado'),
    OsmMarker(
      position: GeoLatLng(40.4153, -3.6844),
      id: 'Palacio de Cristal',
      anchor: Alignment.center,
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _show(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  Widget _placeMarker(BuildContext context, OsmMarker marker) {
    if (marker.anchor == Alignment.center) {
      return const DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(blurRadius: 4, color: Colors.black26)],
        ),
        child: Icon(Icons.park, color: Colors.green),
      );
    }
    return const Icon(Icons.location_on, color: Colors.red, size: 40);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Layers')),
    body: OsmMap(
      controller: _controller,
      options: const OsmMapOptions(
        initialCamera: OsmMapCamera(
          center: GeoLatLng(40.4150, -3.6930),
          zoom: 14,
        ),
      ),
      onEvent: (event) {
        if (event case OsmMapLongPressEvent(:final position)) {
          _show(
            'Long press at ${position.latitude.toStringAsFixed(5)}, '
            '${position.longitude.toStringAsFixed(5)}',
          );
        }
      },
      layers: [
        OsmTileLayer(server: _server),
        OsmPolygonLayer(
          polygons: const [OsmPolygon(points: _retiro, id: 'Retiro')],
          onTap: (polygon, _) => _show('Area: ${polygon.id}'),
        ),
        OsmCircleLayer(
          circles: const [
            OsmCircle(
              center: GeoLatLng(40.4153, -3.6844),
              radiusMeters: 250,
              fillColor: Color(0x3343A047),
              borderColor: Color(0xFF43A047),
              id: 'Palacio de Cristal, 250 m',
            ),
          ],
          onTap: (circle, _) => _show('Circle: ${circle.id}'),
        ),
        OsmPolylineLayer(
          polylines: const [
            OsmPolyline(
              points: _route,
              id: 'Walk',
              width: 5,
              borderColor: Colors.white,
              borderWidth: 2,
            ),
          ],
          onTap: (polyline, _) => _show('Route: ${polyline.id}'),
        ),
        OsmMarkerLayer(
          markers: _places,
          markerBuilder: _placeMarker,
          onMarkerTap: (marker) => _show('${marker.id}'),
        ),
        const OsmUserLocationLayer(follow: OsmUserLocationFollow.once),
        const OsmZoomButtons(),
        // Shown while the map is rotated (twist two fingers).
        const OsmCompassButton(),
      ],
    ),
  );
}
