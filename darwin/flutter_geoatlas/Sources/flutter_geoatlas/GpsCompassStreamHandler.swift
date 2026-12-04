import CoreLocation
import Foundation

#if os(iOS)
  import Flutter
  import UIKit
#elseif os(macOS)
  import FlutterMacOS
#endif

/// Compass headings from CoreLocation (iOS only; Macs have no compass).
/// Uses true north when a location is available, magnetic north otherwise.
final class GpsCompassStreamHandler: NSObject, FlutterStreamHandler, CLLocationManagerDelegate {
  private var manager: CLLocationManager?
  private var sink: FlutterEventSink?
  private var orientationObserver: NSObjectProtocol?

  static var isAvailable: Bool {
    #if os(iOS)
      return CLLocationManager.headingAvailable()
    #else
      return false
    #endif
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    stop()
    #if os(iOS)
      guard GpsCompassStreamHandler.isAvailable else {
        return FlutterError(code: "UNAVAILABLE", message: "This device has no compass", details: nil)
      }
      let manager = CLLocationManager()
      manager.delegate = self
      manager.headingFilter = 1
      self.manager = manager
      sink = events
      updateHeadingOrientation()
      UIDevice.current.beginGeneratingDeviceOrientationNotifications()
      orientationObserver = NotificationCenter.default.addObserver(
        forName: UIDevice.orientationDidChangeNotification, object: nil, queue: .main
      ) { [weak self] _ in self?.updateHeadingOrientation() }
      manager.startUpdatingHeading()
      return nil
    #else
      return FlutterError(code: "UNAVAILABLE", message: "Macs have no compass", details: nil)
    #endif
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    stop()
    return nil
  }

  private func stop() {
    #if os(iOS)
      manager?.stopUpdatingHeading()
      if let observer = orientationObserver {
        NotificationCenter.default.removeObserver(observer)
        UIDevice.current.endGeneratingDeviceOrientationNotifications()
      }
    #endif
    orientationObserver = nil
    manager?.delegate = nil
    manager = nil
    sink = nil
  }

  #if os(iOS)
    /// Keeps headings relative to the top of the screen.
    private func updateHeadingOrientation() {
      switch UIDevice.current.orientation {
      case .landscapeLeft: manager?.headingOrientation = .landscapeLeft
      case .landscapeRight: manager?.headingOrientation = .landscapeRight
      case .portraitUpsideDown: manager?.headingOrientation = .portraitUpsideDown
      case .portrait: manager?.headingOrientation = .portrait
      default: break  // Face up/down or unknown: keep the last one.
      }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
      // A negative accuracy means the reading is invalid.
      guard newHeading.headingAccuracy >= 0 else { return }
      let isTrue = newHeading.trueHeading >= 0
      sink?([
        "degrees": isTrue ? newHeading.trueHeading : newHeading.magneticHeading,
        "accuracy": newHeading.headingAccuracy,
        "isTrueNorth": isTrue,
      ])
    }
  #endif
}
