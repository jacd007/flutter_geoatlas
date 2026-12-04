import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/painting.dart';

import '../geo/geo_lat_lng.dart';

/// A filled area, such as a zone or a building, optionally with holes.
///
/// ```dart
/// OsmPolygon(
///   points: zone,
///   fillColor: Colors.green.withValues(alpha: 0.3),
///   borderColor: Colors.green,
/// )
/// ```
///
/// Do not modify [points] or [holes] after creating the polygon: projected
/// points are cached per list.
@immutable
class OsmPolygon {
  /// Creates a polygon.
  const OsmPolygon({
    required this.points,
    this.holes = const [],
    this.fillColor = const Color(0x332196F3),
    this.borderColor = const Color(0xFF2196F3),
    this.borderWidth = 2,
    this.id,
    this.data,
  }) : assert(borderWidth >= 0, 'borderWidth must not be negative');

  /// Outer boundary. The last point connects back to the first.
  final List<GeoLatLng> points;

  /// Areas cut out of the polygon.
  final List<List<GeoLatLng>> holes;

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
