import 'package:flutter/animation.dart';
import 'package:flutter/scheduler.dart';

/// Fade-in of newly shown tiles for one `OsmTileLayer`. Internal.
///
/// The painter asks [opacityOf] for each tile it draws; the first time a
/// tile is seen its fade starts. While any tile is fading, [animation]
/// runs so the painter keeps repainting.
final class OsmTileFade {
  /// Creates the fade, ticking with [vsync].
  OsmTileFade({required Duration duration, required TickerProvider vsync})
    : animation = AnimationController(vsync: vsync, duration: duration);

  /// Runs while tiles fade in; repaint the tiles on its ticks.
  final AnimationController animation;

  // Insertion order is kept up to date on access, so the first entry is the
  // least recently drawn tile.
  final Map<String, Duration> _shownAt = <String, Duration>{};
  bool _fadingThisFrame = false;

  /// Most tiles remembered as shown; beyond it the least recently drawn
  /// are forgotten (they fade again if they come back).
  static const int maxRemembered = 2000;

  /// How long a fade lasts.
  Duration get duration => animation.duration ?? Duration.zero;

  set duration(Duration value) => animation.duration = value;

  /// Opacity (0..1) of the tile [key] in the frame being painted.
  double opacityOf(String key) {
    final total = duration.inMicroseconds;
    if (total <= 0) return 1;
    // Frame time, so fades follow the frames (and fake time in tests).
    final now = SchedulerBinding.instance.currentFrameTimeStamp;
    final shownAt = _shownAt.remove(key) ?? now;
    _shownAt[key] = shownAt;
    if (_shownAt.length > maxRemembered) _shownAt.remove(_shownAt.keys.first);
    final progress = (now - shownAt).inMicroseconds / total;
    if (progress >= 1) return 1;
    _fadingThisFrame = true;
    return progress.clamp(0.0, 1.0);
  }

  /// Called after painting a frame: keeps [animation] running while tiles
  /// are fading. Starting it waits for the end of the frame, because
  /// listeners must not be notified while painting.
  void endFrame() {
    if (!_fadingThisFrame) return;
    _fadingThisFrame = false;
    if (animation.isAnimating) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!animation.isAnimating) animation.forward(from: 0);
    });
  }

  /// Releases the ticker.
  void dispose() => animation.dispose();
}
