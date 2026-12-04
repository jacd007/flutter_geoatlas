import CoreLocation
import Foundation

#if os(iOS)
  import Flutter
#elseif os(macOS)
  import FlutterMacOS
#endif

/// Continuous updates for the Dart stream. One active stream at a time.
/// The minimum interval is applied on the Dart side; CoreLocation has none.
final class GpsPositionStreamHandler: NSObject, FlutterStreamHandler, CLLocationManagerDelegate {
  private var manager: CLLocationManager?
  private var sink: FlutterEventSink?

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    stop()
    let options = GpsRequestOptions(arguments: arguments)
    let manager = CLLocationManager()
    manager.delegate = self
    manager.desiredAccuracy = options.desiredAccuracy
    manager.distanceFilter = options.distanceFilter
    self.manager = manager
    sink = events
    manager.startUpdatingLocation()
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    stop()
    return nil
  }

  private func stop() {
    manager?.stopUpdatingLocation()
    manager?.delegate = nil
    manager = nil
    sink = nil
  }

  func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    for location in locations {
      sink?(GpsLocationEncoder.encode(location))
    }
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    guard let clError = error as? CLError else {
      sink?(FlutterError(code: "UNAVAILABLE", message: error.localizedDescription, details: nil))
      return
    }
    switch clError.code {
    case .locationUnknown:
      return  // Transient; CoreLocation keeps trying.
    case .denied:
      sink?(FlutterError(code: "PERMISSION_DENIED", message: "Location permission not granted", details: nil))
    default:
      sink?(FlutterError(code: "UNAVAILABLE", message: clError.localizedDescription, details: nil))
    }
  }

  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    switch manager.authorizationStatus {
    case .denied, .restricted:
      sink?(FlutterError(code: "PERMISSION_DENIED", message: "Location permission revoked", details: nil))
    default:
      break
    }
  }
}
