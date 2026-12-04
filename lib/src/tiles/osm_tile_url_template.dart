import 'package:flutter/foundation.dart' show immutable, listEquals;

import '../projection/osm_tile_coordinates.dart';

/// A validated tile URL template such as
/// `https://tile.openstreetmap.org/{z}/{x}/{y}.png`.
///
/// Validation happens once, when the template is created, and rejects
/// anything that could send requests somewhere unexpected:
///
/// * must start with `https://` (plain `http://` only with
///   `allowInsecureHttp`); no backslashes, spaces or control characters,
/// * no user credentials or fragments; the host and port must be the same
///   for every tile,
/// * only the placeholders `{z}`, `{x}`, `{y}`, `{s}` (subdomain, allowed in
///   the host) and `{r}` (retina suffix),
/// * subdomains must be valid DNS labels (and not only digits).
///
/// Expanded values are integers or validated subdomains, so a tile request
/// can never change the host or path structure.
@immutable
final class OsmTileUrlTemplate {
  const OsmTileUrlTemplate._(this.template, this.subdomains);

  /// Validates [template]. Throws an [ArgumentError] explaining the problem
  /// when it is not acceptable.
  factory OsmTileUrlTemplate.parse(
    String template, {
    List<String> subdomains = const [],
    bool allowInsecureHttp = false,
  }) {
    final trimmed = template.trim();
    Never reject(String reason) =>
        throw ArgumentError.value(template, 'urlTemplate', reason);

    // Backslashes are read as "/" by URL parsers, which would let a
    // template hide tile values in the host; control characters and spaces
    // have no place in a URL either.
    if (trimmed.contains(r'\') ||
        trimmed.codeUnits.any((unit) => unit <= 0x20 || unit == 0x7F)) {
      reject('must not contain backslashes, spaces or control characters');
    }
    final lower = trimmed.toLowerCase();
    final String prefix;
    if (lower.startsWith('https://')) {
      prefix = 'https://';
    } else if (lower.startsWith('http://') && allowInsecureHttp) {
      prefix = 'http://';
    } else {
      reject('must start with https:// (http:// only with allowInsecureHttp)');
    }

    final placeholders = _placeholder
        .allMatches(trimmed)
        .map((match) => match.group(1)!)
        .toSet();
    final unknown = placeholders.difference(_allowed);
    if (unknown.isNotEmpty) {
      reject(
        'unknown placeholder {${unknown.first}}; allowed: {z} {x} {y} {s} {r}',
      );
    }
    for (final required in const ['z', 'x', 'y']) {
      if (!placeholders.contains(required)) {
        reject('missing the {$required} placeholder');
      }
    }
    final withoutPlaceholders = trimmed.replaceAll(_placeholder, '');
    if (withoutPlaceholders.contains('{') ||
        withoutPlaceholders.contains('}')) {
      reject('unbalanced braces');
    }
    if (placeholders.contains('s') && subdomains.isEmpty) {
      throw ArgumentError.value(
        subdomains,
        'subdomains',
        'required when the template uses {s}',
      );
    }
    for (final subdomain in subdomains) {
      if (!_dnsLabel.hasMatch(subdomain) || _digitsOnly.hasMatch(subdomain)) {
        throw ArgumentError.value(
          subdomain,
          'subdomains',
          'must be a DNS label: letters, digits and inner hyphens, '
              'not only digits',
        );
      }
    }

    // The authority (host and optional port) is everything up to the
    // first "/", "?" or "#" after the scheme. Only {s} may appear there,
    // and it may not be the whole host.
    final rest = trimmed.substring(prefix.length);
    final authorityEnd = rest.indexOf(RegExp('[/?#]'));
    final authority = authorityEnd < 0 ? rest : rest.substring(0, authorityEnd);
    if (authority.contains('@')) reject('must not contain credentials');
    final authorityPlaceholders = _placeholder
        .allMatches(authority)
        .map((match) => match.group(1))
        .toSet();
    if (authorityPlaceholders.any((name) => name != 's')) {
      reject('only {s} may appear in the host');
    }
    final hostPart = authority.split(':').first.replaceAll('{s}', '');
    if (hostPart.replaceAll('.', '').isEmpty) {
      reject('the host must not be only {s}');
    }

    // Final check on real expansions: two different tiles must reach the
    // same host and port for every subdomain.
    final candidates = subdomains.isEmpty ? const ['a'] : subdomains;
    for (final subdomain in candidates) {
      final first = _expand(trimmed, subdomain, 0, 0, 0);
      final second = _expand(trimmed, subdomain, 7, 81, 93);
      if (first == null || second == null) reject('not a valid URL');
      if (first.scheme.toLowerCase() != prefix.replaceAll('://', '') ||
          first.host.isEmpty ||
          first.host != second.host ||
          first.port != second.port ||
          first.userInfo.isNotEmpty) {
        reject('tile values must not change the host or port');
      }
      if (first.hasFragment) reject('must not contain a fragment (#)');
    }
    return OsmTileUrlTemplate._(trimmed, List.unmodifiable(subdomains));
  }

  static Uri? _expand(String template, String subdomain, int z, int x, int y) =>
      Uri.tryParse(
        template
            .replaceAll('{s}', subdomain)
            .replaceAll('{z}', '$z')
            .replaceAll('{x}', '$x')
            .replaceAll('{y}', '$y')
            .replaceAll('{r}', ''),
      );

  static final RegExp _placeholder = RegExp(r'\{([^{}]*)\}');
  static final RegExp _dnsLabel = RegExp(
    r'^[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?$',
  );
  static final RegExp _digitsOnly = RegExp(r'^[0-9]+$');
  static const Set<String> _allowed = {'z', 'x', 'y', 's', 'r'};

  /// The validated template text.
  final String template;

  /// Subdomains that replace `{s}`, chosen per tile.
  final List<String> subdomains;

  /// URL of [tile] (its column is wrapped into range first). [retinaSuffix]
  /// replaces `{r}`, for example `@2x`.
  Uri urlFor(OsmTileCoordinates tile, {String retinaSuffix = ''}) {
    final t = tile.wrapped();
    var url = template
        .replaceAll('{z}', '${t.z}')
        .replaceAll('{x}', '${t.x}')
        .replaceAll('{y}', '${t.y}')
        .replaceAll('{r}', retinaSuffix);
    if (subdomains.isNotEmpty) {
      // Deterministic choice so the same tile always hits the same cache.
      url = url.replaceAll('{s}', subdomains[(t.x + t.y) % subdomains.length]);
    }
    return Uri.parse(url);
  }

  @override
  bool operator ==(Object other) =>
      other is OsmTileUrlTemplate &&
      other.template == template &&
      listEquals(other.subdomains, subdomains);

  @override
  int get hashCode => Object.hash(template, Object.hashAll(subdomains));

  @override
  String toString() => template;
}
