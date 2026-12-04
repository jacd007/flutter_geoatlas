part of 'osm_map_event.dart';

/// The map was pressed and held, anywhere except on an `OsmMapOverlay`
/// control (long presses on markers are reported too).
final class OsmMapLongPressEvent extends OsmMapEvent {
  /// Creates the event.
  const OsmMapLongPressEvent({
    required this.position,
    required this.screenPosition,
  });

  /// Coordinate that was pressed.
  final GeoLatLng position;

  /// Pressed point in map pixels, from the top-left corner.
  final Offset screenPosition;

  @override
  String toString() => 'OsmMapLongPressEvent(at: $screenPosition)';
}
