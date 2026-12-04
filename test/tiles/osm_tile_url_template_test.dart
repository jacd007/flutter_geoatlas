import 'package:flutter_geoatlas/flutter_geoatlas.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  OsmTileUrlTemplate parse(
    String template, {
    List<String> subdomains = const [],
    bool allowInsecureHttp = false,
  }) => OsmTileUrlTemplate.parse(
    template,
    subdomains: subdomains,
    allowInsecureHttp: allowInsecureHttp,
  );

  group('accepts', () {
    test('the OpenStreetMap template', () {
      final template = parse('https://tile.openstreetmap.org/{z}/{x}/{y}.png');
      expect(
        template.urlFor(const OsmTileCoordinates(10, 511, 340)).toString(),
        'https://tile.openstreetmap.org/10/511/340.png',
      );
    });

    test('subdomains, retina suffix and query strings', () {
      final template = parse(
        'https://{s}.tiles.example.com/{z}/{x}/{y}{r}.png?key=abc',
        subdomains: ['a', 'b', 'c'],
      );
      expect(
        template
            .urlFor(const OsmTileCoordinates(2, 1, 1), retinaSuffix: '@2x')
            .toString(),
        'https://c.tiles.example.com/2/1/1@2x.png?key=abc',
      );
    });

    test('http only when explicitly allowed', () {
      expect(
        () => parse(
          'http://localhost:8080/{z}/{x}/{y}.png',
          allowInsecureHttp: true,
        ),
        returnsNormally,
      );
    });
  });

  test('urlFor wraps columns of repeated world copies', () {
    final template = parse('https://t.example.com/{z}/{x}/{y}.png');
    expect(
      template.urlFor(const OsmTileCoordinates(2, -1, 0)).toString(),
      'https://t.example.com/2/3/0.png',
    );
  });

  test('the same tile always uses the same subdomain', () {
    final template = parse(
      'https://{s}.t.example.com/{z}/{x}/{y}.png',
      subdomains: ['a', 'b'],
    );
    const tile = OsmTileCoordinates(5, 7, 9);
    expect(template.urlFor(tile), template.urlFor(tile));
  });

  group('rejects', () {
    final cases = <String, ({String template, List<String> subdomains})>{
      'plain http': (
        template: 'http://t.example.com/{z}/{x}/{y}.png',
        subdomains: [],
      ),
      'relative URLs': (template: '/tiles/{z}/{x}/{y}.png', subdomains: []),
      'other schemes': (
        template: 'file:///tiles/{z}/{x}/{y}.png',
        subdomains: [],
      ),
      'missing {y}': (
        template: 'https://t.example.com/{z}/{x}.png',
        subdomains: [],
      ),
      'unknown placeholders': (
        template: 'https://t.example.com/{z}/{x}/{y}/{token}.png',
        subdomains: [],
      ),
      'unbalanced braces': (
        template: 'https://t.example.com/{z}/{x}/{y.png',
        subdomains: [],
      ),
      'credentials': (
        template: 'https://user:pass@t.example.com/{z}/{x}/{y}.png',
        subdomains: [],
      ),
      'fragments': (
        template: 'https://t.example.com/{z}/{x}/{y}.png#x',
        subdomains: [],
      ),
      'tile values in the host': (
        template: 'https://{z}.example.com/{x}/{y}.png',
        subdomains: [],
      ),
      '{s} without subdomains': (
        template: 'https://{s}.example.com/{z}/{x}/{y}.png',
        subdomains: [],
      ),
      'backslash tricks that move tile values into the host': (
        template: r'https:/\10.{z}.{x}.{y}/tile.png',
        subdomains: [],
      ),
      'backslash after the scheme': (
        template: r'https:\/{z}.evil.com/{x}/{y}.png',
        subdomains: [],
      ),
      'spaces': (
        template: 'https://t.example.com/{z}/{x}/ {y}.png',
        subdomains: [],
      ),
      'a host made only of {s}': (
        template: 'https://{s}/{z}/{x}/{y}.png',
        subdomains: ['tiles'],
      ),
      '{s} as the port': (
        template: 'https://t.example.com:{s}/{z}/{x}/{y}.png',
        subdomains: ['a'],
      ),
      'numeric subdomains': (
        template: 'https://{s}.example.com/{z}/{x}/{y}.png',
        subdomains: ['8080'],
      ),
      'subdomains starting with a hyphen': (
        template: 'https://{s}.example.com/{z}/{x}/{y}.png',
        subdomains: ['-a'],
      ),
      'subdomains with dots or slashes': (
        template: 'https://{s}.example.com/{z}/{x}/{y}.png',
        subdomains: ['evil.com/'],
      ),
    };
    for (final MapEntry(:key, :value) in cases.entries) {
      test(key, () {
        expect(
          () => parse(value.template, subdomains: value.subdomains),
          throwsArgumentError,
        );
      });
    }
  });

  group('OsmTileServer', () {
    test('openStreetMap has the required attribution', () {
      final server = OsmTileServer.openStreetMap();
      expect(server.attribution, '© OpenStreetMap contributors');
      expect(server.maxZoom, 19);
      expect(server.userAgent, isNull);
    });

    test('rejects User-Agents that could inject headers', () {
      expect(
        () => OsmTileServer.openStreetMap(userAgent: 'app\r\nX-Evil: 1'),
        throwsArgumentError,
      );
      expect(
        () => OsmTileServer.openStreetMap(userAgent: ''),
        throwsArgumentError,
      );
      expect(
        OsmTileServer.openStreetMap(userAgent: ' com.example.app/1.0 ')
            .userAgent,
        'com.example.app/1.0',
      );
    });

    test('the cache key includes the subdomains', () {
      final ab = OsmTileServer(
        urlTemplate: 'https://{s}.t.example.com/{z}/{x}/{y}.png',
        subdomains: const ['a', 'b'],
      );
      final cd = OsmTileServer(
        urlTemplate: 'https://{s}.t.example.com/{z}/{x}/{y}.png',
        subdomains: const ['c', 'd'],
      );
      expect(ab.cacheKey, isNot(cd.cacheKey));
    });

    test('rejects invalid zoom ranges and retina suffixes', () {
      expect(
        () => OsmTileServer(
          urlTemplate: 'https://t.example.com/{z}/{x}/{y}.png',
          minZoom: 5,
          maxZoom: 2,
        ),
        throwsArgumentError,
      );
      expect(
        () => OsmTileServer(
          urlTemplate: 'https://t.example.com/{z}/{x}/{y}{r}.png',
          retinaSuffix: '/../x',
        ),
        throwsArgumentError,
      );
    });
  });
}
