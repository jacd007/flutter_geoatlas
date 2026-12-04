import CoreLocation
import Foundation

#if os(iOS)
  import Flutter
#elseif os(macOS)
  import FlutterMacOS
#endif

/// Checks and requests "when in use" location authorization.
final class GpsPermissionBridge: NSObject, CLLocationManagerDelegate {
  private let manager = CLLocationManager()
  private var pendingResults: [FlutterResult] = []

  override init() {
    super.init()
    manager.delegate = self
  }

  var isGranted: Bool {
    let status = currentStatus()
    return status == "granted" || status == "grantedApproximate"
  }

  /// "granted", "grantedApproximate", "denied" or "deniedForever".
  func currentStatus() -> String {
    switch manager.authorizationStatus {
    case .notDetermined:
      return "denied"
    case .denied, .restricted:
      // Apple shows the dialog only once; after that only Settings can
      // change it.
      return "deniedForever"
    default:
      return manager.accuracyAuthorization == .reducedAccuracy ? "grantedApproximate" : "granted"
    }
  }

  func request(result: @escaping FlutterResult) {
    guard manager.authorizationStatus == .notDetermined else {
      result(currentStatus())
      return
    }
    guard hasUsageDescription() else {
      result(
        FlutterError(
          code: "MISSING_USAGE_DESCRIPTION",
          message: "Info.plist has no location usage description",
          details: nil))
      return
    }
    pendingResults.append(result)
    manager.requestWhenInUseAuthorization()
  }

  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    // Also called right after creation; only a real answer resolves.
    guard manager.authorizationStatus != .notDetermined, !pendingResults.isEmpty else { return }
    let status = currentStatus()
    let results = pendingResults
    pendingResults.removeAll()
    results.forEach { $0(status) }
  }

  private func hasUsageDescription() -> Bool {
    // iOS only honors the "when in use" key; macOS also accepts the
    // generic one. With the wrong key the system silently never answers.
    #if os(iOS)
      let keys = ["NSLocationWhenInUseUsageDescription"]
    #else
      let keys = ["NSLocationWhenInUseUsageDescription", "NSLocationUsageDescription"]
    #endif
    return keys.contains { key in
      guard let text = Bundle.main.object(forInfoDictionaryKey: key) as? String else { return false }
      return !text.isEmpty
    }
  }
}
