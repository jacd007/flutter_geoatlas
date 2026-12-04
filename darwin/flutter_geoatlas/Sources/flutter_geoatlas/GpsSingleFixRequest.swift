import CoreLocation
import Foundation

#if os(iOS)
  import Flutter
#elseif os(macOS)
  import FlutterMacOS
#endif

/// One getCurrentPosition call: waits for the first fix or the timeout.
final class GpsSingleFixRequest: NSObject, CLLocationManagerDelegate {
  private let manager = CLLocationManager()
  private let options: GpsRequestOptions
  private var result: FlutterResult?
  private var timeoutWork: DispatchWorkItem?
  private var onFinished: (() -> Void)?

  init(options: GpsRequestOptions, result: @escaping FlutterResult) {
    self.options = options
    self.result = result
    super.init()
  }

  func start(onFinished: @escaping () -> Void) {
    self.onFinished = onFinished
    manager.delegate = self
    manager.desiredAccuracy = options.desiredAccuracy
    let work = DispatchWorkItem { [weak self] in
      self?.finish(FlutterError(code: "TIMEOUT", message: "No location fix in time", details: nil))
    }
    timeoutWork = work
    DispatchQueue.main.asyncAfter(deadline: .now() + options.timeout, execute: work)
    // startUpdatingLocation rather than requestLocation: the latter waits
    // for the best fix and can take much longer.
    manager.startUpdatingLocation()
  }

  func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    // The first delivery is often a cached fix; only accept fresh ones.
    guard let location = locations.last, -location.timestamp.timeIntervalSinceNow < 10 else { return }
    finish(GpsLocationEncoder.encode(location))
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    guard let clError = error as? CLError else {
      finish(FlutterError(code: "UNAVAILABLE", message: error.localizedDescription, details: nil))
      return
    }
    switch clError.code {
    case .locationUnknown:
      return  // Transient; keep waiting until the timeout.
    case .denied:
      finish(FlutterError(code: "PERMISSION_DENIED", message: "Location permission not granted", details: nil))
    default:
      finish(FlutterError(code: "UNAVAILABLE", message: clError.localizedDescription, details: nil))
    }
  }

  private func finish(_ value: Any) {
    guard let result = result else { return }
    self.result = nil
    timeoutWork?.cancel()
    manager.stopUpdatingLocation()
    manager.delegate = nil
    result(value)
    onFinished?()
    onFinished = nil
  }
}
