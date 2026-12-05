import 'package:flutter/foundation.dart' show immutable;

import '../projection/osm_tile_coordinates.dart';
import 'osm_tile_url_template.dart';

/// Where map tiles come from and how to request them.
///
/// ```dart
/// // The public OpenStreetMap server:
/// OsmTileServer.openStreetMap();
///
/// // Any other slippy-map server:
/// OsmTileServer(
///   urlTemplate: 'https://{s}.tiles.example.com/{z}/{x}/{y}.png',
///   subdomains: const ['a', 'b', 'c'],
///   attribution: '© Example, © OpenStreetMap contributors',
/// );
/// ```
///
/// The template is validated immediately; see [OsmTileUrlTemplate] for the
/// rules. Throws an [ArgumentError] when it is not acceptable.
@immutable
final class OsmTileServer {
  /// Creates a server description.
  OsmTileServer({
    required String urlTemplate,
    List<String> subdomains = const [],
    this.minZoom = 0,
    this.maxZoom = 19,
    this.attribution,
    String? userAgent,
    this.retinaSuffix = '',
    bool allowInsecureHttp = false,
  }) : template = OsmTileUrlTemplate.parse(
         urlTemplate,
         subdomains: subdomains,
         allowInsecureHttp: allowInsecureHttp,
       ),
       userAgent = _validatedUserAgent(userAgent) {
    if (minZoom < 0 ||
        maxZoom > OsmTileCoordinates.maxZoom ||
        minZoom > maxZoom) {
      throw ArgumentError(
        'Zoom range must be within 0..${OsmTileCoordinates.maxZoom} '
        'with minZoom <= maxZoom',
      );
    }
    if (!const {'', '@2x'}.contains(retinaSuffix)) {
      throw ArgumentError.value(
        retinaSuffix,
        'retinaSuffix',
        "must be '' or '@2x'",
      );
    }
  }

  /// The public OpenStreetMap tile server.
  ///
  /// Its usage policy (https://operations.osmfoundation.org/policies/tiles/)
  /// requires a User-Agent that identifies your app; by default one is built
  /// from your app id (package name or bundle id). The attribution
  /// "© OpenStreetMap contributors" must stay visible, which `OsmTileLayer`
  /// does by default. For heavy use, run or rent your own tile server.
  factory OsmTileServer.openStreetMap({String? userAgent}) => OsmTileServer(
    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    maxZoom: 19,
    attribution: '© OpenStreetMap contributors',
    userAgent: userAgent,
  );

  /// Validated URL template.
  final OsmTileUrlTemplate template;

  /// Lowest zoom the server provides. Below about `minZoom - 1.5` the map
  /// shows no tiles from this server (only the background) instead of
  /// thousands of shrunk ones.
  final int minZoom;

  /// Highest zoom the server provides. Deeper zooms enlarge these tiles.
  final int maxZoom;

  /// Text that must be shown on the map, or `null` when none is needed.
  final String? attribution;

  /// User-Agent sent with tile requests, or `null` to build one from the app
  /// id. Browsers ignore it and send their own.
  final String? userAgent;

  /// Text replacing `{r}`: `''` or `'@2x'` for high-resolution tiles.
  final String retinaSuffix;

  /// URL of [tile].
  Uri urlFor(OsmTileCoordinates tile) =>
      template.urlFor(tile, retinaSuffix: retinaSuffix);

  /// Prefix of the cache keys of this server's tiles.
  String get cacheKey =>
      '${template.template}|${template.subdomains.join(',')}|$retinaSuffix';

  static String? _validatedUserAgent(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    // Printable ASCII only: blocks header injection (CR/LF) and junk.
    if (trimmed.isEmpty ||
        trimmed.length > 256 ||
        trimmed.codeUnits.any((unit) => unit < 0x20 || unit > 0x7E)) {
      throw ArgumentError.value(
        value,
        'userAgent',
        'must be 1-256 printable ASCII characters',
      );
    }
    return trimmed;
  }

  @override
  bool operator ==(Object other) =>
      other is OsmTileServer &&
      other.template == template &&
      other.minZoom == minZoom &&
      other.maxZoom == maxZoom &&
      other.attribution == attribution &&
      other.userAgent == userAgent &&
      other.retinaSuffix == retinaSuffix;

  @override
  int get hashCode => Object.hash(
    template,
    minZoom,
    maxZoom,
    attribution,
    userAgent,
    retinaSuffix,
  );

  @override
  String toString() => 'OsmTileServer($template)';
}
