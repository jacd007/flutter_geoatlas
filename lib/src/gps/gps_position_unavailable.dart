part of 'gps_position_result.dart';

/// The platform could not determine the location for another reason.
final class GpsPositionUnavailable extends GpsPositionResult {
  /// Creates the result with an optional technical [message].
  const GpsPositionUnavailable([this.message]);

  /// Platform explanation, meant for logs rather than end users.
  final String? message;

  @override
  bool operator ==(Object other) =>
      other is GpsPositionUnavailable && other.message == message;

  @override
  int get hashCode => message.hashCode;

  @override
  String toString() => 'GpsPositionUnavailable($message)';
}
