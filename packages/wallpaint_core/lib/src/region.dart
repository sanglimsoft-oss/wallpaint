import 'dart:math' as math;
import 'dart:typed_data';

import 'color.dart';
import 'image.dart';
import 'mask.dart';

/// Selects the 4-connected area around a seed whose colour is close to it.
///
/// The distance is Euclidean in Lab with the lightness term scaled by
/// [lightnessWeight]; values below 1 let the fill cross soft shadows.
Mask floodFill(
  RgbaImage image,
  int seedX,
  int seedY, {
  double tolerance = 12,
  double lightnessWeight = 0.35,
}) {
  final seed = image.colorAt(seedX, seedY).toLab();
  if (!(tolerance >= 0) || !(lightnessWeight >= 0)) {
    throw ArgumentError('Tolerance and weight must not be negative');
  }
  final width = image.width;
  final height = image.height;
  final bytes = image.bytes;
  final limit = tolerance * tolerance;
  final cache = <int, bool>{};

  bool matches(int index) {
    final i = index * 4;
    final key = (bytes[i] << 16) | (bytes[i + 1] << 8) | bytes[i + 2];
    return cache[key] ??= () {
      final LabColor lab = RgbColor(
        bytes[i],
        bytes[i + 1],
        bytes[i + 2],
      ).toLab();
      final dl = (lab.l - seed.l) * lightnessWeight;
      final da = lab.a - seed.a;
      final db = lab.b - seed.b;
      return dl * dl + da * da + db * db <= limit;
    }();
  }

  final out = Uint8List(width * height);
  final pending = <int>[seedY * width + seedX];
  while (pending.isNotEmpty) {
    final start = pending.removeLast();
    if (out[start] != 0) continue;
    final y = start ~/ width;
    final row = y * width;
    var left = start - row;
    var right = left;
    while (left > 0 && out[row + left - 1] == 0 && matches(row + left - 1)) {
      left--;
    }
    while (right < width - 1 &&
        out[row + right + 1] == 0 &&
        matches(row + right + 1)) {
      right++;
    }
    out.fillRange(row + left, row + right + 1, 255);
    for (final next in [y - 1, y + 1]) {
      if (next < 0 || next >= height) continue;
      var inRun = false;
      for (var x = left; x <= right; x++) {
        final index = next * width + x;
        final open = out[index] == 0 && matches(index);
        if (open && !inRun) pending.add(index);
        inRun = open;
      }
    }
  }
  return Mask(width, height, out);
}

/// Fills unselected pockets that do not reach the image border.
///
/// Pixels with coverage below 128 count as unselected. Pockets larger than
/// [maxArea] pixels, such as windows, are kept when it is given.
Mask fillHoles(Mask mask, {int? maxArea}) {
  final width = mask.width;
  final height = mask.height;
  final out = Uint8List.fromList(mask.alpha);
  final seen = Uint8List(out.length);
  for (var start = 0; start < out.length; start++) {
    if (seen[start] != 0 || mask.alpha[start] >= 128) continue;
    final pocket = <int>[start];
    seen[start] = 1;
    var touchesBorder = false;
    for (var head = 0; head < pocket.length; head++) {
      final index = pocket[head];
      final x = index % width;
      final y = index ~/ width;
      if (x == 0 || y == 0 || x == width - 1 || y == height - 1) {
        touchesBorder = true;
      }
      for (final next in [
        if (x > 0) index - 1,
        if (x < width - 1) index + 1,
        if (y > 0) index - width,
        if (y < height - 1) index + width,
      ]) {
        if (seen[next] == 0 && mask.alpha[next] < 128) {
          seen[next] = 1;
          pocket.add(next);
        }
      }
    }
    if (!touchesBorder && (maxArea == null || pocket.length <= maxArea)) {
      for (final index in pocket) {
        out[index] = 255;
      }
    }
  }
  return Mask(width, height, out);
}

/// Softens mask edges with a box blur spanning `2 * radius + 1` pixels.
Mask feather(Mask mask, int radius) {
  RangeError.checkNotNegative(radius, 'radius');
  if (radius == 0) return mask;
  final width = mask.width;
  final height = mask.height;
  final first = Uint8List(width * height);
  final second = Uint8List(width * height);
  for (var y = 0; y < height; y++) {
    _blurLine(mask.alpha, first, y * width, 1, width, radius);
  }
  for (var x = 0; x < width; x++) {
    _blurLine(first, second, x, width, height, radius);
  }
  return Mask(width, height, second);
}

// Sliding window sum with edge pixels repeated outwards.
void _blurLine(
  Uint8List source,
  Uint8List target,
  int offset,
  int stride,
  int length,
  int radius,
) {
  int at(int i) =>
      source[offset + math.max(0, math.min(i, length - 1)) * stride];
  final window = 2 * radius + 1;
  var sum = 0;
  for (var i = -radius; i <= radius; i++) {
    sum += at(i);
  }
  for (var i = 0; i < length; i++) {
    target[offset + i * stride] = (sum / window).round();
    sum += at(i + radius + 1) - at(i - radius);
  }
}
