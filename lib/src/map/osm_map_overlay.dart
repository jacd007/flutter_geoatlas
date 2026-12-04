/// Marks a widget in `OsmMap.layers` as an overlay control (buttons,
/// banners, legends) rather than map content.
///
/// Overlays are placed above the map's gesture handling: their taps respond
/// at once instead of waiting for the double-tap timeout, and touching them
/// never pans or zooms the map. Areas of an overlay that are not hit (for
/// example around an aligned button) still let gestures reach the map.
///
/// ```dart
/// class MyLegend extends StatelessWidget implements OsmMapOverlay {
///   ...
/// }
/// ```
abstract interface class OsmMapOverlay {}
