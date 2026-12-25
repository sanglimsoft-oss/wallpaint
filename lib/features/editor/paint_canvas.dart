import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wallpaint_core/wallpaint_core.dart';

import 'editor_controller.dart';
import 'photo_view.dart';

/// The photo: tap to select, drag to brush, or pinch to zoom in move mode.
class PaintCanvas extends ConsumerStatefulWidget {
  const PaintCanvas({super.key, required this.doc});

  final ProjectDoc doc;

  @override
  ConsumerState<PaintCanvas> createState() => _PaintCanvasState();
}

class _PaintCanvasState extends ConsumerState<PaintCanvas> {
  List<Offset> _trail = const [];

  @override
  Widget build(BuildContext context) {
    final provider = editorProvider(widget.doc);
    final state = ref.watch(provider);
    final controller = ref.read(provider.notifier);
    final image = widget.doc.image;
    final tool = state.tool;
    final drawing = tool == EditTool.brush || tool == EditTool.erase;
    final moving = tool == EditTool.move;
    return InteractiveViewer(
      maxScale: 6,
      panEnabled: moving,
      scaleEnabled: moving,
      child: Center(
        child: AspectRatio(
          aspectRatio: image.width / image.height,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final ratio = image.width / constraints.maxWidth;
              BrushPoint toPhoto(Offset p) =>
                  (x: p.dx * ratio, y: p.dy * ratio);
              void finish() {
                final points = [for (final p in _trail) toPhoto(p)];
                setState(() => _trail = const []);
                controller.stroke(points);
              }

              return GestureDetector(
                key: const Key('photo'),
                behavior: HitTestBehavior.opaque,
                // A stroke starts where the finger landed, not after the slop.
                dragStartBehavior: DragStartBehavior.down,
                onTapUp: tool == EditTool.select
                    ? (d) {
                        final p = toPhoto(d.localPosition);
                        controller.select(
                          p.x.floor().clamp(0, image.width - 1),
                          p.y.floor().clamp(0, image.height - 1),
                        );
                      }
                    : drawing
                    ? (d) => controller.stroke([toPhoto(d.localPosition)])
                    : null,
                onPanStart: drawing
                    ? (d) => setState(() => _trail = [d.localPosition])
                    : null,
                onPanUpdate: drawing
                    ? (d) =>
                          setState(() => _trail = [..._trail, d.localPosition])
                    : null,
                onPanEnd: drawing ? (_) => finish() : null,
                onPanCancel: drawing
                    ? () => setState(() => _trail = const [])
                    : null,
                child: CustomPaint(
                  foregroundPainter: _TrailPainter(
                    _trail,
                    state.brushSize *
                        math.max(image.width, image.height) /
                        ratio,
                    tool == EditTool.erase
                        ? Colors.white54
                        : Color.fromARGB(
                            140,
                            state.color.r,
                            state.color.g,
                            state.color.b,
                          ),
                  ),
                  child: RgbaView(
                    pixels: state.pixels,
                    width: image.width,
                    height: image.height,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _TrailPainter extends CustomPainter {
  _TrailPainter(this.points, this.radius, this.color);

  final List<Offset> points;
  final double radius;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points) {
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = radius * 2
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_TrailPainter old) => old.points != points;
}
