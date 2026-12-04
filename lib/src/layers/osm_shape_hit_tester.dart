import 'dart:math' as math;
import 'dart:ui';

/// Geometry used to decide whether a tap hit a polyline or polygon, in
/// screen pixels.
abstract final class OsmShapeHitTester {
  /// Shortest distance from [point] to the polyline through [points].
  static double distanceToPolyline(Offset point, List<Offset> points) {
    if (points.isEmpty) return double.infinity;
    if (points.length == 1) return (point - points.first).distance;
    var best = double.infinity;
    for (var i = 1; i < points.length; i++) {
      best = math.min(
        best,
        _distanceToSegment(point, points[i - 1], points[i]),
      );
    }
    return best;
  }

  /// Whether [point] is inside the polygon [ring] (even-odd rule).
  static bool ringContains(List<Offset> ring, Offset point) {
    var inside = false;
    for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
      final a = ring[i];
      final b = ring[j];
      final crosses = (a.dy > point.dy) != (b.dy > point.dy);
      if (crosses &&
          point.dx < (b.dx - a.dx) * (point.dy - a.dy) / (b.dy - a.dy) + a.dx) {
        inside = !inside;
      }
    }
    return inside;
  }

  /// Whether [point] is inside [outer] and outside every ring in [holes].
  static bool polygonContains(
    List<Offset> outer,
    List<List<Offset>> holes,
    Offset point,
  ) {
    if (!ringContains(outer, point)) return false;
    return !holes.any((hole) => ringContains(hole, point));
  }

  static double _distanceToSegment(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final lengthSquared = ab.distanceSquared;
    if (lengthSquared == 0) return (p - a).distance;
    final t = (((p - a).dx * ab.dx + (p - a).dy * ab.dy) / lengthSquared).clamp(
      0.0,
      1.0,
    );
    return (p - (a + ab * t)).distance;
  }
}
