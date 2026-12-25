import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sanglimsoft_design/sanglimsoft_design.dart';
import 'package:wallpaint_core/wallpaint_core.dart';

import '../../core/l10n.dart';
import '../colors/saved_colors.dart';
import 'color_wheel.dart';
import 'swatch.dart';

final paletteProvider = Provider<List<PaletteColor>>(
  (ref) => generatePalette(),
);

/// Asks for a colour; `null` when the sheet is dismissed.
Future<RgbColor?> showColorSheet(BuildContext context, RgbColor initial) =>
    showModalBottomSheet<RgbColor>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      enableDrag: false,
      builder: (_) => ColorSheet(initial: initial),
    );

class ColorSheet extends ConsumerStatefulWidget {
  const ColorSheet({super.key, required this.initial});

  final RgbColor initial;

  @override
  ConsumerState<ColorSheet> createState() => _ColorSheetState();
}

class _ColorSheetState extends ConsumerState<ColorSheet> {
  late RgbColor _color = widget.initial;
  late HSVColor _hsv = HSVColor.fromColor(toColor(widget.initial));
  late final _hex = TextEditingController(text: widget.initial.hex);
  String? _name;
  bool _badHex = false;

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  void _select(RgbColor color, {String? name, bool fromHex = false}) {
    setState(() {
      _color = color;
      _name = name;
      _badHex = false;
      _hsv = HSVColor.fromColor(toColor(color));
      if (!fromHex) _hex.text = color.hex;
    });
  }

  void _fromWheel(HSVColor hsv) {
    final c = hsv.toColor();
    final color = RgbColor(
      (c.r * 255).round(),
      (c.g * 255).round(),
      (c.b * 255).round(),
    );
    setState(() {
      // Keep the hue even where the colour itself no longer carries it.
      _hsv = hsv;
      _color = color;
      _name = null;
      _badHex = false;
      _hex.text = color.hex;
    });
  }

  void _typed(String text) {
    try {
      _select(RgbColor.fromHex(text.trim()), fromHex: true);
    } on FormatException {
      setState(() => _badHex = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final keyboard = media.viewInsets.bottom;
    // The sheet's safe area leaves the home indicator to its content.
    final bottom = keyboard > 0 ? keyboard : media.padding.bottom;
    final height = math.min(
      media.size.height * 0.75,
      media.size.height - bottom - media.padding.top - 24,
    );
    final saved = ref.watch(savedColorsProvider).value ?? const [];
    final kept = saved.contains(_color);
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SizedBox(
        height: math.max(160, height),
        child: DefaultTabController(
          length: 3,
          child: Column(
            children: [
              TabBar(
                tabs: [
                  Tab(text: context.t('Palette', '팔레트')),
                  Tab(text: context.t('Wheel', '색상환')),
                  const Tab(text: 'HEX'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  physics: const NeverScrollableScrollPhysics(),
                  children: [_palette(saved), _wheel(), _hexField()],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                child: Row(
                  children: [
                    Swatch(_color),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _name == null ? _color.hex : '$_name ${_color.hex}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      tooltip: context.t('Keep in my colors', '내 색에 저장'),
                      icon: Icon(kept ? Icons.bookmark : Icons.bookmark_border),
                      onPressed: () {
                        final notifier = ref.read(savedColorsProvider.notifier);
                        kept ? notifier.remove(_color) : notifier.add(_color);
                      },
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(context, _color),
                      child: Text(context.t('Apply', '적용')),
                    ),
                    const SizedBox(width: 8),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cell(RgbColor color, String label, {String? name}) => Semantics(
    label: label,
    button: true,
    selected: color == _color,
    child: InkWell(
      onTap: () => _select(color, name: name),
      child: Container(
        decoration: BoxDecoration(
          color: toColor(color),
          borderRadius: slCorners,
          border: color == _color
              ? Border.all(
                  color: Theme.of(context).colorScheme.onSurface,
                  width: 3,
                )
              : null,
        ),
      ),
    ),
  );

  Widget _palette(List<RgbColor> saved) {
    final palette = ref.watch(paletteProvider);
    const grid = SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: 52,
      mainAxisSpacing: 4,
      crossAxisSpacing: 4,
    );
    return CustomScrollView(
      slivers: [
        if (saved.isNotEmpty) ...[
          SliverPadding(
            padding: const EdgeInsets.all(8),
            sliver: SliverGrid.builder(
              gridDelegate: grid,
              itemCount: saved.length,
              itemBuilder: (_, i) => _cell(saved[i], saved[i].hex),
            ),
          ),
          const SliverToBoxAdapter(child: Divider(height: 1)),
        ],
        SliverPadding(
          padding: const EdgeInsets.all(8),
          sliver: SliverGrid.builder(
            gridDelegate: grid,
            itemCount: palette.length,
            itemBuilder: (_, i) =>
                _cell(palette[i].color, palette[i].name, name: palette[i].name),
          ),
        ),
      ],
    );
  }

  Widget _wheel() => LayoutBuilder(
    builder: (context, constraints) {
      final size = math.max(
        0.0,
        math.min(constraints.maxWidth - 32, constraints.maxHeight - 64),
      );
      return SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Column(
          children: [
            const SizedBox(height: 8),
            ColorWheel(color: _hsv, onChanged: _fromWheel, size: size),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  const Icon(Icons.brightness_6_outlined),
                  Expanded(
                    child: Slider(
                      value: _hsv.value,
                      label: context.t('Brightness', '밝기'),
                      onChanged: (v) => _fromWheel(_hsv.withValue(v)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget _hexField() => SingleChildScrollView(
    padding: const EdgeInsets.all(16),
    child: TextField(
      controller: _hex,
      autocorrect: false,
      enableSuggestions: false,
      maxLength: 7,
      decoration: InputDecoration(
        labelText: context.t('HEX code', 'HEX 코드'),
        hintText: '#A8B5A0',
        errorText: _badHex
            ? context.t('Use #RRGGBB or #RGB', '#RRGGBB 또는 #RGB 로 입력하세요')
            : null,
        border: const OutlineInputBorder(),
      ),
      onChanged: _typed,
    ),
  );
}
