import 'package:flutter/widgets.dart';

/// A tappable area that shades itself while pressed. The touch feedback of
/// the map controls, built without Material.
class OsmPressable extends StatefulWidget {
  /// Creates the area. A `null` [onTap] makes it inert.
  const OsmPressable({
    super.key,
    required this.onTap,
    required this.pressedColor,
    required this.child,
  });

  /// Called on tap.
  final VoidCallback? onTap;

  /// Shade shown while pressed.
  final Color pressedColor;

  /// Content.
  final Widget child;

  @override
  State<OsmPressable> createState() => _OsmPressableState();
}

class _OsmPressableState extends State<OsmPressable> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: enabled ? (_) => _setPressed(true) : null,
        onTapUp: enabled ? (_) => _setPressed(false) : null,
        onTapCancel: enabled ? () => _setPressed(false) : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 90),
          color: _pressed ? widget.pressedColor : const Color(0x00000000),
          child: widget.child,
        ),
      ),
    );
  }
}
