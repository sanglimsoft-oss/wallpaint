import 'dart:math' as math;
import 'dart:typed_data';

import 'mask.dart';

/// A position in pixel coordinates; `(0, 0)` is the first pixel's centre.
typedef BrushPoint = ({double x, double y});

/// A round brush or eraser.
final class Brush {
  /// Creates a brush with [radius] in pixels and [softness] in `0..1`.
  Brush({required this.radius, this.softness = 0, this.erase = false}) {
    if (!(radius > 0) || !radius.isFinite) {
      throw ArgumentError.value(radius, 'radius', 'must be positive');
    }
    if (!(softness >= 0 && softness <= 1)) {
      throw ArgumentError.value(softness, 'softness', 'must be in 0..1');
    }
  }

  /// Outer radius in pixels.
  final double radius;

  /// Fraction of the radius that fades out towards the edge.
  final double softness;

  /// Whether the brush removes coverage instead of adding it.
  final bool erase;

  /// Returns a changed copy.
  Brush copyWith({double? radius, double? softness, bool? erase}) => Brush(
        radius: radius ?? this.radius,
        softness: softness ?? this.softness,
        erase: erase ?? this.erase,
      );

  int _coverage(double distance) {
    if (distance > radius) return 0;
    final core = radius * (1 - softness);
    if (distance <= core) return 255;
    return (255 * (radius - distance) / (radius - core)).round();
  }

  /// Applies one continuous stroke through [points] to [mask].
  ///
  /// A single point paints a dot. Overlapping segments do not build up.
  Mask stroke(Mask mask, List<BrushPoint> points) {
    if (points.isEmpty) return mask;
    if (points.any((p) => !p.x.isFinite || !p.y.isFinite)) {
      throw ArgumentError.value(points, 'points', 'must be finite');
    }
    final width = mask.width;
    final height = mask.height;
    final cover = Uint8List(width * height);
    for (var s = 0; s < math.max(1, points.length - 1); s++) {
      final a = points[s];
      final b = points[math.min(s + 1, points.length - 1)];
      final left = math.max(0.0, math.min(a.x, b.x) - radius);
      final right = math.min(width - 1.0, math.max(a.x, b.x) + radius);
      final top = math.max(0.0, math.min(a.y, b.y) - radius);
      final bottom = math.min(height - 1.0, math.max(a.y, b.y) + radius);
      if (left > right || top > bottom) continue;
      final dx = b.x - a.x;
      final dy = b.y - a.y;
      final length = dx * dx + dy * dy;
      for (var y = top.ceil(); y <= bottom.floor(); y++) {
        for (var x = left.ceil(); x <= right.floor(); x++) {
          final t = length == 0
              ? 0.0
              : (((x - a.x) * dx + (y - a.y) * dy) / length).clamp(0.0, 1.0);
          final px = x - a.x - t * dx;
          final py = y - a.y - t * dy;
          final value = _coverage(math.sqrt(px * px + py * py));
          final index = y * width + x;
          if (value > cover[index]) cover[index] = value;
        }
      }
    }
    final painted = Mask(width, height, cover);
    return erase ? mask.subtract(painted) : mask.union(painted);
  }
}
