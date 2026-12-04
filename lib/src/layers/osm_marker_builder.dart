import 'package:flutter/widgets.dart';

import 'osm_marker.dart';

/// Builds the widget shown for [marker]. Used by `OsmMarker.builder` and
/// `OsmMarkerLayer.markerBuilder`.
typedef OsmMarkerBuilder = Widget Function(
  BuildContext context,
  OsmMarker marker,
);
