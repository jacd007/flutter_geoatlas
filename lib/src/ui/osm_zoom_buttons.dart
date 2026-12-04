import 'dart:async';

import 'package:flutter/widgets.dart';

import '../map/osm_map_controller.dart';
import '../map/osm_map_overlay.dart';
import '../map/osm_map_scope.dart';
import 'osm_control_colors.dart';
import 'osm_icon.dart';
import 'osm_icon_shape.dart';
import 'osm_pressable.dart';

/// `+` and `-` buttons that zoom the map, in one rounded column. Place it
/// in `OsmMap.layers`; a button greys out at the zoom limit.
///
/// ```dart
/// OsmMap(layers: [tiles, const OsmZoomButtons()]);
///
/// // Cupertino icons (cupertino_ui and cupertino_icons in your app):
/// const OsmZoomButtons(
///   zoomInIcon: Icon(CupertinoIcons.plus),
///   zoomOutIcon: Icon(CupertinoIcons.minus),
/// );
/// ```
///
/// Colors default to [OsmControlColors] for the system light or dark mode.
class OsmZoomButtons extends StatefulWidget implements OsmMapOverlay {
  /// Creates the buttons.
  const OsmZoomButtons({
    super.key,
    this.alignment = Alignment.bottomRight,
    this.padding = const EdgeInsets.fromLTRB(12, 12, 12, 36),
    this.width = 44,
    this.zoomInIcon = const OsmIcon(OsmIconShape.plus),
    this.zoomOutIcon = const OsmIcon(OsmIconShape.minus),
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

  /// Icon color; defaults to [OsmControlColors.foreground].
  final Color? iconColor;

  /// Background color; defaults to [OsmControlColors.background].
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
    final colors = OsmControlColors.of(context);
    final width = widget.width;
    final foreground = widget.iconColor ?? colors.foreground;

    Widget half({
      required Widget icon,
      required String label,
      required VoidCallback? onTap,
    }) => Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      child: OsmPressable(
        onTap: onTap,
        pressedColor: colors.pressedOverlay,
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
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: widget.backgroundColor ?? colors.background,
            borderRadius: BorderRadius.circular(width / 2),
            boxShadow: const [
              BoxShadow(
                color: Color(0x40000000),
                blurRadius: 4,
                offset: Offset(0, 1.5),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(width / 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                half(
                  icon: widget.zoomInIcon,
                  label: 'Zoom in',
                  onTap: _canZoomIn
                      ? () => unawaited(controller.zoomIn())
                      : null,
                ),
                Container(
                  width: width * 0.6,
                  height: 1,
                  color: foreground.withValues(alpha: 0.12),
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
      ),
    );
  }
}
