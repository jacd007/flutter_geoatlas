import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'events/osm_map_event.dart';
import 'events/osm_map_move_source.dart';
import 'osm_map_camera.dart';
import 'osm_map_controller.dart';

/// Turns touch, mouse, trackpad and keyboard input into camera changes.
/// Internal to `OsmMap`.
final class OsmMapGestureHandler {
  /// Creates a handler acting on [controller].
  OsmMapGestureHandler(this.controller);

  /// Controller whose camera is moved.
  final OsmMapController controller;

  /// Pixels moved per arrow-key press.
  static const double keyboardPanStep = 120;

  /// Zoom change per 100 px of mouse wheel scroll.
  static const double wheelZoomPer100Pixels = 0.5;

  OsmMapCamera? _scaleStartCamera;
  Offset _lastFocal = Offset.zero;
  bool _wasScaling = false;
  // Twist (degrees) at which the rotation passed the threshold, or null
  // while it has not.
  double? _rotationStart;
  Offset? _doubleTapPosition;
  int? _moveId;

  Size get _viewport => controller.viewportSize;

  /// [zoom] inside the map's limits, or `null` when it is not a number
  /// (two fingers on the same pixel give a scale of 0, so `log` is
  /// `-infinity`). Zooming around a point with an unclamped zoom would move
  /// the center even when the zoom itself cannot change.
  double? _clampZoom(double zoom) {
    if (zoom.isNaN) return null;
    final options = controller.options;
    return zoom.clamp(options.minZoom, options.maxZoom).toDouble();
  }

  /// Start of a drag or pinch.
  void onScaleStart(ScaleStartDetails details) {
    controller.stopAnimation();
    _scaleStartCamera = controller.camera;
    _lastFocal = details.localFocalPoint;
    _wasScaling = false;
    _rotationStart = null;
    _moveId = controller.beginMove(OsmMapMoveSource.gesture);
  }

  /// Drag, pinch or twist in progress: pans by the focal point movement,
  /// zooms around it and, once the twist passes the threshold, turns the
  /// map around it.
  void onScaleUpdate(ScaleUpdateDetails details) {
    final start = _scaleStartCamera;
    if (start == null) return;
    final options = controller.options;
    var camera = controller.camera;
    if (options.enablePan) {
      camera = camera.panBy(details.localFocalPoint - _lastFocal);
    }
    _lastFocal = details.localFocalPoint;
    if (options.enablePinchZoom && details.scale != 1) {
      _wasScaling = true;
      final newZoom = _clampZoom(
        start.zoom + math.log(details.scale) / math.ln2,
      );
      if (newZoom != null && newZoom != camera.zoom) {
        camera = camera.zoomAround(details.localFocalPoint, newZoom, _viewport);
      }
    }
    if (options.enableRotation && details.pointerCount >= 2) {
      // Positive is clockwise, like the camera rotation.
      final twist = details.rotation * 180 / math.pi;
      var rotationStart = _rotationStart;
      if (rotationStart == null && twist.abs() > options.rotationThreshold) {
        // Start from the current twist, so the map does not jump by the
        // threshold.
        rotationStart = _rotationStart = twist;
        controller.isFollowingHeading.value = false;
      }
      if (rotationStart != null) {
        _wasScaling = true;
        camera = camera.rotateAround(
          details.localFocalPoint,
          start.rotation + twist - rotationStart,
          _viewport,
        );
      }
    }
    controller.setCamera(camera);
  }

  /// End of a drag or pinch: starts a fling after a quick drag.
  void onScaleEnd(ScaleEndDetails details) {
    _scaleStartCamera = null;
    _rotationStart = null;
    final moveId = _moveId;
    _moveId = null;
    if (moveId == null) return;
    final options = controller.options;
    if (options.enableFling && options.enablePan && !_wasScaling) {
      // The move ends when the fling stops.
      controller
          .fling(details.velocity.pixelsPerSecond)
          .whenComplete(() => controller.endMove(moveId));
    } else {
      controller.endMove(moveId);
    }
  }

  /// Remembers where a double tap happened.
  void onDoubleTapDown(TapDownDetails details) =>
      _doubleTapPosition = details.localPosition;

  /// Zooms in one level around the double-tapped point.
  void onDoubleTap() {
    final position = _doubleTapPosition ?? _viewport.center(Offset.zero);
    final camera = controller.camera;
    final newZoom = _clampZoom(camera.zoom + 1);
    if (newZoom == null || newZoom == camera.zoom) return;
    controller.animateCamera(
      camera.zoomAround(position, newZoom, _viewport),
      source: OsmMapMoveSource.gesture,
    );
  }

  /// Mouse wheel and trackpad scroll signals: zoom around the cursor.
  void onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    if (!controller.options.enableScrollWheelZoom) return;
    // Claim the event so an enclosing scroll view does not scroll too.
    GestureBinding.instance.pointerSignalResolver.register(event, (resolved) {
      final scroll = resolved as PointerScrollEvent;
      final delta = -scroll.scrollDelta.dy / 100 * wheelZoomPer100Pixels;
      if (delta == 0) return;
      final camera = controller.camera;
      final newZoom = _clampZoom(camera.zoom + delta);
      if (newZoom == null || newZoom == camera.zoom) return;
      controller.stopAnimation();
      controller.setCamera(
        camera.zoomAround(scroll.localPosition, newZoom, _viewport),
        source: OsmMapMoveSource.gesture,
      );
    });
  }

  /// Arrow keys pan, `+`/`=` zoom in, `-` zooms out.
  KeyEventResult onKeyEvent(FocusNode node, KeyEvent event) {
    if (!controller.options.enableKeyboard) return KeyEventResult.ignored;
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final pan = switch (key) {
      LogicalKeyboardKey.arrowLeft => const Offset(keyboardPanStep, 0),
      LogicalKeyboardKey.arrowRight => const Offset(-keyboardPanStep, 0),
      LogicalKeyboardKey.arrowUp => const Offset(0, keyboardPanStep),
      LogicalKeyboardKey.arrowDown => const Offset(0, -keyboardPanStep),
      _ => null,
    };
    if (pan != null && controller.options.enablePan) {
      controller.animateCamera(
        controller.camera.panBy(pan),
        duration: const Duration(milliseconds: 150),
        source: OsmMapMoveSource.gesture,
      );
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.equal ||
        key == LogicalKeyboardKey.add ||
        key == LogicalKeyboardKey.numpadAdd) {
      _zoomBy(1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.minus ||
        key == LogicalKeyboardKey.numpadSubtract) {
      _zoomBy(-1);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _zoomBy(double delta) {
    final camera = controller.camera;
    controller.animateCamera(
      camera.copyWith(zoom: camera.zoom + delta),
      source: OsmMapMoveSource.gesture,
    );
  }

  /// A tap that is not part of a double tap: reports an `OsmMapTapEvent`.
  void onTapUp(TapUpDetails details) => controller.emitEvent(
    OsmMapTapEvent(
      position: controller.camera.toCoordinate(
        details.localPosition,
        _viewport,
      ),
      screenPosition: details.localPosition,
    ),
  );

  /// Press and hold: reports an `OsmMapLongPressEvent`.
  void onLongPressStart(LongPressStartDetails details) => controller.emitEvent(
    OsmMapLongPressEvent(
      position: controller.camera.toCoordinate(
        details.localPosition,
        _viewport,
      ),
      screenPosition: details.localPosition,
    ),
  );
}
