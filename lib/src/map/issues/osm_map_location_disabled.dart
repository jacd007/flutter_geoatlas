part of 'osm_map_issue.dart';

/// Location is turned off for the whole device.
final class OsmMapLocationDisabled extends OsmMapIssue {
  /// Creates the issue.
  const OsmMapLocationDisabled();

  @override
  bool operator ==(Object other) => other is OsmMapLocationDisabled;

  @override
  int get hashCode => (OsmMapLocationDisabled).hashCode;
}
