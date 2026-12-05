import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../gps/gps_compass.dart';
import '../gps/gps_locator.dart';
import '../gps/gps_position.dart';
import '../gps/gps_position_result.dart';
import '../gps/gps_settings.dart';
import '../map/issues/osm_map_issue.dart';
import '../map/osm_map_controller.dart';
import '../map/osm_map_scope.dart';
import 'osm_user_location_fix.dart';
import 'osm_user_location_flow_delegate.dart';
import 'osm_user_location_follow.dart';
import 'osm_user_location_marker_builder.dart';
import 'osm_user_location_painter.dart';
import 'osm_user_location_style.dart';

/// Map layer showing the device position: a blue dot with a white border,
/// a translucent circle sized to the GPS accuracy and a sector pointing
/// where the user is heading. The marker glides smoothly between fixes.
///
/// ```dart
/// OsmMap(
///   layers: [
///     OsmTileLayer(server: OsmTileServer.openStreetMap()),
///     const OsmUserLocationLayer(follow: OsmUserLocationFollow.always),
///   ],
/// )
/// ```
///
/// Location permission is requested when the layer appears; if it is
/// missing or location is off, the problem is reported to
/// `OsmMapController.issues` (shown by an `OsmMapStatusBanner`) and
/// checked again when the app returns to the foreground.
///
/// The heading sector points where the device is facing, using the compass
/// ([GpsCompass]) when the device has one. Otherwise, or with
/// [useCompass] off, it shows the GPS direction of travel, known only while
/// moving. Pass [headingStream] to use your own heading source.
class OsmUserLocationLayer extends StatefulWidget {
  /// Creates the layer.
  const OsmUserLocationLayer({
    super.key,
    this.settings = const GpsSettings(),
    this.style = const OsmUserLocationStyle(),
    this.follow = OsmUserLocationFollow.never,
    this.followZoom,
    this.markerBuilder,
    this.markerSize = const Size(40, 40),
    this.moveDuration = const Duration(milliseconds: 600),
    this.minSpeedForHeading = 0.5,
    this.useCompass = true,
    this.positionStream,
    this.headingStream,
    this.onResult,
  });

  /// GPS precision and update frequency.
  final GpsSettings settings;

  /// Look of the default marker, accuracy circle and heading sector.
  final OsmUserLocationStyle style;

  /// Whether the map follows the user.
  final OsmUserLocationFollow follow;

  /// Zoom used the first time the map centers on the user, or `null` to
  /// keep the current zoom. Later updates keep whatever zoom the user chose.
  final double? followZoom;

  /// Replaces the dot with your own widget, centered on the position. The
  /// accuracy circle and heading sector are still drawn unless disabled in
  /// [style].
  final OsmUserLocationMarkerBuilder? markerBuilder;

  /// Size of the [markerBuilder] widget.
  final Size markerSize;

  /// How long the marker takes to glide to a new fix. [Duration.zero]
  /// jumps instead.
  final Duration moveDuration;

  /// Below this speed (m/s) the GPS direction of travel is unreliable and
  /// the heading sector is hidden. Ignored when [headingStream] is set.
  final double minSpeedForHeading;

  /// Whether to point the heading sector with the device compass when
  /// available. Ignored when [headingStream] is set.
  final bool useCompass;

  /// Custom positions instead of the device GPS, for replays, simulations
  /// or tests.
  final Stream<GpsPosition>? positionStream;

  /// Heading in degrees clockwise from north from your own source. Takes
  /// precedence over the compass.
  final Stream<double>? headingStream;

  /// Called with every result from the GPS, including permission problems
  /// and errors, so the app can react (for example with a banner).
  final void Function(GpsPositionResult result)? onResult;

  @override
  State<OsmUserLocationLayer> createState() => _OsmUserLocationLayerState();
}

class _OsmUserLocationLayerState extends State<OsmUserLocationLayer>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final ValueNotifier<OsmUserLocationFix?> _fix = ValueNotifier(null);
  late final AnimationController _motion = AnimationController(
    vsync: this,
    duration: widget.moveDuration,
  )..addListener(_onMotionTick);
  OsmMapController? _controller;
  StreamSubscription<Object>? _positions;
  StreamSubscription<double>? _headings;
  OsmUserLocationFix? _from;
  OsmUserLocationFix? _to;
  GpsPosition? _lastPosition;
  double? _compassHeading;
  bool _centeredOnce = false;
  bool _headingModeApplied = false;
  bool _blocked = false;
  bool _paused = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The map turns with the drawn (animated) heading, so the heading
    // sector stays pointing up and the turn is as smooth as the marker.
    _fix.addListener(_onFixChanged);
    _subscribePositions();
    _subscribeHeadings();
    final cached = widget.positionStream == null
        ? GpsLocator.instance.lastPosition
        : null;
    if (cached != null) _onPosition(cached);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = OsmMapScope.of(context).controller;
    if (controller != _controller) {
      _controller?.isFollowingHeading.removeListener(_onHeadingModeChanged);
      _controller?.isFollowingUser.removeListener(_onHeadingModeChanged);
      _controller = controller;
      // Also on isFollowingUser: resuming the follow turns the map at once,
      // even when no new heading arrives (no compass, standing still).
      controller.isFollowingHeading.addListener(_onHeadingModeChanged);
      controller.isFollowingUser.addListener(_onHeadingModeChanged);
    }
    if (!_headingModeApplied &&
        widget.follow == OsmUserLocationFollow.alwaysWithHeading) {
      _headingModeApplied = true;
      controller.isFollowingHeading.value = true;
    }
  }

  @override
  void didUpdateWidget(OsmUserLocationLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    _motion.duration = widget.moveDuration;
    if (oldWidget.settings != widget.settings ||
        oldWidget.positionStream != widget.positionStream) {
      _subscribePositions();
    }
    if (oldWidget.headingStream != widget.headingStream ||
        oldWidget.useCompass != widget.useCompass) {
      _subscribeHeadings();
    }
    if (oldWidget.follow != widget.follow) {
      if (widget.follow == OsmUserLocationFollow.alwaysWithHeading) {
        _controller?.isFollowingHeading.value = true;
      } else if (oldWidget.follow == OsmUserLocationFollow.alwaysWithHeading) {
        _controller?.isFollowingHeading.value = false;
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused || AppLifecycleState.hidden:
        // Save battery: stop the GPS and compass while the app is not
        // visible.
        if (_paused) return;
        _paused = true;
        unawaited(_positions?.cancel());
        unawaited(_headings?.cancel());
        _positions = null;
        _headings = null;
      case AppLifecycleState.resumed:
        // Also retries after the user granted permission or turned location
        // on in the system settings.
        if (_paused || _blocked) {
          _paused = false;
          _subscribePositions();
          if (_headings == null) _subscribeHeadings();
        }
      case AppLifecycleState.inactive || AppLifecycleState.detached:
        break;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller
      ?..clearIssues(_isLocationIssue)
      ..isFollowingHeading.removeListener(_onHeadingModeChanged)
      ..isFollowingUser.removeListener(_onHeadingModeChanged);
    unawaited(_positions?.cancel());
    unawaited(_headings?.cancel());
    _motion.dispose();
    _fix.dispose();
    super.dispose();
  }

  void _subscribePositions() {
    unawaited(_positions?.cancel());
    final custom = widget.positionStream;
    _positions = custom != null
        ? custom.listen(_onPosition)
        : GpsLocator.instance
              .watchPosition(settings: widget.settings)
              .listen(_onResult);
  }

  void _subscribeHeadings() {
    unawaited(_headings?.cancel());
    _compassHeading = null;
    final source =
        widget.headingStream ??
        (widget.useCompass
            ? GpsCompass.watchHeading().map((heading) => heading.degrees)
            : null);
    _headings = source?.listen((heading) {
      if (!heading.isFinite) return;
      final normalized = heading % 360;
      // Ignore jitter under one degree: browsers report orientation at
      // 60 Hz, and every change would repaint the marker.
      final previous = _compassHeading;
      if (previous != null) {
        final difference = (normalized - previous).abs() % 360;
        if (math.min(difference, 360 - difference) < 1) return;
      }
      _compassHeading = normalized;
      final current = _fix.value;
      final target = _to;
      if (target != null) _to = _withHeading(target, _compassHeading);
      if (current != null && !_motion.isAnimating) {
        _fix.value = _withHeading(current, _compassHeading);
      }
    });
  }

  void _onResult(Object result) {
    if (result is! GpsPositionResult) return;
    widget.onResult?.call(result);
    final controller = _controller;
    switch (result) {
      case GpsPositionFound(:final position):
        _blocked = false;
        controller?.clearIssues(_isLocationIssue);
        _onPosition(position);
      case GpsPositionPermissionDenied(:final status):
        _blocked = true;
        controller
          ?..clearIssues((issue) => issue is OsmMapLocationDisabled)
          ..reportIssue(OsmMapNoLocationPermission(status));
      case GpsPositionServiceDisabled():
        _blocked = true;
        controller
          ?..clearIssues((issue) => issue is OsmMapNoLocationPermission)
          ..reportIssue(const OsmMapLocationDisabled());
      case GpsPositionTimeout() || GpsPositionUnavailable():
        break;
    }
  }

  static bool _isLocationIssue(OsmMapIssue issue) =>
      issue is OsmMapNoLocationPermission || issue is OsmMapLocationDisabled;

  void _onPosition(GpsPosition position) {
    final target = OsmUserLocationFix(
      coordinate: position.coordinate,
      accuracyMeters: position.accuracyMeters,
      headingDegrees: _compassHeading ?? _travelHeading(position),
    );
    final current = _fix.value;
    if (current == null || widget.moveDuration == Duration.zero) {
      _motion.stop();
      _to = target;
      _fix.value = target;
    } else {
      _from = current;
      _to = target;
      _motion
        ..value = 0
        ..forward();
    }
    if (widget.markerBuilder != null) {
      setState(() => _lastPosition = position);
    } else {
      _lastPosition = position;
    }
    _follow(position);
  }

  void _onMotionTick() {
    final from = _from;
    final to = _to;
    if (from == null || to == null) return;
    _fix.value = OsmUserLocationFix.lerp(
      from,
      to,
      Curves.easeInOut.transform(_motion.value),
    );
  }

  void _follow(GpsPosition position) {
    final controller = _controller;
    if (controller == null) return;
    final shouldCenter = switch (widget.follow) {
      OsmUserLocationFollow.never => false,
      OsmUserLocationFollow.once => !_centeredOnce,
      OsmUserLocationFollow.always || OsmUserLocationFollow.alwaysWithHeading =>
        !_centeredOnce || controller.isFollowingUser.value,
    };
    if (!shouldCenter) return;
    if (!_centeredOnce) {
      // Jump the first time: animating from a world view would download
      // tiles for every zoom level in between.
      _centeredOnce = true;
      controller.moveTo(center: position.coordinate, zoom: widget.followZoom);
      return;
    }
    unawaited(
      controller.animateTo(
        center: position.coordinate,
        duration: widget.moveDuration == Duration.zero
            ? const Duration(milliseconds: 1)
            : widget.moveDuration,
      ),
    );
  }

  void _onHeadingModeChanged() => _onFixChanged();

  /// Turns the map so the drawn heading points up, while following the
  /// user in heading mode. Only the rotation changes, so a centering
  /// animation in progress continues.
  void _onFixChanged() {
    final controller = _controller;
    final heading = _fix.value?.headingDegrees;
    if (controller == null || heading == null) return;
    final following =
        widget.follow == OsmUserLocationFollow.always ||
        widget.follow == OsmUserLocationFollow.alwaysWithHeading;
    if (!following ||
        !controller.isFollowingUser.value ||
        !controller.isFollowingHeading.value) {
      return;
    }
    controller.setCamera(controller.camera.copyWith(rotation: -heading));
  }

  double? _travelHeading(GpsPosition position) {
    final heading = position.headingDegrees;
    if (heading == null) return null;
    final speed = position.speedMetersPerSecond;
    if (speed != null && speed < widget.minSpeedForHeading) return null;
    return heading;
  }

  static OsmUserLocationFix _withHeading(
    OsmUserLocationFix fix,
    double? heading,
  ) => OsmUserLocationFix(
    coordinate: fix.coordinate,
    accuracyMeters: fix.accuracyMeters,
    headingDegrees: heading,
  );

  @override
  Widget build(BuildContext context) {
    final controller = OsmMapScope.of(context).controller;
    final builder = widget.markerBuilder;
    final position = _lastPosition;
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: CustomPaint(
            painter: OsmUserLocationPainter(
              controller: controller,
              fix: _fix,
              style: widget.style,
              paintDot: builder == null,
            ),
          ),
        ),
        if (builder != null && position != null)
          Flow(
            delegate: OsmUserLocationFlowDelegate(
              controller: controller,
              fix: _fix,
              markerSize: widget.markerSize,
            ),
            children: [builder(context, position)],
          ),
      ],
    );
  }
}
