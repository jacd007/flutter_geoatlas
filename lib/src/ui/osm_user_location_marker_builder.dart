import 'package:flutter/widgets.dart';

import '../gps/gps_position.dart';

/// Builds a custom widget for the user position, replacing the default
/// dot. [position] is the latest GPS fix (the widget itself glides
/// smoothly between fixes).
typedef OsmUserLocationMarkerBuilder = Widget Function(
  BuildContext context,
  GpsPosition position,
);
