import 'package:flutter/foundation.dart' show immutable;

/// Progress of `OsmOfflineTiles.downloadRegion`.
@immutable
final class OsmOfflineProgress {
  /// Creates a progress report.
  const OsmOfflineProgress({
    required this.total,
    required this.saved,
    required this.skipped,
    required this.failed,
  });

  /// Tiles in the region.
  final int total;

  /// Tiles downloaded and stored so far.
  final int saved;

  /// Tiles already in the store, not downloaded again.
  final int skipped;

  /// Tiles that could not be downloaded (they are retried by the next
  /// download of the region).
  final int failed;

  /// Tiles processed so far.
  int get done => saved + skipped + failed;

  /// Fraction done, 0..1.
  double get fraction => total == 0 ? 1 : done / total;

  /// Whether every tile has been processed. Failed tiles count as
  /// processed: check [failed] to know whether the region has gaps.
  bool get isComplete => done >= total;

  @override
  String toString() =>
      'OsmOfflineProgress($done/$total, saved: $saved, skipped: $skipped, '
      'failed: $failed)';
}
