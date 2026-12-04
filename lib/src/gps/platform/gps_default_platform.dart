import 'gps_method_channel_platform.dart';
import 'gps_platform.dart';

/// Picks the default [GpsPlatform] on native platforms (Android, iOS,
/// macOS). The web build uses `gps_default_platform_web.dart` instead.
abstract final class GpsDefaultPlatform {
  /// Creates the native implementation.
  static GpsPlatform create() => GpsMethodChannelPlatform();
}
