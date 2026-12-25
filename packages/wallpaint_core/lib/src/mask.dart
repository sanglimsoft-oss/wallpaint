import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'image.dart';

/// An immutable per-pixel coverage map: 0 is outside, 255 fully selected.
final class Mask {
  /// Copies [alpha], which must hold `width * height` values.
  Mask(this.width, this.height, Uint8List alpha)
      : _alpha = Uint8List.fromList(alpha) {
    checkDimensions(width, height);
    if (alpha.length != width * height) {
      throw ArgumentError.value(
        alpha.length,
        'alpha',
        'expected ${width * height} values',
      );
    }
  }

  /// A mask with nothing selected.
  factory Mask.empty(int width, int height) {
    checkDimensions(width, height);
    return Mask(width, height, Uint8List(width * height));
  }

  /// Decodes [toJson] output.
  factory Mask.fromJson(Map<String, Object?> json) {
    final width = json['width'];
    final height = json['height'];
    final rle = json['rle'];
    if (json['version'] != 1 ||
        width is! int ||
        height is! int ||
        rle is! String ||
        width <= 0 ||
        height <= 0 ||
        width > maxPixels ~/ height) {
      throw const FormatException('Invalid mask');
    }
    return Mask(width, height, _decodeRuns(base64.decode(rle), width * height));
  }

  /// Width in pixels.
  final int width;

  /// Height in pixels.
  final int height;

  final Uint8List _alpha;

  /// An unmodifiable row-major view of the coverage values.
  Uint8List get alpha => _alpha.asUnmodifiableView();

  /// Coverage at ([x], [y]).
  int alphaAt(int x, int y) {
    RangeError.checkValueInInterval(x, 0, width - 1, 'x');
    RangeError.checkValueInInterval(y, 0, height - 1, 'y');
    return _alpha[y * width + x];
  }

  /// Whether no pixel has any coverage.
  bool get isEmpty => _alpha.every((v) => v == 0);

  /// Pixels covered by either mask.
  Mask union(Mask other) => _combine(other, math.max);

  /// This mask with the coverage of [other] removed.
  Mask subtract(Mask other) => _combine(other, (a, b) => math.min(a, 255 - b));

  Mask _combine(Mask other, int Function(int, int) op) {
    if (other.width != width || other.height != height) {
      throw ArgumentError('Mask sizes differ');
    }
    final out = Uint8List(_alpha.length);
    for (var i = 0; i < out.length; i++) {
      out[i] = op(_alpha[i], other._alpha[i]);
    }
    return Mask(width, height, out);
  }

  /// Run-length encodes the coverage as base64.
  Map<String, Object?> toJson() => {
        'version': 1,
        'width': width,
        'height': height,
        'rle': base64.encode(_encodeRuns(_alpha)),
      };

  @override
  bool operator ==(Object other) {
    if (other is! Mask || other.width != width || other.height != height) {
      return false;
    }
    for (var i = 0; i < _alpha.length; i++) {
      if (_alpha[i] != other._alpha[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(width, height, Object.hashAll(_alpha));
}

// Each run is a LEB128 length followed by one value byte.
Uint8List _encodeRuns(Uint8List data) {
  final out = BytesBuilder();
  var start = 0;
  for (var i = 1; i <= data.length; i++) {
    if (i < data.length && data[i] == data[start]) continue;
    var length = i - start;
    while (length >= 0x80) {
      out.addByte((length & 0x7f) | 0x80);
      length >>= 7;
    }
    out
      ..addByte(length)
      ..addByte(data[start]);
    start = i;
  }
  return out.takeBytes();
}

Uint8List _decodeRuns(Uint8List encoded, int size) {
  const corrupt = FormatException('Corrupt mask runs');
  final out = Uint8List(size);
  var position = 0;
  var i = 0;
  while (i < encoded.length) {
    var length = 0;
    var shift = 0;
    int byte;
    do {
      if (i >= encoded.length || shift > 28) throw corrupt;
      byte = encoded[i++];
      length |= (byte & 0x7f) << shift;
      shift += 7;
    } while (byte >= 0x80);
    if (i >= encoded.length || length == 0 || length > size - position) {
      throw corrupt;
    }
    out.fillRange(position, position += length, encoded[i++]);
  }
  if (position != size) throw corrupt;
  return out;
}
