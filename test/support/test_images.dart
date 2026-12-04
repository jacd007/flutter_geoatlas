import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

/// Real images for decoding tests. Every method must run inside
/// `tester.runAsync`, because decoding needs real asynchronous work.
abstract final class TestImages {
  /// A transparent [width] x [height] image.
  static Future<ui.Image> create({int width = 256, int height = 256}) {
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      Uint8List(width * height * 4),
      width,
      height,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    return completer.future;
  }

  /// A [size] x [size] PNG file.
  static Future<Uint8List> png({int size = 256}) async {
    final image = await create(width: size, height: size);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  }
}
