part of 'osm_map_event.dart';

/// The camera changed. Sent once per frame while moving, so keep handlers
/// light; prefer [OsmMapMoveEndEvent] for expensive work.
final class OsmMapMoveEvent extends OsmMapEvent {
  /// Creates the event.
  const OsmMapMoveEvent({required this.camera, required this.source});

  /// New camera.
  final OsmMapCamera camera;

  /// What is moving the camera.
  final OsmMapMoveSource source;

  @override
  String toString() => 'OsmMapMoveEvent(${source.name}, zoom: ${camera.zoom})';
}
