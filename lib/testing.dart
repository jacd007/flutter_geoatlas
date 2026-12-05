/// Test helpers for apps using flutter_geoatlas: a fake GPS and a fake
/// tile downloader, so widget tests run without a device or network.
///
/// Import it only from tests:
///
/// ```dart
/// import 'package:flutter_geoatlas/testing.dart';
/// ```
library;

export 'src/testing/gps_fake_platform.dart';
export 'src/testing/osm_fake_tile_downloader.dart';
