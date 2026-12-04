import '../../gps/gps_permission_status.dart';

part 'osm_map_no_location_permission.dart';
part 'osm_map_location_disabled.dart';
part 'osm_map_tiles_unavailable.dart';

/// A problem the map can show to the user, usually through an
/// `OsmMapStatusBanner`. Sealed, so a `switch` covers every case.
///
/// Layers report issues to `OsmMapController.issues` and clear them when
/// they are solved.
sealed class OsmMapIssue {
  const OsmMapIssue();
}
