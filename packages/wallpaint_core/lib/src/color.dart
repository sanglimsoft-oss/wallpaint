import 'dart:math' as math;
import 'dart:typed_data';

/// An opaque 8-bit sRGB colour.
final class RgbColor {
  /// Creates a colour from channels in `0..255`.
  RgbColor(this.r, this.g, this.b) {
    RangeError.checkValueInInterval(r, 0, 255, 'r');
    RangeError.checkValueInInterval(g, 0, 255, 'g');
    RangeError.checkValueInInterval(b, 0, 255, 'b');
  }

  /// Parses `#RRGGBB` or `#RGB`; the leading `#` is optional.
  factory RgbColor.fromHex(String hex) {
    var digits = hex.startsWith('#') ? hex.substring(1) : hex;
    if (!_hexPattern.hasMatch(digits)) {
      throw FormatException('Not a HEX colour', hex);
    }
    if (digits.length == 3) {
      digits = digits.split('').map((c) => '$c$c').join();
    }
    final value = int.parse(digits, radix: 16);
    return RgbColor(value >> 16, (value >> 8) & 0xff, value & 0xff);
  }

  static final _hexPattern = RegExp(r'^([0-9a-fA-F]{3}|[0-9a-fA-F]{6})$');

  /// Red channel.
  final int r;

  /// Green channel.
  final int g;

  /// Blue channel.
  final int b;

  /// The colour as `#RRGGBB` in upper case.
  String get hex {
    final value = (r << 16) | (g << 8) | b;
    return '#${value.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  /// Removes the sRGB transfer curve.
  LinearRgb toLinear() =>
      LinearRgb(srgbToLinear(r), srgbToLinear(g), srgbToLinear(b));

  /// Converts to CIE Lab with a D65 white point.
  LabColor toLab() => toLinear().toLab();

  @override
  bool operator ==(Object other) =>
      other is RgbColor && other.r == r && other.g == g && other.b == b;

  @override
  int get hashCode => Object.hash(r, g, b);

  @override
  String toString() => hex;
}

final List<double> _linearTable = List<double>.generate(256, (i) {
  final v = i / 255;
  return v <= 0.04045
      ? v / 12.92
      : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
}, growable: false);

/// Linear light value of an 8-bit sRGB [channel].
double srgbToLinear(int channel) => _linearTable[channel];

/// Nearest 8-bit sRGB value of a linear light [value], clipped to `0..255`.
int linearToSrgb(double value) {
  final v = value.clamp(0.0, 1.0).toDouble();
  // Looked up, not computed: recolouring asks for every channel of every pixel.
  var n = _encodeGuess[(v * _encodeSteps).toInt()];
  while (n < 255 && v >= _encodeFrom[n + 1]) {
    n++;
  }
  return n;
}

int _encode(double v) {
  final encoded =
      v <= 0.0031308 ? v * 12.92 : 1.055 * math.pow(v, 1 / 2.4) - 0.055;
  return (encoded * 255).round().clamp(0, 255);
}

/// The smallest linear value that encodes to each 8-bit value.
final Float64List _encodeFrom = () {
  final from = Float64List(256);
  for (var n = 1; n < 256; n++) {
    var low = from[n - 1], high = 1.0;
    for (var i = 0; i < 64; i++) {
      final middle = (low + high) / 2;
      _encode(middle) >= n ? high = middle : low = middle;
    }
    from[n] = high;
  }
  return from;
}();

const _encodeSteps = 4096;

/// The encoded value at the start of each step of the linear range.
final Uint8List _encodeGuess = Uint8List.fromList([
  for (var i = 0; i <= _encodeSteps; i++) _encode(i / _encodeSteps),
]);

// D65 reference white and the sRGB primaries of IEC 61966-2-1.
const _whiteX = 0.95047;
const _whiteZ = 1.08883;
const _delta = 6 / 29;

double _labF(double t) => t > _delta * _delta * _delta
    ? math.pow(t, 1 / 3).toDouble()
    : t / (3 * _delta * _delta) + 4 / 29;

double _labInverseF(double t) =>
    t > _delta ? t * t * t : 3 * _delta * _delta * (t - 4 / 29);

/// A linear light RGB colour; values outside `0..1` are out of the sRGB gamut.
final class LinearRgb {
  /// Creates a linear colour.
  const LinearRgb(this.r, this.g, this.b);

  /// Red light.
  final double r;

  /// Green light.
  final double g;

  /// Blue light.
  final double b;

  /// Whether all channels are displayable in sRGB, within rounding error.
  bool get inGamut => [r, g, b].every((v) => v >= -1e-6 && v <= 1 + 1e-6);

  /// Encodes to 8-bit sRGB, clipping out-of-gamut channels.
  RgbColor toSrgb() =>
      RgbColor(linearToSrgb(r), linearToSrgb(g), linearToSrgb(b));

  /// Converts to CIE Lab with a D65 white point.
  LabColor toLab() {
    final x = 0.4124564 * r + 0.3575761 * g + 0.1804375 * b;
    final y = 0.2126729 * r + 0.7151522 * g + 0.0721750 * b;
    final z = 0.0193339 * r + 0.1191920 * g + 0.9503041 * b;
    final fx = _labF(x / _whiteX);
    final fy = _labF(y);
    final fz = _labF(z / _whiteZ);
    return LabColor(116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz));
  }
}

/// A CIE Lab colour relative to D65.
final class LabColor {
  /// Creates a Lab colour; [l] is normally in `0..100`.
  const LabColor(this.l, this.a, this.b);

  /// Lightness.
  final double l;

  /// Green to red axis.
  final double a;

  /// Blue to yellow axis.
  final double b;

  /// Converts to linear RGB without clipping.
  LinearRgb toLinear() {
    final fy = (l + 16) / 116;
    final x = _whiteX * _labInverseF(fy + a / 500);
    final y = _labInverseF(fy);
    final z = _whiteZ * _labInverseF(fy - b / 200);
    return LinearRgb(
      3.2404542 * x - 1.5371385 * y - 0.4985314 * z,
      -0.9692660 * x + 1.8760108 * y + 0.0415560 * z,
      0.0556434 * x - 0.2040259 * y + 1.0572252 * z,
    );
  }

  /// Converts to 8-bit sRGB, clipping out-of-gamut channels.
  RgbColor toSrgb() => toLinear().toSrgb();

  /// Converts to the cylindrical form.
  LchColor toLch() {
    final chroma = math.sqrt(a * a + b * b);
    final degrees = math.atan2(b, a) * 180 / math.pi;
    return LchColor(l, chroma, (degrees + 360) % 360);
  }
}

/// A CIE LCh colour: lightness, chroma and hue angle in degrees.
final class LchColor {
  /// Creates an LCh colour.
  const LchColor(this.l, this.c, this.h);

  /// Lightness.
  final double l;

  /// Chroma.
  final double c;

  /// Hue angle in degrees.
  final double h;

  /// Converts back to Lab.
  LabColor toLab() {
    final radians = h * math.pi / 180;
    return LabColor(l, c * math.cos(radians), c * math.sin(radians));
  }
}
