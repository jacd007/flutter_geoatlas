/// Shapes drawn by [OsmIcon] for the map controls.
enum OsmIconShape {
  /// Plus sign (zoom in).
  plus,

  /// Minus sign (zoom out).
  minus,

  /// Target ring with four ticks: "go to my location".
  locate,

  /// Target ring with a filled center: "following my location".
  locateActive,

  /// Navigation arrow pointing up: "following my location and heading".
  locateHeading,

  /// Compass needle with a filled north half pointing up. `OsmCompassButton`
  /// turns it with the map.
  compass,
}
