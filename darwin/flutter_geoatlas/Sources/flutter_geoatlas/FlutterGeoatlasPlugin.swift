import CoreLocation

#if os(iOS)
  import Flutter
  import UIKit
#elseif os(macOS)
  import AppKit
  import FlutterMacOS
#endif

/// Entry point of flutter_geoatlas on iOS and macOS.
public class FlutterGeoatlasPlugin: NSObject, FlutterPlugin {
  private let permissions = GpsPermissionBridge()
  private let streamHandler = GpsPositionStreamHandler()
  private let compassHandler = GpsCompassStreamHandler()
  private var activeRequests: [ObjectIdentifier: GpsSingleFixRequest] = [:]

  public static func register(with registrar: FlutterPluginRegistrar) {
    #if os(iOS)
      let messenger = registrar.messenger()
    #else
      let messenger = registrar.messenger
    #endif
    let instance = FlutterGeoatlasPlugin()
    let methods = FlutterMethodChannel(name: "flutter_geoatlas/methods", binaryMessenger: messenger)
    registrar.addMethodCallDelegate(instance, channel: methods)
    let updates = FlutterEventChannel(name: "flutter_geoatlas/gps_updates", binaryMessenger: messenger)
    updates.setStreamHandler(instance.streamHandler)
    let compass = FlutterEventChannel(name: "flutter_geoatlas/compass", binaryMessenger: messenger)
    compass.setStreamHandler(instance.compassHandler)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "isLocationServiceEnabled":
      // Apple warns against calling this on the main thread.
      DispatchQueue.global(qos: .userInitiated).async {
        let enabled = CLLocationManager.locationServicesEnabled()
        DispatchQueue.main.async { result(enabled) }
      }
    case "checkPermission":
      result(permissions.currentStatus())
    case "requestPermission":
      permissions.request(result: result)
    case "getCurrentPosition":
      getCurrentPosition(GpsRequestOptions(arguments: call.arguments), result: result)
    case "getLastKnownPosition":
      result(lastKnownPosition())
    case "isCompassAvailable":
      result(GpsCompassStreamHandler.isAvailable)
    case "getAppIdentifier":
      result(Bundle.main.bundleIdentifier)
    case "getOfflineDirectory":
      result(offlineDirectory())
    case "openAppSettings":
      openSettings(appPage: true, result: result)
    case "openLocationSettings":
      openSettings(appPage: false, result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func getCurrentPosition(_ options: GpsRequestOptions, result: @escaping FlutterResult) {
    guard permissions.isGranted else {
      result(FlutterError(code: "PERMISSION_DENIED", message: "Location permission not granted", details: nil))
      return
    }
    let request = GpsSingleFixRequest(options: options, result: result)
    let key = ObjectIdentifier(request)
    activeRequests[key] = request
    request.start { [weak self] in self?.activeRequests[key] = nil }
  }

  private func lastKnownPosition() -> [String: Any]? {
    guard permissions.isGranted, let location = CLLocationManager().location else { return nil }
    return GpsLocationEncoder.encode(location)
  }

  private func openSettings(appPage: Bool, result: @escaping FlutterResult) {
    #if os(iOS)
      // iOS cannot deep-link to Location Services; the app page is the
      // closest place, and it has the app's location switch.
      guard let url = URL(string: UIApplication.openSettingsURLString) else {
        result(false)
        return
      }
      UIApplication.shared.open(url) { opened in result(opened) }
    #else
      let address = "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices"
      guard let url = URL(string: address) else {
        result(false)
        return
      }
      result(NSWorkspace.shared.open(url))
    #endif
  }

  /// Application Support folder for offline tiles: kept until the app is
  /// removed, unlike Caches or tmp, and excluded from backups. On macOS
  /// without a sandbox the folder is shared by all apps, so it is namespaced
  /// by bundle id.
  private func offlineDirectory() -> String? {
    guard
      let base = FileManager.default.urls(
        for: .applicationSupportDirectory, in: .userDomainMask
      ).first
    else { return nil }
    var url = base
      .appendingPathComponent(Bundle.main.bundleIdentifier ?? "flutter_geoatlas", isDirectory: true)
      .appendingPathComponent("flutter_geoatlas_offline", isDirectory: true)
    do {
      try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
      var values = URLResourceValues()
      values.isExcludedFromBackup = true
      try url.setResourceValues(values)
    } catch {
      return nil
    }
    return url.path
  }
}
