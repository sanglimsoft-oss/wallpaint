import 'package:test/test.dart';
import 'package:wallpaint_core/wallpaint_core.dart';

import 'support.dart';

void main() {
  const colors = {'w': '#C8C8C8', 's': '#969696', 'r': '#C83C3C'};

  test('fills only the connected area of similar colour', () {
    final image = picture(['wwrww', 'wwrww', 'rrrww'], colors);
    expect(floodFill(image, 0, 0), stencil(['##...', '##...', '.....']));
    expect(floodFill(image, 4, 2), stencil(['...##', '...##', '...##']));
  });

  test('follows a concave shape', () {
    final image = picture(['wrwww', 'wrwrw', 'wwwrw'], colors);
    expect(floodFill(image, 0, 0), stencil(['#.###', '#.#.#', '###.#']));
  });

  test('a low lightness weight crosses shadows', () {
    // #C8 to #96 is about 18 units of L and no change in a or b.
    final image = picture(['wsr'], colors);
    expect(floodFill(image, 0, 0), stencil(['##.']));
    expect(floodFill(image, 0, 0, lightnessWeight: 1), stencil(['#..']));
  });

  test('rejects bad arguments', () {
    final image = picture(['w'], colors);
    expect(() => floodFill(image, 1, 0), throwsRangeError);
    expect(() => floodFill(image, 0, 0, tolerance: -1), throwsArgumentError);
  });

  test('fills enclosed holes up to the area limit', () {
    final mask = stencil(['#####.', '#.#..#', '###..#', '..####']);
    final filled = stencil(['#####.', '######', '######', '..####']);
    expect(fillHoles(mask), filled);
    expect(
      fillHoles(mask, maxArea: 1),
      stencil(['#####.', '###..#', '###..#', '..####']),
    );
    expect(fillHoles(stencil(['#.#'])), stencil(['#.#']));
  });

  test('feather averages neighbours and repeats edges', () {
    final soft = feather(stencil(['..##']), 1);
    expect(soft.alpha, [0, 85, 170, 255]);
    expect(feather(soft, 0), soft);
    expect(() => feather(soft, -1), throwsRangeError);
  });
}
