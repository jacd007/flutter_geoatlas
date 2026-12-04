import 'dart:async';

import 'package:flutter/material.dart';

import '../map/osm_map_controller.dart';
import '../map/osm_map_overlay.dart';
import '../map/osm_map_scope.dart';

/// `+` and `-` buttons that zoom the map, in one rounded column. Place it
/// in `OsmMap.layers`; a button greys out at the zoom limit.
///
/// ```dart
/// OsmMap(layers: [tiles, const OsmZoomButtons()]);
///
/// // Cupertino look (add the cupertino_icons package to your app):
/// const OsmZoomButtons(
///   zoomInIcon: Icon(CupertinoIcons.plus),
///   zoomOutIcon: Icon(CupertinoIcons.minus),
/// );
/// ```
///
/// Colors default to the app [Theme], so dark mode works on its own.
class OsmZoomButtons extends StatefulWidget implements OsmMapOverlay {
  /// Creates the buttons.
  const OsmZoomButtons({
    super.key,
    this.alignment = Alignment.bottomRight,
    this.padding = const EdgeInsets.fromLTRB(12, 12, 12, 36),
    this.width = 44,
    this.zoomInIcon = const Icon(Icons.add),
    this.zoomOutIcon = const Icon(Icons.remove),
    this.iconColor,
    this.backgroundColor,
  });

  /// Corner of the map.
  final AlignmentGeometry alignment;

  /// Space between the buttons and the map edge. The default bottom margin
  /// keeps the tile attribution visible.
  final EdgeInsetsGeometry padding;

  /// Width of the column (each button is square).
  final double width;

  /// Icon of the zoom-in button.
  final Widget zoomInIcon;

  /// Icon of the zoom-out button.
  final Widget zoomOutIcon;

  /// Icon color; defaults to the theme's on-surface color.
  final Color? iconColor;

  /// Background color; defaults to the theme's surface color.
  final Color? backgroundColor;

  @override
  State<OsmZoomButtons> createState() => _OsmZoomButtonsState();
}

class _OsmZoomButtonsState extends State<OsmZoomButtons> {
  OsmMapController? _controller;
  bool _canZoomIn = true;
  bool _canZoomOut = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = OsmMapScope.of(context).controller;
    if (controller != _controller) {
      _controller?.removeListener(_onCamera);
      _controller = controller..addListener(_onCamera);
    }
    _updateLimits(rebuild: false);
  }

  @override
  void dispose() {
    _controller?.removeListener(_onCamera);
    super.dispose();
  }

  // Rebuilds only when a button becomes enabled or disabled, not on every
  // camera frame.
  void _onCamera() => _updateLimits(rebuild: true);

  void _updateLimits({required bool rebuild}) {
    final controller = _controller;
    if (controller == null) return;
    final options = controller.options;
    final canZoomIn = controller.zoom < options.maxZoom;
    final canZoomOut = controller.zoom > options.minZoom;
    if (canZoomIn == _canZoomIn && canZoomOut == _canZoomOut) return;
    if (rebuild) {
      setState(() {
        _canZoomIn = canZoomIn;
        _canZoomOut = canZoomOut;
      });
    } else {
      _canZoomIn = canZoomIn;
      _canZoomOut = canZoomOut;
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = OsmMapScope.of(context).controller;
    final colors = Theme.of(context).colorScheme;
    final width = widget.width;
    final foreground = widget.iconColor ?? colors.onSurface;

    Widget half({
      required Widget icon,
      required String label,
      required VoidCallback? onTap,
    }) => Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: SizedBox.square(
          dimension: width,
          child: IconTheme.merge(
            data: IconThemeData(
              size: width * 0.5,
              color: onTap != null
                  ? foreground
                  : foreground.withValues(alpha: 0.38),
            ),
            child: Center(child: icon),
          ),
        ),
      ),
    );

    return Align(
      alignment: widget.alignment,
      child: Padding(
        padding: widget.padding,
        child: Material(
          color: widget.backgroundColor ?? colors.surface,
          elevation: 3,
          shadowColor: const Color(0x66000000),
          borderRadius: BorderRadius.circular(width / 2),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              half(
                icon: widget.zoomInIcon,
                label: 'Zoom in',
                onTap: _canZoomIn ? () => unawaited(controller.zoomIn()) : null,
              ),
              SizedBox(
                width: width * 0.6,
                child: Divider(
                  height: 1,
                  thickness: 1,
                  color: foreground.withValues(alpha: 0.12),
                ),
              ),
              half(
                icon: widget.zoomOutIcon,
                label: 'Zoom out',
                onTap: _canZoomOut
                    ? () => unawaited(controller.zoomOut())
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
