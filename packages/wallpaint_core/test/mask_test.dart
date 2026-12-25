import 'dart:convert';
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:wallpaint_core/wallpaint_core.dart';

import 'support.dart';

void main() {
  test('union and subtract', () {
    final a = stencil(['##..']);
    final b = stencil(['.##.']);
    expect(a.union(b), stencil(['###.']));
    expect(a.subtract(b), stencil(['#...']));
    expect(() => a.union(Mask.empty(2, 2)), throwsArgumentError);
  });

  test('copies input and exposes a read-only view', () {
    final data = Uint8List(2);
    final mask = Mask(2, 1, data);
    data[0] = 255;
    expect(mask.isEmpty, isTrue);
    expect(() => mask.alpha[0] = 1, throwsUnsupportedError);
    expect(() => Mask(2, 2, data), throwsArgumentError);
    expect(() => Mask.empty(0, 1), throwsArgumentError);
  });

  test('run-length JSON round trip', () {
    final data = Uint8List(1000)..fillRange(300, 1000, 7);
    final mask = Mask(100, 10, data);
    final json = mask.toJson();
    // 300 = AC 02, 700 = BC 05.
    expect(base64.decode(json['rle']! as String), [
      0xac, 0x02, 0, 0xbc, 0x05, 7, //
    ]);
    expect(Mask.fromJson({...json, 'extra': true}), mask);
  });

  test('rejects broken input', () {
    Map<String, Object?> json(List<int> runs) => {
          'version': 1,
          'width': 2,
          'height': 2,
          'rle': base64.encode(runs),
        };
    for (final runs in [
      <int>[],
      [3, 0],
      [5, 0],
      [0, 0, 4, 0],
      [4],
      [0x80],
    ]) {
      expect(
        () => Mask.fromJson(json(runs)),
        throwsFormatException,
        reason: '$runs',
      );
    }
    final good = json([4, 1]);
    for (final bad in [
      {...good, 'version': 2},
      {...good, 'width': -2},
      {...good, 'width': 1 << 40},
      {...good, 'rle': '***'},
    ]) {
      expect(() => Mask.fromJson(bad), throwsFormatException);
    }
  });
}
