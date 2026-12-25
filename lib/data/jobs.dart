import 'dart:math' as math;
import 'dart:typed_data';

import 'package:wallpaint_core/wallpaint_core.dart';

/// Pure functions that are safe to send to another isolate.

/// Longest side of the copy used to find wall areas.
const selectionSize = 800;

/// How much [image] is shrunk before the flood fill.
int selectionScale(int width, int height) =>
    math.max(1, (math.max(width, height) / selectionSize).ceil());

/// Box-averaged copy of [image], [scale] times smaller on each side.
RgbaImage shrink(RgbaImage image, int scale) {
  if (scale <= 1) return image;
  final width = math.max(1, image.width ~/ scale);
  final height = math.max(1, image.height ~/ scale);
  final source = image.bytes;
  final out = Uint8List(width * height * 4);
  final stepX = math.min(scale, image.width);
  final stepY = math.min(scale, image.height);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      var r = 0, g = 0, b = 0;
      for (var dy = 0; dy < stepY; dy++) {
        var i = ((y * scale + dy) * image.width + x * scale) * 4;
        for (var dx = 0; dx < stepX; dx++) {
          r += source[i];
          g += source[i + 1];
          b += source[i + 2];
          i += 4;
        }
      }
      final count = stepX * stepY;
      final o = (y * width + x) * 4;
      out[o] = r ~/ count;
      out[o + 1] = g ~/ count;
      out[o + 2] = b ~/ count;
      out[o + 3] = 255;
    }
  }
  return RgbaImage(width, height, out);
}

/// Enlarges [mask] to [width] x [height] by repeating pixels.
Mask enlarge(Mask mask, int width, int height, int scale) {
  if (mask.width == width && mask.height == height) return mask;
  final source = mask.alpha;
  final out = Uint8List(width * height);
  for (var y = 0; y < height; y++) {
    final row = math.min(y ~/ scale, mask.height - 1) * mask.width;
    for (var x = 0; x < width; x++) {
      out[y * width + x] = source[row + math.min(x ~/ scale, mask.width - 1)];
    }
  }
  return Mask(width, height, out);
}

typedef SelectArgs = ({
  RgbaImage small,
  int scale,
  int width,
  int height,
  int x,
  int y,
  double tolerance,
});

/// The wall area around the tapped pixel ([SelectArgs.x], [SelectArgs.y]).
Mask selectArea(SelectArgs args) {
  final small = args.small;
  final filled = floodFill(
    small,
    math.min(args.x ~/ args.scale, small.width - 1),
    math.min(args.y ~/ args.scale, small.height - 1),
    tolerance: args.tolerance,
  );
  // Small pockets are noise; large ones such as windows stay unpainted.
  final closed = fillHoles(
    filled,
    maxArea: math.max(1, small.width * small.height ~/ 200),
  );
  return feather(
    enlarge(closed, args.width, args.height, args.scale),
    args.scale,
  );
}

typedef RenderArgs = ({RgbaImage image, List<PaintRegion> regions});

/// The photo with every region painted.
Uint8List renderRegions(RenderArgs args) =>
    recolor(args.image, [for (final region in args.regions) region.layer]);

typedef StrokeArgs = ({Mask mask, Brush brush, List<BrushPoint> points});

Mask applyStroke(StrokeArgs args) => args.brush.stroke(args.mask, args.points);

String encodeProject(WallProject project) => project.encode();

typedef PairArgs = ({Uint8List before, Uint8List after, int width, int height});

/// [PairArgs.before] and [PairArgs.after] next to each other with a white gap.
/// Portrait photos sit side by side, landscape ones are stacked.
RgbaImage joinPair(PairArgs args) {
  final width = args.width;
  final height = args.height;
  final stacked = width > height;
  final gap = math.max(2, math.max(width, height) ~/ 100);
  final outWidth = stacked ? width : width * 2 + gap;
  final outHeight = stacked ? height * 2 + gap : height;
  final out = Uint8List(outWidth * outHeight * 4)
    ..fillRange(0, outWidth * outHeight * 4, 255);
  void place(Uint8List source, int left, int top) {
    for (var y = 0; y < height; y++) {
      final from = y * width * 4;
      final to = ((top + y) * outWidth + left) * 4;
      out.setRange(to, to + width * 4, source, from);
    }
  }

  place(args.before, 0, 0);
  place(args.after, stacked ? 0 : width + gap, stacked ? height + gap : 0);
  return RgbaImage(outWidth, outHeight, out);
}
