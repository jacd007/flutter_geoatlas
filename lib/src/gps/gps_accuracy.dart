/// How precise a location fix should be. Higher accuracy uses more battery.
///
/// Each platform maps these levels to its own settings, for example
/// `kCLLocationAccuracyBest` on iOS or the GPS provider on Android.
enum GpsAccuracy {
  /// About 3 km. Cell towers or IP only.
  lowest,

  /// About 1 km.
  low,

  /// About 100 m. Wi-Fi and cell towers.
  medium,

  /// About 10 m. Uses the GPS receiver when available.
  high,

  /// Best the device can do, for navigation. Highest battery use.
  best;

  /// Whether this level asks for the GPS receiver rather than network
  /// positioning.
  bool get isPrecise => index >= high.index;
}
