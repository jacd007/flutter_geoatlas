import 'dart:ui' show Offset;

import '../../geo/geo_lat_lng.dart';
import '../osm_map_camera.dart';
import 'osm_map_move_source.dart';

part 'osm_map_tap_event.dart';
part 'osm_map_long_press_event.dart';
part 'osm_map_move_start_event.dart';
part 'osm_map_move_event.dart';
part 'osm_map_move_end_event.dart';

/// Something that happened on the map. Sealed, so a `switch` covers every
/// case:
///
/// ```dart
/// OsmMap(
///   onEvent: (event) => switch (event) {
///     OsmMapTapEvent(:final position) => addPin(position),
///     OsmMapLongPressEvent(:final position) => showMenu(position),
///     OsmMapMoveEndEvent(:final camera) => saveCamera(camera),
///     OsmMapMoveStartEvent() || OsmMapMoveEvent() => null,
///   },
///   layers: [...],
/// )
/// ```
///
/// Also available as a stream: `OsmMapController.events`.
sealed class OsmMapEvent {
  const OsmMapEvent();
}
