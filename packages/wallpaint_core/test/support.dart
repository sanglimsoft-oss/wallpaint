import 'dart:typed_data';

import 'package:wallpaint_core/wallpaint_core.dart';

/// Builds an image from rows of characters mapped to colours.
RgbaImage picture(List<String> rows, Map<String, String> colors) {
  final bytes = <int>[];
  for (final row in rows) {
    for (final char in row.split('')) {
      final c = RgbColor.fromHex(colors[char]!);
      bytes.addAll([c.r, c.g, c.b, 255]);
    }
  }
  return RgbaImage(rows.first.length, rows.length, Uint8List.fromList(bytes));
}

/// Builds a mask where `#` is selected.
Mask stencil(List<String> rows) => Mask(
      rows.first.length,
      rows.length,
      Uint8List.fromList([
        for (final row in rows)
          for (final char in row.split('')) char == '#' ? 255 : 0,
      ]),
    );
