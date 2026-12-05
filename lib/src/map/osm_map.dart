import 'dart:async';

import 'package:flutter/widgets.dart';

import '../layers/osm_tile_layer.dart';
import '../tiles/osm_offline_tiles.dart'
    if (dart.library.js_interop) '../tiles/osm_offline_tiles_web.dart';
import '../tiles/osm_tile_server.dart';
import '../ui/osm_compass_button.dart';
import '../ui/osm_locate_button.dart';
import '../ui/osm_map_status_banner.dart';
import '../ui/osm_map_status_messages.dart';
import '../ui/osm_user_location_follow.dart';
import '../ui/osm_user_location_layer.dart';
import '../ui/osm_zoom_buttons.dart';
import 'events/osm_map_event.dart';
import 'osm_map_camera_animator.dart';
import 'osm_map_controller.dart';
import 'osm_map_gesture_handler.dart';
import 'osm_map_options.dart';
import 'osm_map_overlay.dart';
import 'osm_map_scope.dart';

/// An interactive OpenStreetMap map.
///
/// [layers] are drawn bottom to top, usually an `OsmTileLayer` first:
///
/// ```dart
/// OsmMap(
///   options: const OsmMapOptions(
///     initialCamera: OsmMapCamera(center: GeoLatLng(40.4168, -3.7038), zoom: 13),
///   ),
///   layers: [
///     OsmTileLayer(server: OsmTileServer.openStreetMap()),
///   ],
/// )
/// ```
///
/// The user can drag, pinch, double-tap, use the mouse wheel and trackpad,
/// and the keyboard once the map has focus. Pass an [OsmMapController] to
/// read or move the camera from code.
class OsmMap extends StatefulWidget {
  /// Creates a map.
  const OsmMap({
    super.key,
    required this.layers,
    this.options = const OsmMapOptions(),
    this.controller,
    this.onEvent,
    this.focusNode,
    this.semanticLabel,
  });

  /// A complete map in one line: OpenStreetMap tiles, the user position,
  /// zoom buttons, a "my location" button and a banner for permission or
  /// connection problems.
  ///
  /// ```dart
  /// OsmMap.simple(followUser: true)
  /// ```
  ///
  /// * [followUser] (default `true`): center on the user at [followZoom]
  ///   and keep following them until they pan or zoom the map themselves.
  ///   The "my location" button, which resumes following, is shown only in
  ///   this mode.
  /// * [followHeading] (default `false`): also turn the map so the
  ///   direction the user faces points up. The "my location" button then
  ///   toggles this mode. It only matters with `followUser: true`.
  /// * [showUserLocation]: show the user position without following. It
  ///   only matters with `followUser: false`.
  /// * [showCompass] (default `true`): a compass above the other buttons
  ///   while the map is rotated; a tap turns it back to north up.
  /// * [showZoomButtons], [showStatusBanner], [tileServer] (default
  ///   OpenStreetMap) and [messages] (banner texts).
  /// * [offline]: keep the tiles the user sees on the device, so the map
  ///   works without a connection (`OsmOfflineTiles`).
  ///
  /// Extra [layers] (markers, routes...) are drawn between the tiles and the
  /// user position.
  OsmMap.simple({
    super.key,
    bool followUser = true,
    bool followHeading = false,
    bool showUserLocation = true,
    bool showZoomButtons = true,
    bool showCompass = true,
    bool showStatusBanner = true,
    double followZoom = 16,
    OsmTileServer? tileServer,
    OsmOfflineTiles? offline,
    OsmMapStatusMessages messages = const OsmMapStatusMessages(),
    List<Widget> layers = const [],
    this.options = const OsmMapOptions(),
    this.controller,
    this.onEvent,
    this.focusNode,
    this.semanticLabel,
  }) : layers = [
         OsmTileLayer(
           server: tileServer ?? OsmTileServer.openStreetMap(),
           offline: offline,
         ),
         ...layers,
         if (showUserLocation || followUser)
           OsmUserLocationLayer(
             follow: !followUser
                 ? OsmUserLocationFollow.never
                 : (followHeading
                       ? OsmUserLocationFollow.alwaysWithHeading
                       : OsmUserLocationFollow.always),
             followZoom: followZoom,
           ),
         if (showZoomButtons) const OsmZoomButtons(),
         if (followUser)
           OsmLocateButton(
             padding: EdgeInsets.fromLTRB(
               12,
               12,
               12,
               _simpleButtonsBottom(zoomButtons: showZoomButtons),
             ),
             headingMode: followHeading,
           ),
         if (showCompass)
           OsmCompassButton(
             alignment: Alignment.bottomRight,
             padding: EdgeInsets.fromLTRB(
               12,
               12,
               12,
               _simpleButtonsBottom(
                 zoomButtons: showZoomButtons,
                 locateButton: followUser,
               ),
             ),
           ),
         if (showStatusBanner) OsmMapStatusBanner(messages: messages),
       ];

  /// Bottom margin of the next button in the right-hand column of
  /// [OsmMap.simple], above the attribution (36), the zoom buttons
  /// (89 + 23 gap) and the locate button (44 + 12 gap).
  static double _simpleButtonsBottom({
    required bool zoomButtons,
    bool locateButton = false,
  }) => 36 + (zoomButtons ? 112 : 0) + (locateButton ? 56 : 0);

  /// Layers drawn bottom to top, filling the map. Widgets implementing
  /// [OsmMapOverlay] (such as `OsmZoomButtons`) are drawn above all others
  /// and receive their taps directly.
  final List<Widget> layers;

  /// Initial camera, zoom limits and enabled interactions.
  final OsmMapOptions options;

  /// Controller to read and move the camera. When `null` the map creates
  /// its own.
  final OsmMapController? controller;

  /// Called for taps, long presses and camera moves. The same events are
  /// available as `OsmMapController.events`.
  final void Function(OsmMapEvent event)? onEvent;

  /// Focus node for keyboard control. When `null` the map creates its own.
  final FocusNode? focusNode;

  /// What screen readers announce for the map, for example "Map of nearby
  /// shops"; `'Map'` when `null`. Screen readers can zoom it with their
  /// increase and decrease gestures.
  final String? semanticLabel;

  @override
  State<OsmMap> createState() => _OsmMapState();
}

// TickerProviderStateMixin (not the Single variant): swapping the
// controller creates a new animator and so a new ticker.
class _OsmMapState extends State<OsmMap> with TickerProviderStateMixin {
  OsmMapController? _ownController;
  FocusNode? _ownFocusNode;
  late OsmMapCameraAnimator _animator;
  late OsmMapGestureHandler _gestures;
  bool _dragging = false;

  OsmMapController get _controller =>
      widget.controller ?? (_ownController ??= OsmMapController());

  FocusNode get _focusNode =>
      widget.focusNode ?? (_ownFocusNode ??= FocusNode(debugLabel: 'OsmMap'));

  @override
  void initState() {
    super.initState();
    _attach(_controller);
  }

  void _attach(OsmMapController controller) {
    _animator = OsmMapCameraAnimator(
      vsync: this,
      read: () => controller.camera,
      write: controller.setCamera,
    );
    controller.attach(
      options: widget.options,
      animator: _animator,
      onEvent: widget.onEvent,
    );
    _gestures = OsmMapGestureHandler(controller);
  }

  @override
  void didUpdateWidget(OsmMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldController = oldWidget.controller ?? _ownController;
    if (oldController != _controller) {
      oldController?.detach(_animator);
      _animator.dispose();
      _attach(_controller);
    } else {
      if (oldWidget.options != widget.options) {
        _controller.updateOptions(widget.options);
      }
      if (oldWidget.onEvent != widget.onEvent) {
        _controller.updateEventCallback(widget.onEvent);
      }
    }
  }

  @override
  void dispose() {
    _controller.detach(_animator);
    _animator.dispose();
    _ownController?.dispose();
    _ownFocusNode?.dispose();
    super.dispose();
  }

  void _setDragging(bool value) {
    if (_dragging != value) setState(() => _dragging = value);
  }

  @override
  Widget build(BuildContext context) {
    final options = widget.options;
    final zoomGestures = options.enablePinchZoom || options.enablePan;
    final canZoom =
        options.enablePinchZoom ||
        options.enableDoubleTapZoom ||
        options.enableScrollWheelZoom;
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        _controller.updateViewportSize(size);
        final content = [
          for (final layer in widget.layers)
            if (layer is! OsmMapOverlay) layer,
        ];
        final overlays = [
          for (final layer in widget.layers)
            if (layer is OsmMapOverlay) layer,
        ];
        return Focus(
          focusNode: _focusNode,
          onKeyEvent: _gestures.onKeyEvent,
          child: ClipRect(
            child: OsmMapScope(
              controller: _controller,
              options: options,
              viewportSize: size,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Semantics(
                    container: true,
                    label: widget.semanticLabel ?? 'Map',
                    onIncrease: canZoom
                        ? () => unawaited(_controller.zoomIn())
                        : null,
                    onDecrease: canZoom
                        ? () => unawaited(_controller.zoomOut())
                        : null,
                    child: Listener(
                      onPointerDown: (_) => _focusNode.requestFocus(),
                      onPointerSignal: _gestures.onPointerSignal,
                      child: MouseRegion(
                        cursor: options.enablePan
                            ? (_dragging
                                  ? SystemMouseCursors.grabbing
                                  : SystemMouseCursors.grab)
                            : MouseCursor.defer,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onScaleStart: zoomGestures
                              ? (details) {
                                  _setDragging(true);
                                  _gestures.onScaleStart(details);
                                }
                              : null,
                          onScaleUpdate: zoomGestures
                              ? _gestures.onScaleUpdate
                              : null,
                          onScaleEnd: zoomGestures
                              ? (details) {
                                  _setDragging(false);
                                  _gestures.onScaleEnd(details);
                                }
                              : null,
                          onTapUp: _gestures.onTapUp,
                          onLongPressStart: _gestures.onLongPressStart,
                          onDoubleTapDown: options.enableDoubleTapZoom
                              ? _gestures.onDoubleTapDown
                              : null,
                          onDoubleTap: options.enableDoubleTapZoom
                              ? _gestures.onDoubleTap
                              : null,
                          child: ColoredBox(
                            color: options.backgroundColor,
                            child: Stack(
                              fit: StackFit.expand,
                              children: content,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  ...overlays,
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
