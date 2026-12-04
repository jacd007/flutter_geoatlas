/// What caused a camera change.
enum OsmMapMoveSource {
  /// The user: drag, fling, pinch, double tap, mouse wheel or keyboard.
  gesture,

  /// A smooth move started from code (`OsmMapController.animateTo`,
  /// `zoomIn`, `fitBounds`...).
  animation,

  /// An instant move from code (`OsmMapController.moveTo`) or a layer such
  /// as the user location following the device.
  code,
}
