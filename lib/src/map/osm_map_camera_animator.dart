import 'dart:math' as math;

import 'package:flutter/animation.dart';
import 'package:flutter/physics.dart';

import '../geo/geo_lat_lng.dart';
import 'osm_map_camera.dart';

/// Smooth camera moves and flings for one `OsmMap`. Internal.
final class OsmMapCameraAnimator {
  /// Creates the animator. [read] returns the current camera and [write]
  /// applies a new one.
  OsmMapCameraAnimator({
    required TickerProvider vsync,
    required OsmMapCamera Function() read,
    required void Function(OsmMapCamera camera) write,
  }) : _read = read,
       _write = write,
       _controller = AnimationController.unbounded(vsync: vsync) {
    _controller.addListener(() => _onTick?.call(_controller.value));
  }

  final OsmMapCamera Function() _read;
  final void Function(OsmMapCamera camera) _write;
  final AnimationController _controller;
  void Function(double value)? _onTick;

  /// Whether a move or fling is running.
  bool get isAnimating => _controller.isAnimating;

  /// Moves smoothly from the current camera to [target].
  Future<void> animateTo(
    OsmMapCamera target, {
    Duration duration = const Duration(milliseconds: 350),
    Curve curve = Curves.easeInOutCubic,
  }) {
    stop();
    final start = _read();
    // Shortest way round the antimeridian.
    var lonDelta = target.center.longitude - start.center.longitude;
    if (lonDelta > 180) lonDelta -= 360;
    if (lonDelta < -180) lonDelta += 360;
    final latDelta = target.center.latitude - start.center.latitude;
    final zoomDelta = target.zoom - start.zoom;
    _onTick = (value) {
      final t = curve.transform(value.clamp(0.0, 1.0));
      _write(
        OsmMapCamera(
          center: GeoLatLng.wrapped(
            start.center.latitude + latDelta * t,
            start.center.longitude + lonDelta * t,
          ),
          zoom: start.zoom + zoomDelta * t,
        ),
      );
    };
    _controller.value = 0;
    return _controller
        .animateTo(1, duration: duration, curve: Curves.linear)
        .orCancel
        .catchError((Object _) {});
  }

  /// Keeps the map gliding with [velocity] (pixels per second) and slows it
  /// down with friction. Completes when it stops or is interrupted;
  /// immediately when the velocity is too low to glide.
  Future<void> fling(Offset velocity) {
    stop();
    final speed = velocity.distance;
    if (speed < 50) return Future.value();
    final direction = velocity / speed;
    var travelled = 0.0;
    _onTick = (value) {
      final step = value - travelled;
      travelled = value;
      _write(_read().panBy(direction * step));
    };
    _controller.value = 0;
    return _controller
        .animateWith(FrictionSimulation(0.05, 0, math.min(speed, 8000)))
        .orCancel
        .catchError((Object _) {});
  }

  /// Stops any running animation where it is.
  void stop() {
    _controller.stop();
    _onTick = null;
  }

  /// Releases the ticker.
  void dispose() => _controller.dispose();
}
