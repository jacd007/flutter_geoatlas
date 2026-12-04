part of 'osm_map_event.dart';

/// The camera started moving.
final class OsmMapMoveStartEvent extends OsmMapEvent {
  /// Creates the event.
  const OsmMapMoveStartEvent({required this.camera, required this.source});

  /// Camera before the move.
  final OsmMapCamera camera;

  /// What started the move.
  final OsmMapMoveSource source;

  @override
  String toString() => 'OsmMapMoveStartEvent(${source.name})';
}
