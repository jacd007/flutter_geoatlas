part of 'gps_position_result.dart';

/// Location is turned off for the whole device.
final class GpsPositionServiceDisabled extends GpsPositionResult {
  /// Creates the result.
  const GpsPositionServiceDisabled();

  @override
  bool operator ==(Object other) => other is GpsPositionServiceDisabled;

  @override
  int get hashCode => (GpsPositionServiceDisabled).hashCode;

  @override
  String toString() => 'GpsPositionServiceDisabled()';
}
