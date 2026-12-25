import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wallpaint_core/wallpaint_core.dart';

import '../../data/store.dart';

/// The user's list of kept colours, newest first.
class SavedColors extends AsyncNotifier<List<RgbColor>> {
  @override
  Future<List<RgbColor>> build() async {
    final stored = await ref.watch(projectStoreProvider).loadColors();
    final colors = <RgbColor>[];
    for (final hex in stored) {
      try {
        colors.add(RgbColor.fromHex(hex));
      } on FormatException {
        continue;
      }
    }
    return colors;
  }

  Future<void> add(RgbColor color) async {
    final current = await future;
    await _set([color, ...current.where((c) => c != color)]);
  }

  Future<void> remove(RgbColor color) async {
    final current = await future;
    await _set([...current.where((c) => c != color)]);
  }

  Future<void> _set(List<RgbColor> colors) async {
    state = AsyncData(colors);
    await ref.read(projectStoreProvider).saveColors([
      for (final c in colors) c.hex,
    ]);
  }
}

final savedColorsProvider = AsyncNotifierProvider<SavedColors, List<RgbColor>>(
  SavedColors.new,
);

/// `#AABBCC · RGB 170, 187, 204`
String describeColor(RgbColor color) =>
    '${color.hex} · RGB ${color.r}, ${color.g}, ${color.b}';
