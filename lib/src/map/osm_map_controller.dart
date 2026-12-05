import 'dart:async';

import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/scheduler.dart';

import '../geo/geo_lat_lng.dart';
import '../geo/geo_lat_lng_bounds.dart';
import 'events/osm_map_event.dart';
import 'events/osm_map_move_source.dart';
import 'issues/osm_map_issue.dart';
import 'osm_map_camera.dart';
import 'osm_map_camera_animator.dart';
import 'osm_map_options.dart';

/// Reads and moves the camera of an `OsmMap` from code.
///
/// ```dart
/// final controller = OsmMapController();
///
/// OsmMap(controller: controller, layers: [...]);
///
/// controller.animateTo(center: const GeoLatLng(48.8566, 2.3522), zoom: 14);
/// controller.animateTo(rotation: 45); // turn the map 45° clockwise
/// controller.resetNorth();
/// ```
///
/// It is a [ChangeNotifier]: listeners are called on every camera change,
/// including each frame of a drag or animation. Dispose it when done.
class OsmMapController extends ChangeNotifier {
  /// Creates a controller. It starts working once given to an `OsmMap`.
  OsmMapController();

  OsmMapCamera? _camera;
  OsmMapOptions _options = const OsmMapOptions();
  final StreamController<OsmMapEvent> _events =
      StreamController<OsmMapEvent>.broadcast();
  void Function(OsmMapEvent event)? _onEvent;
  final ValueNotifier<List<OsmMapIssue>> _issues = ValueNotifier(const []);
  int _moveCounter = 0;
  int? _activeMoveId;
  OsmMapMoveSource? _activeMoveSource;
  Size _viewportSize = Size.zero;
  OsmMapCameraAnimator? _animator;

  /// Whether the controller is attached to a map on screen.
  bool get isAttached => _animator != null;

  /// Current camera. Before the map is shown it is the options' initial
  /// camera, within the options' limits.
  OsmMapCamera get camera => _camera ?? _constrained(_options.initialCamera);

  /// Size of the map on screen, or [Size.zero] before the first layout.
  Size get viewportSize => _viewportSize;

  /// Options of the attached map.
  OsmMapOptions get options => _options;

  /// Coordinate at the center of the map.
  GeoLatLng get center => camera.center;

  /// Current zoom level.
  double get zoom => camera.zoom;

  /// Degrees the map is turned clockwise, in `[0, 360)`. `0` is north up.
  double get rotation => camera.rotation;

  /// Taps, long presses and camera moves, as a broadcast stream. Same
  /// events as `OsmMap.onEvent`.
  Stream<OsmMapEvent> get events => _events.stream;

  /// Whether an `OsmUserLocationLayer` with `OsmUserLocationFollow.always`
  /// or `alwaysWithHeading` keeps the map centered on the user.
  ///
  /// Becomes `false` as soon as the user moves the map by hand (drag,
  /// pinch, twist, double tap, mouse wheel or keyboard), so the map does
  /// not fight their gestures. Set it back to `true` (an
  /// `OsmLocateButton` does) to follow again.
  final ValueNotifier<bool> isFollowingUser = ValueNotifier(true);

  /// Whether the map turns with the user's heading, so the direction they
  /// face points up. It only takes effect while [isFollowingUser] is
  /// `true`: a pan pauses it, and resuming the follow resumes it.
  ///
  /// `OsmUserLocationFollow.alwaysWithHeading` turns it on; an
  /// `OsmLocateButton` with `headingMode` toggles it. Twisting the map by
  /// hand, an `OsmCompassButton` tap and [resetNorth] turn it off.
  /// [moveTo] and [animateTo] do not, so the next heading overrides their
  /// rotation; call [resetNorth] or set this to `false` first.
  ///
  /// Each heading update moves the camera. On its own it is a `code` move
  /// (start, move and end events); while the map is gliding to a new
  /// position it is part of that `animation` move.
  final ValueNotifier<bool> isFollowingHeading = ValueNotifier(false);

  /// Problems to show the user (missing permission, location off, no
  /// network), reported by the layers. An `OsmMapStatusBanner` shows them.
  ValueListenable<List<OsmMapIssue>> get issues => _issues;

  /// Adds [issue], replacing any issue of the same type.
  void reportIssue(OsmMapIssue issue) {
    final others = _issues.value.where(
      (i) => i.runtimeType != issue.runtimeType,
    );
    final next = List<OsmMapIssue>.unmodifiable([...others, issue]);
    if (!listEquals(next, _issues.value)) _issues.value = next;
  }

  /// Removes the issues matching [test].
  void clearIssues(bool Function(OsmMapIssue issue) test) {
    if (!_issues.value.any(test)) return;
    _issues.value = List.unmodifiable(_issues.value.where((i) => !test(i)));
  }

  /// Whether the camera is moving (gesture, fling or animation).
  bool get isMoving => _activeMoveId != null;

  /// Area currently visible.
  GeoLatLngBounds get visibleBounds => camera.visibleBounds(_viewportSize);

  /// Jumps to [center], [zoom] and/or [rotation] (degrees clockwise)
  /// without animation.
  void moveTo({GeoLatLng? center, double? zoom, double? rotation}) {
    _animator?.stop();
    setCamera(camera.copyWith(center: center, zoom: zoom, rotation: rotation));
  }

  /// Moves smoothly to [center], [zoom] and/or [rotation] (degrees
  /// clockwise, turning the shorter way). Completes when the animation ends
  /// or is interrupted (for example by the user dragging the map).
  Future<void> animateTo({
    GeoLatLng? center,
    double? zoom,
    double? rotation,
    Duration duration = const Duration(milliseconds: 350),
    Curve curve = Curves.easeInOutCubic,
  }) => animateCamera(
    camera.copyWith(center: center, zoom: zoom, rotation: rotation),
    duration: duration,
    curve: curve,
  );

  /// Turns the map back to north up, animated, and stops turning it with
  /// the user's heading ([isFollowingHeading]).
  Future<void> resetNorth() {
    isFollowingHeading.value = false;
    return animateTo(rotation: 0);
  }

  /// Moves smoothly to [target], reporting the move as coming from
  /// [source]. Used by `OsmMap` for animated gestures (double tap,
  /// keyboard); apps call [animateTo].
  Future<void> animateCamera(
    OsmMapCamera target, {
    Duration duration = const Duration(milliseconds: 350),
    Curve curve = Curves.easeInOutCubic,
    OsmMapMoveSource source = OsmMapMoveSource.animation,
  }) {
    final constrained = _constrained(target);
    final animator = _animator;
    if (animator == null) {
      setCamera(constrained, source: source);
      return Future.value();
    }
    final moveId = beginMove(source);
    return animator
        .animateTo(constrained, duration: duration, curve: curve)
        .whenComplete(() => endMove(moveId));
  }

  /// Zooms in one level, animated.
  Future<void> zoomIn() => animateTo(zoom: zoom + 1);

  /// Zooms out one level, animated.
  Future<void> zoomOut() => animateTo(zoom: zoom - 1);

  /// Shows all of [bounds], leaving [padding] free around it. The rotation
  /// is kept.
  Future<void> fitBounds(
    GeoLatLngBounds bounds, {
    EdgeInsets padding = const EdgeInsets.all(24),
    bool animate = true,
  }) {
    final target = OsmMapCamera.fitBounds(
      bounds,
      _viewportSize,
      padding: padding,
      maxZoom: _options.maxZoom,
      rotation: rotation,
    );
    if (!animate) {
      moveTo(center: target.center, zoom: target.zoom);
      return Future.value();
    }
    return animateTo(center: target.center, zoom: target.zoom);
  }

  /// Applies [camera] after keeping it within the map's limits.
  ///
  /// Used by `OsmMap` and layers; apps normally call [moveTo] or
  /// [animateTo]. Outside a move started with [beginMove] it reports a
  /// complete move (start, move, end) with [source].
  void setCamera(
    OsmMapCamera camera, {
    OsmMapMoveSource source = OsmMapMoveSource.code,
  }) {
    final constrained = _constrained(camera);
    if (constrained == _camera) return;
    final standalone = _activeMoveId == null;
    final moveId = standalone ? beginMove(source) : null;
    _camera = constrained;
    notifyListeners();
    emitEvent(OsmMapMoveEvent(camera: constrained, source: _activeMoveSource!));
    if (moveId != null) endMove(moveId);
  }

  /// Marks the start of a continuous move and returns its id for
  /// [endMove]. Ends any move in progress first. Called by `OsmMap`.
  int beginMove(OsmMapMoveSource source) {
    final active = _activeMoveId;
    if (active != null) endMove(active);
    if (source == OsmMapMoveSource.gesture) isFollowingUser.value = false;
    _activeMoveId = ++_moveCounter;
    _activeMoveSource = source;
    emitEvent(OsmMapMoveStartEvent(camera: camera, source: source));
    return _activeMoveId!;
  }

  /// Ends the move [moveId] if it is still the current one. Called by
  /// `OsmMap`.
  void endMove(int moveId) {
    if (_activeMoveId != moveId) return;
    final source = _activeMoveSource!;
    _activeMoveId = null;
    _activeMoveSource = null;
    emitEvent(OsmMapMoveEndEvent(camera: camera, source: source));
  }

  /// Sends [event] to `OsmMap.onEvent` and [events]. Called by `OsmMap`.
  void emitEvent(OsmMapEvent event) {
    _onEvent?.call(event);
    if (_events.hasListener) _events.add(event);
  }

  /// Connects the controller to a map. Called by `OsmMap`.
  void attach({
    required OsmMapOptions options,
    required OsmMapCameraAnimator animator,
    void Function(OsmMapEvent event)? onEvent,
  }) {
    _options = options;
    _animator = animator;
    _onEvent = onEvent;
  }

  /// Updates the event callback of the attached map. Called by `OsmMap`.
  void updateEventCallback(void Function(OsmMapEvent event)? onEvent) =>
      _onEvent = onEvent;

  /// Updates the options of the attached map. Called by `OsmMap`. A camera
  /// outside the new limits is moved inside them.
  void updateOptions(OsmMapOptions options) {
    _options = options;
    _reconstrain();
  }

  /// Records the map size after layout. Called by `OsmMap`. A camera that
  /// no longer fits is moved inside the limits.
  void updateViewportSize(Size size) {
    _viewportSize = size;
    _reconstrain();
  }

  /// Applies the limits to the current camera. This runs during build or
  /// layout, where listeners must not be called, so a change is applied at
  /// once and announced (listeners and a `code` move) after the frame.
  void _reconstrain() {
    final current = _camera ?? _options.initialCamera;
    final constrained = _constrained(current);
    if (_camera == constrained) return;
    final wasSet = _camera != null;
    _camera = constrained;
    if (!wasSet) return; // The first camera: nothing changed for listeners.
    if (_announcePending) return;
    _announcePending = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _announcePending = false;
      if (_disposed) return;
      notifyListeners();
      final moveId = _activeMoveId == null
          ? beginMove(OsmMapMoveSource.code)
          : null;
      emitEvent(OsmMapMoveEvent(camera: camera, source: _activeMoveSource!));
      if (moveId != null) endMove(moveId);
    });
  }

  bool _announcePending = false;
  bool _disposed = false;

  /// Disconnects the controller from its map. Called by `OsmMap`, which
  /// passes its [animator]: when several maps share the controller, only
  /// the map attached last detaches it. A move in progress (for example a
  /// drag when the map is removed) is ended.
  void detach([OsmMapCameraAnimator? animator]) {
    if (animator != null && !identical(animator, _animator)) return;
    _animator?.stop();
    _animator = null;
    // Cleared first: detach runs while the widget tree is being torn down,
    // where `OsmMap.onEvent` must not be called. The end of the move still
    // reaches the `events` stream.
    _onEvent = null;
    final active = _activeMoveId;
    if (active != null) endMove(active);
  }

  /// Stops any camera animation or fling.
  void stopAnimation() => _animator?.stop();

  /// Starts a fling with [velocity] in pixels per second. Completes when it
  /// stops. Called by `OsmMap`.
  Future<void> fling(Offset velocity) =>
      _animator?.fling(velocity) ?? Future.value();

  @override
  void dispose() {
    _disposed = true;
    _animator?.stop();
    unawaited(_events.close());
    isFollowingUser.dispose();
    isFollowingHeading.dispose();
    _issues.dispose();
    super.dispose();
  }

  OsmMapCamera _constrained(OsmMapCamera camera) => _viewportSize.isEmpty
      ? camera.copyWith(
          zoom: camera.zoom.clamp(_options.minZoom, _options.maxZoom),
          rotation: OsmMapCamera.normalizeRotation(camera.rotation),
        )
      : _options.constrain(camera, _viewportSize);
}
