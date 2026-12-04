/// Lets the tile loader abort a download that is no longer needed, for
/// example a tile that scrolled off screen.
final class OsmTileCancelToken {
  /// Creates a token that is not cancelled.
  OsmTileCancelToken();

  final List<void Function()> _callbacks = [];
  bool _isCancelled = false;

  /// Whether [cancel] was called.
  bool get isCancelled => _isCancelled;

  /// Runs [callback] on cancellation, or immediately if already cancelled.
  void onCancel(void Function() callback) {
    if (_isCancelled) {
      callback();
    } else {
      _callbacks.add(callback);
    }
  }

  /// Cancels the work. Safe to call more than once.
  void cancel() {
    if (_isCancelled) return;
    _isCancelled = true;
    final callbacks = List.of(_callbacks);
    _callbacks.clear();
    for (final callback in callbacks) {
      callback();
    }
  }
}
