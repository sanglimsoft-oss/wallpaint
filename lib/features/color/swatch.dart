import 'package:flutter/material.dart';
import 'package:wallpaint_core/wallpaint_core.dart';

Color toColor(RgbColor c) => Color.fromARGB(255, c.r, c.g, c.b);

/// The screen rectangle of [context], needed by the iPad share sheet.
Rect originOf(BuildContext context) {
  final box = context.findRenderObject();
  if (box is RenderBox && box.hasSize) {
    return box.localToGlobal(Offset.zero) & box.size;
  }
  return const Rect.fromLTWH(0, 0, 1, 1);
}

/// A small square of paint with a visible edge in both themes.
class Swatch extends StatelessWidget {
  const Swatch(this.color, {super.key, this.size = 36});

  final RgbColor color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: toColor(color),
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: Theme.of(context).colorScheme.outline),
    ),
  );
}
