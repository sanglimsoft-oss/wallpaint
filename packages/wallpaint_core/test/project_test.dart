import 'package:test/test.dart';
import 'package:wallpaint_core/wallpaint_core.dart';

import 'support.dart';

void main() {
  final region = PaintRegion(
    id: 'a',
    mask: stencil(['#.']),
    color: RgbColor(1, 2, 3),
    opacity: 0.5,
  );
  final project = WallProject(
    width: 2,
    height: 1,
    regions: [region],
    updatedAt: DateTime.utc(2026, 1, 2, 3),
  );

  test('round trips through text', () {
    final copy = WallProject.decode(project.encode());
    expect(copy.updatedAt, project.updatedAt);
    expect(copy.regions.single.id, 'a');
    expect(copy.regions.single.mask, region.mask);
    expect(copy.regions.single.color, region.color);
    expect(copy.regions.single.layer.opacity, 0.5);
    expect(copy.copyWith(regions: []).regions, isEmpty);
  });

  test('validates regions', () {
    expect(() => WallProject(width: 3, height: 1, regions: [region]),
        throwsArgumentError);
    expect(
        () => project.copyWith(regions: [region, region]), throwsArgumentError);
    expect(() => project.regions.add(region), throwsUnsupportedError);
    expect(() => region.copyWith(id: ''), throwsArgumentError);
  });

  test('rejects broken files', () {
    for (final bad in [
      'nope',
      '[]',
      '{"version":2,"width":1,"height":1,"regions":[]}',
      '{"version":1,"width":0,"height":1,"regions":[]}',
      '{"version":1,"width":1,"height":1,"regions":[1]}',
      '{"version":1,"width":1,"height":1,"regions":[],"updatedAt":"x"}',
      project.encode().replaceFirst('"width":2', '"width":9'),
    ]) {
      expect(() => WallProject.decode(bad), throwsFormatException, reason: bad);
    }
  });
}
