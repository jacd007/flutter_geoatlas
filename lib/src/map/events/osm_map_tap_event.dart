part of 'osm_map_event.dart';

/// The map was tapped (or clicked) anywhere except on a marker with a tap
/// callback (`OsmMarker.onTap` or `OsmMarkerLayer.onMarkerTap`) or on an
/// `OsmMapOverlay` control.
///
/// Arrives after the double-tap timeout, so a double tap does not also
/// produce taps.
final class OsmMapTapEvent extends OsmMapEvent {
  /// Creates the event.
  const OsmMapTapEvent({required this.position, required this.screenPosition});

  /// Coordinate that was tapped.
  final GeoLatLng position;

  /// Tapped point in map pixels, from the top-left corner.
  final Offset screenPosition;

  @override
  String toString() => 'OsmMapTapEvent(at: $screenPosition)';
}
