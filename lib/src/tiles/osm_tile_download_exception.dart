/// A tile could not be downloaded.
final class OsmTileDownloadException implements Exception {
  /// Creates the exception.
  const OsmTileDownloadException(
    this.message, {
    this.statusCode,
    this.isNetworkFailure = false,
  });

  /// What went wrong. Never contains the tile URL.
  final String message;

  /// HTTP status of a non-success answer, or `null` when the failure was
  /// not an HTTP status (no answer, or an answer the package rejected).
  final int? statusCode;

  /// Whether the server could not be reached or did not answer in time (no
  /// connection, DNS or TLS failure, timeout). Drives the "no connection"
  /// issue on the map.
  final bool isNetworkFailure;

  /// Whether retrying later may help: network failures, 429 and 5xx. Answers
  /// the package rejects (not an image, too large, redirect refused) are
  /// permanent.
  bool get isTransient {
    if (isNetworkFailure) return true;
    final code = statusCode;
    return code != null && (code == 429 || code >= 500);
  }

  @override
  String toString() => statusCode == null
      ? 'OsmTileDownloadException: $message'
      : 'OsmTileDownloadException($statusCode): $message';
}
