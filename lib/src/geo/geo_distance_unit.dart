/// Units for distances returned by `GeoCalculator`.
enum GeoDistanceUnit {
  /// Meters (the base unit).
  meters(1),

  /// Kilometers.
  kilometers(1000),

  /// International miles.
  miles(1609.344),

  /// Nautical miles.
  nauticalMiles(1852),

  /// International feet.
  feet(0.3048);

  const GeoDistanceUnit(this.metersPerUnit);

  /// How many meters one unit is worth.
  final double metersPerUnit;

  /// Converts [meters] into this unit.
  double fromMeters(double meters) => meters / metersPerUnit;

  /// Converts [value], expressed in this unit, into meters.
  double toMeters(double value) => value * metersPerUnit;
}
