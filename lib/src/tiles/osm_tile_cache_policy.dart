import 'dart:io' show HttpDate;

/// Reads HTTP caching headers to decide how long a tile may be reused.
///
/// The OpenStreetMap usage policy requires honoring these headers.
abstract final class OsmTileCachePolicy {
  /// Lifetime when the server sends no caching headers.
  static const Duration defaultMaxAge = Duration(days: 7);

  /// Shortest lifetime used, so tiles are not re-downloaded every frame.
  static const Duration minimumMaxAge = Duration(minutes: 5);

  /// Longest lifetime used.
  static const Duration maximumMaxAge = Duration(days: 30);

  /// Expiry for a response with these headers received at [now], or `null`
  /// when it must not be stored (`no-store`).
  static DateTime? expiresAt({
    required DateTime now,
    String? cacheControl,
    String? expires,
  }) {
    final directives = (cacheControl ?? '')
        .toLowerCase()
        .split(',')
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .toList();
    if (directives.contains('no-store')) return null;
    if (directives.contains('no-cache')) return now.add(minimumMaxAge);
    for (final directive in directives) {
      if (directive.startsWith('max-age=')) {
        final seconds = int.tryParse(directive.substring(8));
        if (seconds != null && seconds >= 0) {
          return now.add(_clamp(Duration(seconds: seconds)));
        }
      }
    }
    if (expires != null) {
      try {
        final date = HttpDate.parse(expires);
        return now.add(_clamp(date.difference(now)));
      } on Exception {
        // HttpException or FormatException: fall through to the default.
      }
    }
    return now.add(defaultMaxAge);
  }

  static Duration _clamp(Duration value) {
    if (value < minimumMaxAge) return minimumMaxAge;
    if (value > maximumMaxAge) return maximumMaxAge;
    return value;
  }
}
