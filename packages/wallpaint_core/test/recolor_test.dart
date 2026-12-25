import 'package:test/test.dart';
import 'package:wallpaint_core/wallpaint_core.dart';

import 'support.dart';

void main() {
  const colors = {'w': '#B4B4B4', 's': '#8C8C8C'};
  final blue = RgbColor(70, 110, 170);

  RgbColor pixel(List<int> bytes, int x) =>
      RgbColor(bytes[x * 4], bytes[x * 4 + 1], bytes[x * 4 + 2]);

  test('a flat wall takes exactly the new colour', () {
    final image = picture(['ww'], colors);
    final out = recolor(image, [
      PaintLayer(mask: stencil(['#.']), color: blue),
    ]);
    expect(pixel(out, 0), blue);
    expect(pixel(out, 1), RgbColor(180, 180, 180));
    expect(out[3], 255);
  });

  test('keeps the lightness difference between pixels', () {
    final image = picture(['ws'], colors);
    final before =
        image.colorAt(0, 0).toLab().l - image.colorAt(1, 0).toLab().l;
    final out = recolor(image, [
      PaintLayer(mask: stencil(['##']), color: blue),
    ]);
    final after = pixel(out, 0).toLab().l - pixel(out, 1).toLab().l;
    expect(after, closeTo(before, 0.8));
    expect(
      referenceLightness(image, stencil(['##'])),
      closeTo(
        (image.colorAt(0, 0).toLab().l + image.colorAt(1, 0).toLab().l) / 2,
        1e-9,
      ),
    );
  });

  test('opacity blends in linear light and later layers win', () {
    final image = picture(['w'], colors);
    final mask = stencil(['#']);
    final half = recolor(image, [
      PaintLayer(mask: mask, color: blue, opacity: 0.5),
    ]);
    final expected = linearToSrgb((srgbToLinear(180) + srgbToLinear(70)) / 2);
    expect(half[0], expected);
    final red = RgbColor(180, 60, 60);
    final layer = PaintLayer(mask: mask, color: blue);
    expect(pixel(recolor(image, [layer, layer.copyWith(color: red)]), 0), red);
  });

  test('empty masks and bad input', () {
    final image = picture(['w'], colors);
    expect(referenceLightness(image, Mask.empty(1, 1)), isNull);
    expect(
      recolor(image, [PaintLayer(mask: Mask.empty(1, 1), color: blue)]),
      image.bytes,
    );
    expect(
      () => referenceLightness(image, Mask.empty(2, 1)),
      throwsArgumentError,
    );
    expect(
      () => PaintLayer(mask: Mask.empty(1, 1), color: blue, opacity: 2),
      throwsArgumentError,
    );
  });
}
