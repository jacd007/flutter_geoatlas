part of 'osm_map_event.dart';

/// The camera stopped moving: the finger was lifted and any fling ended,
/// or an animation finished or was interrupted.
final class OsmMapMoveEndEvent extends OsmMapEvent {
  /// Creates the event.
  const OsmMapMoveEndEvent({required this.camera, required this.source});

  /// Camera where the move ended.
  final OsmMapCamera camera;

  /// What moved the camera.
  final OsmMapMoveSource source;

  @override
  String toString() => 'OsmMapMoveEndEvent(${source.name})';
}
