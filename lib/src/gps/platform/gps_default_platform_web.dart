import 'gps_platform.dart';
import 'gps_web_platform.dart';

/// Picks the default [GpsPlatform] on the web.
abstract final class GpsDefaultPlatform {
  /// Creates the browser implementation.
  static GpsPlatform create() => GpsWebPlatform();
}
