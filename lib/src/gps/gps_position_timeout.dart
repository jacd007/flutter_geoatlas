part of 'gps_position_result.dart';

/// No fix arrived within the time limit, typically indoors or with no
/// satellites in view.
final class GpsPositionTimeout extends GpsPositionResult {
  /// Creates the result.
  const GpsPositionTimeout();

  @override
  bool operator ==(Object other) => other is GpsPositionTimeout;

  @override
  int get hashCode => (GpsPositionTimeout).hashCode;

  @override
  String toString() => 'GpsPositionTimeout()';
}
