import 'dart:typed_data';

import 'color.dart';

/// Largest pixel count accepted for images and masks (64 megapixels).
const int maxPixels = 1 << 26;

/// Throws [ArgumentError] unless the dimensions describe a usable raster.
void checkDimensions(int width, int height) {
  if (width <= 0 || height <= 0 || width > maxPixels ~/ height) {
    throw ArgumentError('Unsupported size ${width}x$height');
  }
}

/// A read-only raster of RGBA bytes, row by row from the top left.
final class RgbaImage {
  /// Copies [bytes], which must hold exactly `width * height * 4` values.
  RgbaImage(this.width, this.height, Uint8List bytes)
      : _bytes = Uint8List.fromList(bytes) {
    checkDimensions(width, height);
    if (bytes.length != width * height * 4) {
      throw ArgumentError.value(
        bytes.length,
        'bytes',
        'expected ${width * height * 4} bytes',
      );
    }
  }

  /// Width in pixels.
  final int width;

  /// Height in pixels.
  final int height;

  final Uint8List _bytes;

  /// An unmodifiable view of the RGBA bytes.
  Uint8List get bytes => _bytes.asUnmodifiableView();

  /// The colour at ([x], [y]), ignoring alpha.
  RgbColor colorAt(int x, int y) {
    RangeError.checkValueInInterval(x, 0, width - 1, 'x');
    RangeError.checkValueInInterval(y, 0, height - 1, 'y');
    final i = (y * width + x) * 4;
    return RgbColor(_bytes[i], _bytes[i + 1], _bytes[i + 2]);
  }
}
