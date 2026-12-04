import 'dart:typed_data';

import 'package:flutter_geoatlas/flutter_geoatlas.dart';

/// [OsmTileDiskCache] kept in a map, for tests.
class MemoryDiskCache implements OsmTileDiskCache {
  final Map<String, OsmTileResponse> entries = {};

  @override
  Future<OsmTileResponse?> read(String key) async => entries[key];

  @override
  Future<void> write(String key, Uint8List bytes, DateTime expiresAt) async =>
      entries[key] = OsmTileResponse(bytes: bytes, expiresAt: expiresAt);

  @override
  Future<void> clear() async => entries.clear();
}
