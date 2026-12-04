part of 'gps_position_result.dart';

/// The app is not allowed to read the location. [status] tells whether it
/// can ask again ([GpsPermissionDenied]) or must send the user to the
/// settings ([GpsPermissionDeniedForever]).
final class GpsPositionPermissionDenied extends GpsPositionResult {
  /// Wraps the permission [status] that blocked the request.
  const GpsPositionPermissionDenied(this.status);

  /// The permission status at the time of the request.
  final GpsPermissionStatus status;

  @override
  bool operator ==(Object other) =>
      other is GpsPositionPermissionDenied && other.status == status;

  @override
  int get hashCode => status.hashCode;

  @override
  String toString() => 'GpsPositionPermissionDenied($status)';
}
