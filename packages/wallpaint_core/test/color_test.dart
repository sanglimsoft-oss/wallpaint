import 'package:test/test.dart';
import 'package:wallpaint_core/wallpaint_core.dart';

void expectLab(LabColor lab, double l, double a, double b) {
  expect(lab.l, closeTo(l, 0.01));
  expect(lab.a, closeTo(a, 0.01));
  expect(lab.b, closeTo(b, 0.01));
}

void main() {
  test('parses and prints HEX', () {
    expect(RgbColor.fromHex('#1a2B3c'), RgbColor(26, 43, 60));
    expect(RgbColor.fromHex('f0a').hex, '#FF00AA');
  });

  test('rejects broken HEX and channels', () {
    for (final bad in ['', '#12', '#12345G', '##123456', '1234567']) {
      expect(() => RgbColor.fromHex(bad), throwsFormatException, reason: bad);
    }
    expect(() => RgbColor(256, 0, 0), throwsRangeError);
  });

  test('transfer curve', () {
    expect(srgbToLinear(10), closeTo(10 / 255 / 12.92, 1e-12));
    expect(srgbToLinear(255), 1);
    for (var v = 0; v < 256; v++) {
      expect(linearToSrgb(srgbToLinear(v)), v);
    }
    expect(linearToSrgb(-1), 0);
    expect(linearToSrgb(2), 255);
  });

  test('Lab of reference colours', () {
    expectLab(RgbColor(255, 255, 255).toLab(), 100, 0, 0);
    expectLab(RgbColor(0, 0, 0).toLab(), 0, 0, 0);
    expectLab(RgbColor(255, 0, 0).toLab(), 53.24, 80.09, 67.20);
  });

  test('Lab and LCh round trip', () {
    final original = RgbColor(12, 200, 99);
    expect(original.toLab().toSrgb(), original);
    expect(original.toLab().toLch().toLab().toSrgb(), original);
    final lch = const LabColor(50, 0, -10).toLch();
    expect(lch.c, closeTo(10, 1e-9));
    expect(lch.h, closeTo(270, 1e-9));
  });
}
