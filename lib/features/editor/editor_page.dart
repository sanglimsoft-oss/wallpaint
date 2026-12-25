import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sanglimsoft_design/sanglimsoft_design.dart';

import '../../core/l10n.dart';
import '../color/color_sheet.dart';
import '../color/swatch.dart';
import '../result/result_page.dart';
import 'editor_controller.dart';
import 'paint_canvas.dart';

class EditorPage extends ConsumerWidget {
  const EditorPage({super.key, required this.doc});

  final ProjectDoc doc;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = editorProvider(doc);
    final state = ref.watch(provider);
    final controller = ref.read(provider.notifier);
    ref.listen(provider.select((s) => s.failed), (_, failed) {
      if (failed) {
        showMessage(
          ScaffoldMessenger.of(context),
          context.t('Could not apply the change.', '변경을 적용하지 못했습니다.'),
        );
      }
    });
    final compare = state.regions.isEmpty || state.busy
        ? null
        : () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => ResultPage(doc: doc)));
    return Scaffold(
      bottomNavigationBar: ActionDock(
        action: ActionDot(
          icon: Icons.compare,
          tooltip: context.t('Compare and save', '비교·저장'),
          onPressed: compare,
        ),
        title: context.t('Compare and save', '비교·저장'),
        onTap: compare,
      ),
      appBar: AppBar(
        title: Text(context.t('Paint', '칠하기')),
        actions: [
          IconButton(
            tooltip: context.t('Undo', '되돌리기'),
            icon: const Icon(Icons.undo),
            onPressed: state.canUndo && !state.busy ? controller.undo : null,
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: state.busy
              ? const LinearProgressIndicator()
              : const SizedBox(height: 4),
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final canvas = Padding(
              padding: const EdgeInsets.symmetric(horizontal: SlGap.m),
              child: Material(
                color: Theme.of(context).colorScheme.surfaceContainer,
                borderRadius: slCorners,
                clipBehavior: Clip.antiAlias,
                child: PaintCanvas(doc: doc),
              ),
            );
            final panel = SingleChildScrollView(child: _Panel(doc: doc));
            if (constraints.maxWidth > constraints.maxHeight) {
              return Row(
                children: [
                  Expanded(child: canvas),
                  SizedBox(width: 300, child: panel),
                ],
              );
            }
            return Column(
              children: [
                Expanded(child: canvas),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: constraints.maxHeight * 0.6,
                  ),
                  child: panel,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Panel extends ConsumerWidget {
  const _Panel({required this.doc});

  final ProjectDoc doc;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = editorProvider(doc);
    final state = ref.watch(provider);
    final controller = ref.read(provider.notifier);
    final active = state.active;
    final small = Theme.of(context).textTheme.bodySmall;

    Widget tool(EditTool value, IconData icon, String label) => Expanded(
      child: IconButton(
        tooltip: label,
        isSelected: state.tool == value,
        style: IconButton.styleFrom(
          backgroundColor: state.tool == value
              ? Theme.of(context).colorScheme.primary
              : null,
          foregroundColor: state.tool == value
              ? Theme.of(context).colorScheme.onPrimary
              : null,
        ),
        icon: Icon(icon),
        onPressed: () => controller.setTool(value),
      ),
    );

    final hint = switch (state.tool) {
      EditTool.select => context.t(
        'Tap a wall. The slider sets how far the selection reaches.',
        '벽을 누르세요. 슬라이더로 선택 범위를 조절합니다.',
      ),
      EditTool.brush => context.t('Drag to add paint.', '문질러서 칠할 곳을 더합니다.'),
      EditTool.erase => context.t('Drag to remove paint.', '문질러서 칠을 지웁니다.'),
      EditTool.move => context.t(
        'Pinch to zoom, drag to move.',
        '두 손가락으로 확대하고 끌어서 옮깁니다.',
      ),
    };

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 56,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            children: [
              for (var i = 0; i < state.regions.length; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: Swatch(state.regions[i].color, size: 18),
                    showCheckmark: false,
                    label: Text('${context.t('Area', '영역')} ${i + 1}'),
                    selected: active == i,
                    onSelected: (_) => controller.activate(i),
                  ),
                ),
              ChoiceChip(
                avatar: const Icon(Icons.add),
                showCheckmark: false,
                label: Text(context.t('New area', '새 영역')),
                selected: active == null,
                onSelected: (_) => controller.activate(null),
              ),
              if (active != null)
                IconButton(
                  tooltip: context.t('Delete area', '영역 삭제'),
                  icon: const Icon(Icons.delete_outline),
                  onPressed: controller.removeActive,
                ),
            ],
          ),
        ),
        Row(
          children: [
            tool(
              EditTool.select,
              Icons.touch_app_outlined,
              context.t('Select wall', '벽 선택'),
            ),
            tool(EditTool.brush, Icons.brush_outlined, context.t('Brush', '붓')),
            tool(
              EditTool.erase,
              Icons.auto_fix_normal_outlined,
              context.t('Eraser', '지우개'),
            ),
            tool(
              EditTool.move,
              Icons.zoom_in,
              context.t('Zoom and move', '확대·이동'),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(hint, style: small, textAlign: TextAlign.center),
        ),
        if (state.tool == EditTool.select)
          Slider(
            key: const Key('tolerance'),
            value: state.tolerance,
            min: 4,
            max: 40,
            semanticFormatterCallback: (v) =>
                '${context.t('Range', '범위')} ${v.round()}',
            onChanged: controller.setTolerance,
            onChangeEnd: (_) => controller.reselect(),
          )
        else if (state.tool != EditTool.move)
          Slider(
            key: const Key('brushSize'),
            value: state.brushSize,
            min: 0.005,
            max: 0.08,
            semanticFormatterCallback: (v) =>
                '${context.t('Brush size', '붓 크기')} ${(v * 1000).round()}',
            onChanged: controller.setBrushSize,
          ),
        if (active != null)
          _Strength(
            key: ValueKey((active, state.regions[active].opacity)),
            value: state.regions[active].opacity,
            onChangeEnd: controller.setOpacity,
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: OutlinedButton(
            onPressed: () async {
              final color = await showColorSheet(context, state.color);
              if (color != null && context.mounted) {
                await controller.setColor(color);
              }
            },
            child: Row(
              children: [
                Swatch(state.color, size: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '${context.t('Color', '색 고르기')} ${state.color.hex}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            context.t(
              'Screen colours may differ from real paint.',
              '화면의 색은 실제 페인트 색과 다를 수 있습니다.',
            ),
            style: small,
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }
}

/// How strongly the active area is painted; repaints once the drag ends.
class _Strength extends StatefulWidget {
  const _Strength({super.key, required this.value, required this.onChangeEnd});

  final double value;
  final ValueChanged<double> onChangeEnd;

  @override
  State<_Strength> createState() => _StrengthState();
}

class _StrengthState extends State<_Strength> {
  late var _value = widget.value;

  @override
  Widget build(BuildContext context) {
    final label =
        '${context.t('Paint strength', '칠 농도')} ${(_value * 100).round()}%';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Flexible(child: Text(label)),
          Expanded(
            flex: 2,
            child: Slider(
              key: const Key('opacity'),
              value: _value,
              min: 0.1,
              semanticFormatterCallback: (_) => label,
              onChanged: (v) => setState(() => _value = v),
              onChangeEnd: widget.onChangeEnd,
            ),
          ),
        ],
      ),
    );
  }
}
