import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/painting.dart';

import '../geo/geo_lat_lng.dart';

/// A line through several coordinates, such as a route or a track.
///
/// ```dart
/// OsmPolyline(
///   points: route,
///   color: Colors.blue,
///   width: 5,
///   borderColor: Colors.white,
///   borderWidth: 2,
/// )
/// ```
///
/// Do not modify [points] after creating the polyline: projected points are
/// cached per list. Create a new list instead.
@immutable
class OsmPolyline {
  /// Creates a polyline.
  const OsmPolyline({
    required this.points,
    this.color = const Color(0xFF1E88E5),
    this.width = 4,
    this.borderColor,
    this.borderWidth = 0,
    this.dashPattern,
    this.strokeCap = StrokeCap.round,
    this.strokeJoin = StrokeJoin.round,
    this.id,
    this.data,
  }) : assert(width > 0, 'width must be positive'),
       assert(borderWidth >= 0, 'borderWidth must not be negative');

  /// Coordinates the line goes through, in order.
  final List<GeoLatLng> points;

  /// Line color.
  final Color color;

  /// Line width in logical pixels (constant at every zoom).
  final double width;

  /// Outline color drawn on both sides of the line, or `null` for none.
  final Color? borderColor;

  /// Outline width on each side, in logical pixels.
  final double borderWidth;

  /// Lengths of dashes and gaps in logical pixels, for example `[10, 6]`.
  /// `null` draws a solid line.
  final List<double>? dashPattern;

  /// Shape of the line ends.
  final StrokeCap strokeCap;

  /// Shape of the corners.
  final StrokeJoin strokeJoin;

  /// Your identifier, handy in tap callbacks.
  final Object? id;

  /// Any data you want to attach.
  final Object? data;
}
