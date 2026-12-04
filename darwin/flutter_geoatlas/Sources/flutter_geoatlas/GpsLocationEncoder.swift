import CoreLocation

/// Converts a CLLocation into the map format decoded by Dart's
/// GpsPositionCodec. CoreLocation marks unknown values as negative; they are
/// left out.
enum GpsLocationEncoder {
  static func encode(_ location: CLLocation) -> [String: Any] {
    var map: [String: Any] = [
      "latitude": location.coordinate.latitude,
      "longitude": location.coordinate.longitude,
      "timestampMs": (location.timestamp.timeIntervalSince1970 * 1000).rounded(),
      "isMocked": location.sourceInformation?.isSimulatedBySoftware ?? false,
    ]
    if location.horizontalAccuracy >= 0 { map["accuracy"] = location.horizontalAccuracy }
    if location.verticalAccuracy > 0 {
      map["altitude"] = location.altitude
      map["altitudeAccuracy"] = location.verticalAccuracy
    }
    if location.course >= 0 { map["heading"] = location.course }
    if location.courseAccuracy > 0 { map["headingAccuracy"] = location.courseAccuracy }
    if location.speed >= 0 { map["speed"] = location.speed }
    if location.speedAccuracy > 0 { map["speedAccuracy"] = location.speedAccuracy }
    return map
  }
}
