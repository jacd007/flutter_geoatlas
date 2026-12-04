import 'package:flutter/foundation.dart' show immutable;

import '../geo/geo_lat_lng.dart';

/// What the user location marker shows at one moment: position, accuracy
/// radius and heading. Interpolated between GPS updates for smooth motion.
@immutable
final class OsmUserLocationFix {
  /// Creates a fix.
  const OsmUserLocationFix({
    required this.coordinate,
    required this.accuracyMeters,
    this.headingDegrees,
  });

  /// Where the marker is drawn.
  final GeoLatLng coordinate;

  /// Radius of the accuracy circle in meters.
  final double accuracyMeters;

  /// Direction of the heading sector, clockwise from north, or `null` to
  /// hide it.
  final double? headingDegrees;

  /// The fix [t] of the way (0..1) from [from] to [to], going the short way
  /// round the antimeridian and the compass.
  static OsmUserLocationFix lerp(
    OsmUserLocationFix from,
    OsmUserLocationFix to,
    double t,
  ) {
    var lonDelta = to.coordinate.longitude - from.coordinate.longitude;
    if (lonDelta > 180) lonDelta -= 360;
    if (lonDelta < -180) lonDelta += 360;
    final fromHeading = from.headingDegrees;
    final toHeading = to.headingDegrees;
    double? heading = toHeading;
    if (fromHeading != null && toHeading != null) {
      var turn = toHeading - fromHeading;
      if (turn > 180) turn -= 360;
      if (turn < -180) turn += 360;
      heading = (fromHeading + turn * t) % 360;
    }
    return OsmUserLocationFix(
      coordinate: GeoLatLng.wrapped(
        from.coordinate.latitude +
            (to.coordinate.latitude - from.coordinate.latitude) * t,
        from.coordinate.longitude + lonDelta * t,
      ),
      accuracyMeters:
          from.accuracyMeters + (to.accuracyMeters - from.accuracyMeters) * t,
      headingDegrees: heading,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is OsmUserLocationFix &&
      other.coordinate == coordinate &&
      other.accuracyMeters == accuracyMeters &&
      other.headingDegrees == headingDegrees;

  @override
  int get hashCode => Object.hash(coordinate, accuracyMeters, headingDegrees);
}
