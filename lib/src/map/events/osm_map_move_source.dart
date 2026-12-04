/// What caused a camera change.
enum OsmMapMoveSource {
  /// The user: drag, fling, pinch, double tap, mouse wheel or keyboard.
  gesture,

  /// A smooth move started from code or a layer (`OsmMapController.animateTo`,
  /// `zoomIn`, `fitBounds`...).
  animation,

  /// An instant move from code (`OsmMapController.moveTo`,
  /// `fitBounds(animate: false)`) or the user location layer's first
  /// centering.
  code,
}
