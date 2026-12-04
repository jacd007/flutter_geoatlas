import 'dart:typed_data';

/// Encoded tile image bytes and how long they may be reused.
final class OsmTileResponse {
  /// Creates a response.
  const OsmTileResponse({required this.bytes, required this.expiresAt});

  /// Encoded image (PNG, JPEG or WebP).
  final Uint8List bytes;

  /// Until when the tile can be shown without downloading it again, or
  /// `null` when the server forbade storing it.
  final DateTime? expiresAt;

  /// Whether the tile should be downloaded again at [now].
  bool isExpiredAt(DateTime now) {
    final expiry = expiresAt;
    return expiry == null || !now.isBefore(expiry);
  }
}
