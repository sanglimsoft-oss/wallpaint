import 'package:test/test.dart';
import 'package:wallpaint_core/wallpaint_core.dart';

void main() {
  test('CIEDE2000 matches the published Sharma samples', () {
    const samples = <List<double>>[
      [50, 2.6772, -79.7751, 50, 0, -82.7485, 2.0425],
      [50, 3.1571, -77.2803, 50, 0, -82.7485, 2.8615],
      [50, 2.8361, -74.0200, 50, 0, -82.7485, 3.4412],
      [50, -1.3802, -84.2814, 50, 0, -82.7485, 1.0000],
      [50, 0, 0, 50, -1, 2, 2.3669],
      [50, 2.49, -0.001, 50, -2.49, 0.0009, 7.1792],
      [50, 2.49, -0.001, 50, -2.49, 0.0011, 7.2195],
      [50, -0.001, 2.49, 50, 0.0009, -2.49, 4.8045],
      [50, 2.5, 0, 73, 25, -18, 27.1492],
      [50, 2.5, 0, 61, -5, 29, 22.8977],
      [50, 2.5, 0, 56, -27, -3, 31.9030],
      [50, 2.5, 0, 58, 24, 15, 19.4535],
      [60.2574, -34.0099, 36.2677, 60.4626, -34.1751, 39.4387, 1.2644],
      [2.0776, 0.0795, -1.1350, 0.9033, -0.0636, -0.5514, 0.9082],
    ];
    for (final s in samples) {
      final first = LabColor(s[0], s[1], s[2]);
      final second = LabColor(s[3], s[4], s[5]);
      expect(ciede2000(first, second), closeTo(s[6], 1e-4), reason: '$s');
      expect(ciede2000(second, first), closeTo(s[6], 1e-4), reason: '$s');
    }
  });

  test('contrast ratio', () {
    final white = RgbColor(255, 255, 255);
    final black = RgbColor(0, 0, 0);
    expect(contrastRatio(white, black), closeTo(21, 1e-9));
    expect(contrastRatio(black, white), closeTo(21, 1e-9));
    expect(contrastRatio(white, white), 1);
    expect(relativeLuminance(RgbColor(255, 0, 0)), closeTo(0.2126, 1e-12));
  });
}
