part of 'osm_map_issue.dart';

/// The app may not read the location, so the user position is hidden.
final class OsmMapNoLocationPermission extends OsmMapIssue {
  /// Creates the issue with the blocking [status].
  const OsmMapNoLocationPermission(this.status);

  /// [GpsPermissionDenied] (can ask again) or [GpsPermissionDeniedForever]
  /// (only the system settings can fix it).
  final GpsPermissionStatus status;

  /// Whether the user must go to the settings to fix it.
  bool get needsSettings => status is GpsPermissionDeniedForever;

  @override
  bool operator ==(Object other) =>
      other is OsmMapNoLocationPermission && other.status == status;

  @override
  int get hashCode => status.hashCode;
}
