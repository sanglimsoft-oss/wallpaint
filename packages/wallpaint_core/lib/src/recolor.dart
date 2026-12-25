import 'dart:typed_data';

import 'color.dart';
import 'image.dart';
import 'mask.dart';

/// One colour to apply to the pixels selected by a mask.
final class PaintLayer {
  /// Creates a layer with [opacity] in `0..1`.
  PaintLayer({required this.mask, required this.color, this.opacity = 1}) {
    if (!(opacity >= 0 && opacity <= 1)) {
      throw ArgumentError.value(opacity, 'opacity', 'must be in 0..1');
    }
  }

  /// Where to paint.
  final Mask mask;

  /// The new wall colour.
  final RgbColor color;

  /// Overall strength of the layer.
  final double opacity;

  /// Returns a changed copy.
  PaintLayer copyWith({Mask? mask, RgbColor? color, double? opacity}) =>
      PaintLayer(
        mask: mask ?? this.mask,
        color: color ?? this.color,
        opacity: opacity ?? this.opacity,
      );
}

/// Coverage-weighted mean Lab lightness of the masked pixels, or `null`.
double? referenceLightness(RgbaImage image, Mask mask) {
  if (mask.width != image.width || mask.height != image.height) {
    throw ArgumentError('Mask and image sizes differ');
  }
  final bytes = image.bytes;
  final alpha = mask.alpha;
  var sum = 0.0;
  var weight = 0;
  for (var i = 0; i < alpha.length; i++) {
    final a = alpha[i];
    if (a == 0) continue;
    sum += a * _lightness(bytes, i * 4);
    weight += a;
  }
  return weight == 0 ? null : sum / weight;
}

double _lightness(Uint8List bytes, int i) => LinearRgb(
      srgbToLinear(bytes[i]),
      srgbToLinear(bytes[i + 1]),
      srgbToLinear(bytes[i + 2]),
    ).toLab().l;

/// Paints [layers] over [image] in order and returns new RGBA bytes.
///
/// Each pixel takes the new hue and chroma while keeping its lightness offset
/// from the region's mean, so shading and texture survive. Offsets are always
/// read from the original photo. Edges blend in linear light; alpha is kept.
Uint8List recolor(RgbaImage image, List<PaintLayer> layers) {
  final source = image.bytes;
  final out = Uint8List.fromList(source);
  for (final layer in layers) {
    final reference = referenceLightness(image, layer.mask);
    if (reference == null || layer.opacity == 0) continue;
    final target = layer.color.toLab();
    final alpha = layer.mask.alpha;
    final cache = <int, LinearRgb>{};
    for (var p = 0; p < alpha.length; p++) {
      if (alpha[p] == 0) continue;
      final i = p * 4;
      final key = (source[i] << 16) | (source[i + 1] << 8) | source[i + 2];
      final paint = cache[key] ??= LabColor(
        (target.l + _lightness(source, i) - reference).clamp(0.0, 100.0),
        target.a,
        target.b,
      ).toLinear();
      final t = alpha[p] / 255 * layer.opacity;
      double mix(int channel, double value) {
        final base = srgbToLinear(channel);
        return base + (value.clamp(0.0, 1.0) - base) * t;
      }

      out[i] = linearToSrgb(mix(out[i], paint.r));
      out[i + 1] = linearToSrgb(mix(out[i + 1], paint.g));
      out[i + 2] = linearToSrgb(mix(out[i + 2], paint.b));
    }
  }
  return out;
}
