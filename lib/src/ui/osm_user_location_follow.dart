/// Whether the map keeps the user's position centered.
enum OsmUserLocationFollow {
  /// Never moves the map.
  never,

  /// Centers the map on the first position, then leaves it alone.
  once,

  /// Centers the map on every new position.
  always,

  /// Centers the map on every new position and turns it so the direction
  /// the user faces points up, like a navigation app.
  ///
  /// Sets `OsmMapController.isFollowingHeading`; twisting the map, an
  /// `OsmCompassButton` tap or `OsmMapController.resetNorth` turns the
  /// rotation off, and an `OsmLocateButton` with `headingMode` turns it
  /// back on. Rotating the map from code (`OsmMapController.moveTo` or
  /// `animateTo` with a rotation) does not: the next heading overrides it.
  ///
  /// The heading comes from `OsmUserLocationLayer.headingStream` when set,
  /// otherwise the compass, otherwise the GPS direction of travel (known
  /// only while moving). Without any of them the map keeps its rotation.
  alwaysWithHeading,
}
