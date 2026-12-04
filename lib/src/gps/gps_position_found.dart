part of 'gps_position_result.dart';

/// A position was obtained.
final class GpsPositionFound extends GpsPositionResult {
  /// Wraps [position].
  const GpsPositionFound(this.position);

  /// The location fix.
  final GpsPosition position;

  @override
  bool operator ==(Object other) =>
      other is GpsPositionFound && other.position == position;

  @override
  int get hashCode => position.hashCode;

  @override
  String toString() => 'GpsPositionFound($position)';
}
