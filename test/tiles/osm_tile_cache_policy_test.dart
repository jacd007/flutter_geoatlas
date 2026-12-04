@TestOn('vm')
library;

// Internal class, tested directly.
import 'package:flutter_geoatlas/src/tiles/osm_tile_cache_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.utc(2026, 12, 3, 12);

  DateTime? expires({String? cacheControl, String? expires}) =>
      OsmTileCachePolicy.expiresAt(
        now: now,
        cacheControl: cacheControl,
        expires: expires,
      );

  test('uses max-age', () {
    expect(
      expires(cacheControl: 'public, max-age=86400'),
      now.add(const Duration(days: 1)),
    );
  });

  test('no-store forbids storing', () {
    expect(expires(cacheControl: 'no-store'), isNull);
  });

  test('no-cache and tiny max-age use the minimum lifetime', () {
    expect(
      expires(cacheControl: 'no-cache'),
      now.add(OsmTileCachePolicy.minimumMaxAge),
    );
    expect(
      expires(cacheControl: 'max-age=1'),
      now.add(OsmTileCachePolicy.minimumMaxAge),
    );
  });

  test('huge max-age is capped', () {
    expect(
      expires(cacheControl: 'max-age=999999999'),
      now.add(OsmTileCachePolicy.maximumMaxAge),
    );
  });

  test('falls back to Expires, then to the default', () {
    expect(
      expires(expires: 'Fri, 04 Dec 2026 12:00:00 GMT'),
      now.add(const Duration(days: 1)),
    );
    expect(
      expires(expires: 'garbage'),
      now.add(OsmTileCachePolicy.defaultMaxAge),
    );
    expect(expires(), now.add(OsmTileCachePolicy.defaultMaxAge));
  });
}
