import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Hue around the circle, saturation outwards, at the brightness of [color].
class ColorWheel extends StatelessWidget {
  const ColorWheel({
    super.key,
    required this.color,
    required this.onChanged,
    required this.size,
  });

  final HSVColor color;
  final ValueChanged<HSVColor> onChanged;
  final double size;

  void _pick(Offset position) {
    final radius = size / 2;
    final offset = position - Offset(radius, radius);
    final degrees = math.atan2(offset.dy, offset.dx) * 180 / math.pi;
    onChanged(
      color
          .withHue((degrees + 360) % 360)
          .withSaturation((offset.distance / radius).clamp(0.0, 1.0)),
    );
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onPanDown: (d) => _pick(d.localPosition),
    onPanUpdate: (d) => _pick(d.localPosition),
    child: CustomPaint(size: Size.square(size), painter: _WheelPainter(color)),
  );
}

class _WheelPainter extends CustomPainter {
  _WheelPainter(this.color);

  final HSVColor color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = SweepGradient(
          colors: [
            for (var h = 0; h <= 360; h += 60)
              HSVColor.fromAHSV(1, h % 360, 1, 1).toColor(),
          ],
        ).createShader(rect),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFFFFFFFF), Color(0x00FFFFFF)],
        ).createShader(rect),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = Color.fromRGBO(0, 0, 0, 1 - color.value),
    );
    final angle = color.hue * math.pi / 180;
    final mark =
        center +
        Offset(math.cos(angle), math.sin(angle)) * (color.saturation * radius);
    canvas
      ..drawCircle(
        mark,
        9,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..color = Colors.black,
      )
      ..drawCircle(
        mark,
        9,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Colors.white,
      );
  }

  @override
  bool shouldRepaint(_WheelPainter old) => old.color != color;
}
