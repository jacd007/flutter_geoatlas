import 'gps_permission_status.dart';
import 'gps_position.dart';

part 'gps_position_found.dart';
part 'gps_position_permission_denied.dart';
part 'gps_position_service_disabled.dart';
part 'gps_position_timeout.dart';
part 'gps_position_unavailable.dart';

/// Outcome of asking for the device location. Sealed, so a `switch` must
/// handle every case and no `try`/`catch` is needed for them:
///
/// ```dart
/// switch (await GpsLocator.instance.getCurrentPosition()) {
///   case GpsPositionFound(:final position):
///     print(position.accuracyMeters);
///   case GpsPositionPermissionDenied(:final status):
///     print('No permission: $status');
///   case GpsPositionServiceDisabled():
///     GpsPermission.openLocationSettings();
///   case GpsPositionTimeout() || GpsPositionUnavailable():
///     print('Try again outdoors');
/// }
/// ```
sealed class GpsPositionResult {
  const GpsPositionResult();
}
