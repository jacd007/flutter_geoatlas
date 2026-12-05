import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../map/osm_map_controller.dart';
import '../map/osm_map_scope.dart';
import '../ui/osm_default_marker.dart';
import 'osm_marker.dart';
import 'osm_marker_builder.dart';
import 'osm_marker_flow_delegate.dart';
import 'osm_shape_projector.dart';

/// Map layer showing [OsmMarker] widgets. Later markers are drawn on top.
///
/// ```dart
/// OsmMarkerLayer(
///   markers: [
///     for (final shop in shops)
///       OsmMarker(position: shop.position, id: shop.id, data: shop),
///   ],
///   // Same look for every marker without its own builder or child:
///   markerBuilder: (context, marker) => ShopIcon(shop: marker.data as Shop),
///   onMarkerTap: (marker) => openShop(marker.id),
/// )
/// ```
///
/// Only markers on or near the screen are built. Moving the map only
/// repaints them, so builders run when markers enter the screen or the
/// list changes, not every frame.
class OsmMarkerLayer extends StatefulWidget {
  /// Creates the layer.
  const OsmMarkerLayer({
    super.key,
    required this.markers,
    this.markerBuilder,
    this.onMarkerTap,
  });

  /// Markers to show.
  final List<OsmMarker> markers;

  /// Builds the widget of every marker that has no `builder` or `child`.
  /// When `null`, those markers show an [OsmDefaultMarker].
  final OsmMarkerBuilder? markerBuilder;

  /// Called when any marker is tapped, after the marker's own `onTap`.
  final void Function(OsmMarker marker)? onMarkerTap;

  @override
  State<OsmMarkerLayer> createState() => _OsmMarkerLayerState();
}

class _OsmMarkerLayerState extends State<OsmMarkerLayer> {
  OsmMapController? _controller;
  List<OsmMarker> _visible = const [];

  /// Built widget of each marker, so a marker entering the screen does not
  /// rebuild the others. Keyed by marker identity.
  final Map<OsmMarker, Widget> _built = {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = OsmMapScope.of(context).controller;
    if (controller != _controller) {
      _controller?.removeListener(_onCameraChanged);
      _controller = controller..addListener(_onCameraChanged);
    }
    // Builders may depend on inherited widgets (theme, locale...).
    _built.clear();
    _visible = _computeVisible();
  }

  @override
  void didUpdateWidget(OsmMarkerLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.markerBuilder != widget.markerBuilder ||
        oldWidget.onMarkerTap != widget.onMarkerTap) {
      _built.clear();
    }
    if (oldWidget.markers != widget.markers) {
      final current = widget.markers.toSet();
      _built.removeWhere((marker, _) => !current.contains(marker));
      _visible = _computeVisible();
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_onCameraChanged);
    super.dispose();
  }

  void _onCameraChanged() {
    final visible = _computeVisible();
    if (_sameMarkers(visible, _visible)) return;
    // Forget widgets of markers that left, so the cache stays small.
    final kept = visible.toSet();
    _built.removeWhere((marker, _) => !kept.contains(marker));
    setState(() => _visible = visible);
  }

  /// Markers whose widget intersects the screen, plus a margin so markers
  /// are already built when they slide in.
  List<OsmMarker> _computeVisible() {
    final controller = _controller;
    if (controller == null) return const [];
    final size = controller.viewportSize;
    if (size.isEmpty) return widget.markers;
    final camera = controller.camera;
    // Camera values once per call, not per marker.
    final world = camera.worldSize;
    final center = camera.centerPixel;
    final cos = math.cos(camera.rotationRadians);
    final sin = math.sin(camera.rotationRadians);
    final area = (Offset.zero & size).inflate(size.shortestSide * 0.25);
    return [
      for (final marker in widget.markers)
        if ((OsmShapeProjector.pointToScreen(
                      OsmShapeProjector.normalizedPoint(marker.position),
                      world,
                      center,
                      size,
                      cos: cos,
                      sin: sin,
                    ) -
                    marker.anchor.alongSize(marker.size) &
                marker.size)
            .overlaps(area))
          marker,
    ];
  }

  static bool _sameMarkers(List<OsmMarker> a, List<OsmMarker> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i])) return false;
    }
    return true;
  }

  Widget _buildMarker(BuildContext context, OsmMarker marker) =>
      _built[marker] ??= _createMarker(context, marker);

  Widget _createMarker(BuildContext context, OsmMarker marker) {
    final content =
        marker.builder?.call(context, marker) ??
        marker.child ??
        widget.markerBuilder?.call(context, marker) ??
        const OsmDefaultMarker();
    final onLayerTap = widget.onMarkerTap;
    final label = marker.semanticLabel;
    if (marker.onTap == null && onLayerTap == null) {
      return label == null
          ? content
          : Semantics(container: true, label: label, child: content);
    }
    void onTap() {
      marker.onTap?.call();
      onLayerTap?.call(marker);
    }

    return Semantics(
      container: true,
      button: true,
      label: label,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        excludeFromSemantics: true,
        child: content,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Flow(
    delegate: OsmMarkerFlowDelegate(
      controller: OsmMapScope.of(context).controller,
      markers: _visible,
    ),
    children: [
      for (final marker in _visible)
        KeyedSubtree(
          key: marker.id == null
              ? ObjectKey(marker)
              : ValueKey<Object>(marker.id!),
          child: _buildMarker(context, marker),
        ),
    ],
  );
}
