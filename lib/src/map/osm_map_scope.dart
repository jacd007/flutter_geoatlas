import 'package:flutter/widgets.dart';

import 'osm_map_controller.dart';
import 'osm_map_options.dart';

/// Gives layers access to the map they are drawn in.
///
/// Every widget inside `OsmMap.layers` can call [OsmMapScope.of] to get the
/// controller (current camera, coordinate/screen conversion) and the map
/// size. Custom layers use it to place their content.
class OsmMapScope extends InheritedWidget {
  /// Created by `OsmMap`.
  const OsmMapScope({
    super.key,
    required this.controller,
    required this.options,
    required this.viewportSize,
    required super.child,
  });

  /// Controller of the enclosing map.
  final OsmMapController controller;

  /// Options of the enclosing map.
  final OsmMapOptions options;

  /// Size of the map on screen.
  final Size viewportSize;

  /// The scope of the nearest enclosing `OsmMap`.
  ///
  /// Throws a [FlutterError] when used outside a map.
  static OsmMapScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<OsmMapScope>();
    if (scope == null) {
      throw FlutterError(
        'OsmMapScope.of() was called outside an OsmMap.\n'
        'Map layers must be placed in OsmMap.layers.',
      );
    }
    return scope;
  }

  /// The scope of the nearest enclosing `OsmMap`, or `null` outside a map.
  static OsmMapScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<OsmMapScope>();

  @override
  bool updateShouldNotify(OsmMapScope oldWidget) =>
      controller != oldWidget.controller ||
      options != oldWidget.options ||
      viewportSize != oldWidget.viewportSize;
}
