import 'color.dart';

/// A generated palette entry identified only by its number.
final class PaletteColor {
  /// Creates an entry.
  const PaletteColor(this.name, this.color);

  /// Decodes [toJson] output.
  factory PaletteColor.fromJson(Map<String, Object?> json) {
    final name = json['name'];
    final hex = json['hex'];
    if (json['version'] != 1 || name is! String || hex is! String) {
      throw const FormatException('Invalid palette colour');
    }
    return PaletteColor(name, RgbColor.fromHex(hex));
  }

  /// Neutral numbered name such as `P-001`.
  final String name;

  /// The colour.
  final RgbColor color;

  /// Returns a changed copy.
  PaletteColor copyWith({String? name, RgbColor? color}) =>
      PaletteColor(name ?? this.name, color ?? this.color);

  /// Encodes the entry.
  Map<String, Object?> toJson() => {
        'version': 1,
        'name': name,
        'hex': color.hex,
      };

  @override
  bool operator ==(Object other) =>
      other is PaletteColor && other.name == name && other.color == color;

  @override
  int get hashCode => Object.hash(name, color);
}

/// Largest chroma that sRGB can show at this lightness and hue.
double maxChroma(double lightness, double hue) {
  var low = 0.0;
  var high = 200.0;
  for (var i = 0; i < 30; i++) {
    final middle = (low + high) / 2;
    if (LchColor(lightness, middle, hue).toLab().toLinear().inGamut) {
      low = middle;
    } else {
      high = middle;
    }
  }
  return low;
}

/// Builds the default palette of 300 colours.
///
/// Twelve greys come first, followed by 24 evenly spaced hues at four
/// lightness levels and three chroma levels relative to the sRGB limit.
List<PaletteColor> generatePalette() {
  const greys = 12;
  const hues = 24;
  const lightness = [35.0, 52.0, 68.0, 84.0];
  const chromaShare = [0.2, 0.45, 0.75];
  final colors = <RgbColor>[
    for (var i = 0; i < greys; i++)
      LabColor(18 + i * (96 - 18) / (greys - 1), 0, 0).toSrgb(),
    for (var h = 0; h < hues; h++)
      for (final l in lightness)
        for (final share in chromaShare)
          LchColor(
            l,
            maxChroma(l, h * 360 / hues) * share,
            h * 360 / hues,
          ).toLab().toSrgb(),
  ];
  return List.unmodifiable([
    for (var i = 0; i < colors.length; i++)
      PaletteColor('P-${'${i + 1}'.padLeft(3, '0')}', colors[i]),
  ]);
}
