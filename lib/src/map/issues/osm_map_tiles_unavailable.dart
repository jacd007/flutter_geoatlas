part of 'osm_map_issue.dart';

/// Map tiles cannot be downloaded, usually because there is no internet
/// connection. Cached tiles are still shown.
final class OsmMapTilesUnavailable extends OsmMapIssue {
  /// Creates the issue.
  const OsmMapTilesUnavailable();

  @override
  bool operator ==(Object other) => other is OsmMapTilesUnavailable;

  @override
  int get hashCode => (OsmMapTilesUnavailable).hashCode;
}
