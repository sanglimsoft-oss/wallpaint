import 'package:test/test.dart';
import 'package:wallpaint_core/wallpaint_core.dart';

void main() {
  final palette = generatePalette();

  test('has 300 distinct numbered colours', () {
    expect(palette, hasLength(300));
    expect(palette.first.name, 'P-001');
    expect(palette.last.name, 'P-300');
    expect(palette.map((e) => e.color).toSet(), hasLength(300));
  });

  test('starts with greys from dark to light', () {
    for (var i = 0; i < 12; i++) {
      final c = palette[i].color;
      expect((c.r - c.g).abs() + (c.g - c.b).abs(), lessThanOrEqualTo(1));
      if (i > 0) expect(c.r, greaterThan(palette[i - 1].color.r));
    }
  });

  test('max chroma sits on the gamut edge', () {
    final chroma = maxChroma(52, 40);
    expect(LchColor(52, chroma, 40).toLab().toLinear().inGamut, isTrue);
    expect(LchColor(52, chroma + 0.1, 40).toLab().toLinear().inGamut, isFalse);
  });

  test('entry JSON round trip', () {
    final entry = palette[42];
    expect(PaletteColor.fromJson({...entry.toJson(), 'x': 1}), entry);
    expect(entry.copyWith(name: 'n').color, entry.color);
    expect(
      () => PaletteColor.fromJson({'version': 1, 'name': 'a'}),
      throwsFormatException,
    );
  });
}
