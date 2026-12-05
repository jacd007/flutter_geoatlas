import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';

/// Builds the default User-Agent for tile requests from the app id, as the
/// OpenStreetMap tile usage policy requires.
abstract final class OsmUserAgent {
  /// Identifies this library in the User-Agent.
  static const String libraryToken =
      'flutter_geoatlas/0.1.2 (+https://pub.dev/packages/flutter_geoatlas)';

  static const MethodChannel _channel = MethodChannel(
    'flutter_geoatlas/methods',
  );
  static final RegExp _unsafe = RegExp(r'[^A-Za-z0-9._-]');
  static Future<String>? _cached;

  /// `<app id> flutter_geoatlas/<version> (+url)`, where the app id is the
  /// Android package name or the iOS/macOS bundle id. Computed once.
  static Future<String> resolve() => _cached ??= _build();

  /// Forgets the computed value. For tests.
  @visibleForTesting
  static void reset() => _cached = null;

  static Future<String> _build() async {
    String? appId;
    try {
      appId = await _channel.invokeMethod<String>('getAppIdentifier');
    } on Object {
      appId = null;
    }
    final safe = (appId ?? '').replaceAll(_unsafe, '');
    final trimmed = safe.length > 100 ? safe.substring(0, 100) : safe;
    return trimmed.isEmpty ? libraryToken : '$trimmed $libraryToken';
  }
}
