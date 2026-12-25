import 'dart:math' as math;

import 'color.dart';

double _radians(double degrees) => degrees * math.pi / 180;

double _hue(double a, double b) =>
    a == 0 && b == 0 ? 0 : (math.atan2(b, a) * 180 / math.pi + 360) % 360;

double _chromaWeight(double chroma) {
  final p = math.pow(chroma, 7).toDouble();
  return math.sqrt(p / (p + math.pow(25, 7)));
}

/// CIEDE2000 colour difference with unit parametric factors.
///
/// Follows Sharma, Wu and Dalal, "The CIEDE2000 color-difference formula".
double ciede2000(LabColor first, LabColor second) {
  final c1 = math.sqrt(first.a * first.a + first.b * first.b);
  final c2 = math.sqrt(second.a * second.a + second.b * second.b);
  final g = 0.5 * (1 - _chromaWeight((c1 + c2) / 2));
  final a1 = (1 + g) * first.a;
  final a2 = (1 + g) * second.a;
  final cp1 = math.sqrt(a1 * a1 + first.b * first.b);
  final cp2 = math.sqrt(a2 * a2 + second.b * second.b);
  final h1 = _hue(a1, first.b);
  final h2 = _hue(a2, second.b);

  var dh = 0.0;
  var meanHue = h1 + h2;
  if (cp1 * cp2 != 0) {
    dh = h2 - h1;
    if (dh > 180) dh -= 360;
    if (dh < -180) dh += 360;
    if ((h1 - h2).abs() <= 180) {
      meanHue /= 2;
    } else {
      meanHue = meanHue < 360 ? (meanHue + 360) / 2 : (meanHue - 360) / 2;
    }
  }

  final dL = second.l - first.l;
  final dC = cp2 - cp1;
  final dH = 2 * math.sqrt(cp1 * cp2) * math.sin(_radians(dh / 2));
  final meanL = (first.l + second.l) / 2;
  final meanC = (cp1 + cp2) / 2;
  final t = 1 -
      0.17 * math.cos(_radians(meanHue - 30)) +
      0.24 * math.cos(_radians(2 * meanHue)) +
      0.32 * math.cos(_radians(3 * meanHue + 6)) -
      0.20 * math.cos(_radians(4 * meanHue - 63));
  final offset = math.pow(meanL - 50, 2).toDouble();
  final sl = 1 + 0.015 * offset / math.sqrt(20 + offset);
  final sc = 1 + 0.045 * meanC;
  final sh = 1 + 0.015 * meanC * t;
  final dTheta = 30 * math.exp(-math.pow((meanHue - 275) / 25, 2).toDouble());
  final rt = -math.sin(_radians(2 * dTheta)) * 2 * _chromaWeight(meanC);

  final l = dL / sl;
  final c = dC / sc;
  final h = dH / sh;
  return math.sqrt(l * l + c * c + h * h + rt * c * h);
}

/// WCAG relative luminance of [color], in `0..1`.
double relativeLuminance(RgbColor color) {
  final v = color.toLinear();
  return 0.2126 * v.r + 0.7152 * v.g + 0.0722 * v.b;
}

/// WCAG contrast ratio between two colours, in `1..21`.
double contrastRatio(RgbColor first, RgbColor second) {
  final a = relativeLuminance(first);
  final b = relativeLuminance(second);
  return (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05);
}
