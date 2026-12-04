/// A tile could not be downloaded.
final class OsmTileDownloadException implements Exception {
  /// Creates the exception.
  const OsmTileDownloadException(this.message, {this.statusCode});

  /// What went wrong. Never contains the tile URL.
  final String message;

  /// HTTP status, when the server answered.
  final int? statusCode;

  /// Whether retrying later may help (network errors, 5xx and 429).
  bool get isTransient {
    final code = statusCode;
    return code == null || code == 429 || code >= 500;
  }

  @override
  String toString() => statusCode == null
      ? 'OsmTileDownloadException: $message'
      : 'OsmTileDownloadException($statusCode): $message';
}
