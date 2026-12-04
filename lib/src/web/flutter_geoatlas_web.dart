import 'package:flutter_web_plugins/flutter_web_plugins.dart';

import '../gps/platform/gps_platform.dart';
import '../gps/platform/gps_web_platform.dart';

/// Web registration entry point, called by Flutter's generated plugin
/// registrant. Apps never call it directly.
abstract final class FlutterGeoatlasWeb {
  /// Installs the browser implementation.
  static void registerWith(Registrar registrar) {
    GpsPlatform.instance = GpsWebPlatform();
  }
}
