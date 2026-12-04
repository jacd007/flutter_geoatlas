@TestOn('vm')
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_geoatlas/src/tiles/osm_tile_io_disk_cache.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory directory;
  late OsmTileIoDiskCache cache;
  final expiry = DateTime.utc(2027);

  setUp(() {
    directory = Directory.systemTemp.createTempSync('geoatlas_cache_test');
    cache = OsmTileIoDiskCache(directory: directory, maxBytes: 10000);
  });
  tearDown(() {
    if (directory.existsSync()) directory.deleteSync(recursive: true);
  });

  test('stores and reads back bytes and expiry', () async {
    await cache.write('server|1/2/3', Uint8List.fromList([1, 2, 3]), expiry);
    final read = await cache.read('server|1/2/3');
    expect(read!.bytes, [1, 2, 3]);
    expect(read.expiresAt, expiry);
    expect(read.isExpiredAt(DateTime.utc(2026)), isFalse);
    expect(read.isExpiredAt(DateTime.utc(2028)), isTrue);
  });

  test('returns null for missing keys', () async {
    expect(await cache.read('nothing'), isNull);
  });

  test('ignores a file whose stored key does not match', () async {
    await cache.write('a', Uint8List.fromList([1]), expiry);
    final file = directory.listSync().whereType<File>().single;
    // Simulate a collision or tampering: another key's content in the file.
    final other = OsmTileIoDiskCache(
      directory: Directory('${directory.path}/x'),
    );
    await other.write('b', Uint8List.fromList([9]), expiry);
    final otherFile = Directory('${directory.path}/x')
        .listSync()
        .whereType<File>()
        .single;
    file.writeAsBytesSync(otherFile.readAsBytesSync());
    expect(await cache.read('a'), isNull);
  });

  test('ignores truncated files', () async {
    await cache.write('a', Uint8List.fromList([1, 2]), expiry);
    directory.listSync().whereType<File>().single.writeAsBytesSync([0, 0, 0]);
    expect(await cache.read('a'), isNull);
  });

  test('ignores a file with an impossible expiry date', () async {
    await cache.write('a', Uint8List.fromList([1]), expiry);
    final file = directory.listSync().whereType<File>().single;
    final content = file.readAsBytesSync();
    final keyLength = ByteData.sublistView(content).getUint32(0);
    ByteData.sublistView(content).setInt64(4 + keyLength, 1 << 62);
    file.writeAsBytesSync(content);
    expect(await cache.read('a'), isNull);
  });

  test('writes leave no temporary files behind', () async {
    await Future.wait([
      for (var i = 0; i < 5; i++)
        cache.write('same', Uint8List.fromList([i]), expiry),
    ]);
    final files = directory.listSync().whereType<File>().toList();
    expect(files, hasLength(1));
    expect(files.single.path, isNot(endsWith('.tmp')));
  });

  test('clear deletes everything', () async {
    await cache.write('a', Uint8List.fromList([1]), expiry);
    await cache.clear();
    expect(await cache.read('a'), isNull);
    // Still usable afterwards.
    await cache.write('a', Uint8List.fromList([2]), expiry);
    expect((await cache.read('a'))!.bytes, [2]);
  });

  test('trim deletes the least recently used files', () async {
    for (var i = 0; i < 6; i++) {
      await cache.write('tile$i', Uint8List(3000), expiry);
    }
    // Give each file a distinct time: tile0 oldest ... tile5 newest.
    for (final file in directory.listSync().whereType<File>()) {
      final content = file.readAsBytesSync();
      final keyLength = ByteData.sublistView(content).getUint32(0);
      final key = String.fromCharCodes(content.sublist(4, 4 + keyLength));
      final index = int.parse(key.substring(4));
      file.setLastModifiedSync(DateTime(2020, 1, 1, 0, index));
    }
    await cache.trim();
    // About 18 000 bytes > 10 000; trimmed to <= 8 000: the 4 oldest go.
    expect(await cache.read('tile0'), isNull);
    expect(await cache.read('tile3'), isNull);
    expect(await cache.read('tile4'), isNotNull);
    expect(await cache.read('tile5'), isNotNull);
  });
}
