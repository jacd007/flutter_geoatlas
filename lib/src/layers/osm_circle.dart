import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/painting.dart';

import '../geo/geo_lat_lng.dart';

/// A circle on the ground with a radius in meters, such as a geofence or a
/// search area. It grows and shrinks with the zoom.
///
/// ```dart
/// OsmCircle(
///   center: const GeoLatLng(40.4168, -3.7038),
///   radiusMeters: 500,
/// )
/// ```
@immutable
class OsmCircle {
  /// Creates a circle.
  const OsmCircle({
    required this.center,
    required this.radiusMeters,
    this.fillColor = const Color(0x332196F3),
    this.borderColor = const Color(0xFF2196F3),
    this.borderWidth = 2,
    this.id,
    this.data,
  }) : assert(radiusMeters >= 0, 'radiusMeters must not be negative'),
       assert(borderWidth >= 0, 'borderWidth must not be negative');

  /// Center on the ground.
  final GeoLatLng center;

  /// Radius on the ground, in meters.
  final double radiusMeters;

  /// Fill color. Use a transparent color for no fill.
  final Color fillColor;

  /// Outline color, or `null` for no outline.
  final Color? borderColor;

  /// Outline width in logical pixels.
  final double borderWidth;

  /// Your identifier, handy in tap callbacks.
  final Object? id;

  /// Any data you want to attach.
  final Object? data;
}
