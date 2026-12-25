import 'package:test/test.dart';
import 'package:wallpaint_core/wallpaint_core.dart';

import 'support.dart';

void main() {
  test('dot and segment', () {
    final empty = Mask.empty(5, 3);
    final brush = Brush(radius: 1);
    expect(
      brush.stroke(empty, [(x: 2, y: 1)]),
      stencil(['..#..', '.###.', '..#..']),
    );
    expect(
      brush.stroke(empty, [(x: 1, y: 1), (x: 3, y: 1)]),
      stencil(['.###.', '#####', '.###.']),
    );
  });

  test('softness fades linearly', () {
    final soft = Brush(radius: 2, softness: 1);
    final mask = soft.stroke(Mask.empty(4, 1), [(x: 0, y: 0)]);
    expect(mask.alpha, [255, 128, 0, 0]);
  });

  test('eraser removes and off-canvas strokes do nothing', () {
    final full = stencil(['#####']);
    final eraser = Brush(radius: 1, erase: true);
    expect(eraser.stroke(full, [(x: 0, y: 0)]), stencil(['..###']));
    expect(eraser.stroke(full, [(x: 50, y: 50)]), full);
    expect(eraser.stroke(full, []), full);
    expect(eraser.copyWith(erase: false).erase, isFalse);
  });

  test('rejects bad settings', () {
    expect(() => Brush(radius: 0), throwsArgumentError);
    expect(() => Brush(radius: 1, softness: 2), throwsArgumentError);
    expect(
      () => Brush(radius: 1).stroke(Mask.empty(1, 1), [(x: double.nan, y: 0)]),
      throwsArgumentError,
    );
  });
}
