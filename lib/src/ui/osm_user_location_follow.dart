/// Whether the map keeps the user's position centered.
enum OsmUserLocationFollow {
  /// Never moves the map.
  never,

  /// Centers the map on the first position, then leaves it alone.
  once,

  /// Centers the map on every new position.
  always,
}
