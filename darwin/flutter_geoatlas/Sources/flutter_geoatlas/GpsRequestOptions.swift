import CoreLocation

/// Arguments received from Dart, validated and clamped so malformed input
/// can never reach CoreLocation.
struct GpsRequestOptions {
  let desiredAccuracy: CLLocationAccuracy
  let timeout: TimeInterval
  let distanceFilter: CLLocationDistance

  init(arguments: Any?) {
    let map = arguments as? [String: Any] ?? [:]
    switch map["accuracy"] as? String {
    case "lowest": desiredAccuracy = kCLLocationAccuracyThreeKilometers
    case "low": desiredAccuracy = kCLLocationAccuracyKilometer
    case "medium": desiredAccuracy = kCLLocationAccuracyHundredMeters
    case "best": desiredAccuracy = kCLLocationAccuracyBestForNavigation
    default: desiredAccuracy = kCLLocationAccuracyBest
    }
    let timeoutMs = GpsRequestOptions.number(map["timeoutMs"], fallback: 20_000)
    timeout = min(max(timeoutMs, 1_000), 600_000) / 1_000
    let filter = GpsRequestOptions.number(map["distanceFilterMeters"], fallback: 0)
    distanceFilter = filter <= 0 ? kCLDistanceFilterNone : min(filter, 100_000)
  }

  private static func number(_ value: Any?, fallback: Double) -> Double {
    guard let number = (value as? NSNumber)?.doubleValue, number.isFinite else { return fallback }
    return number
  }
}
