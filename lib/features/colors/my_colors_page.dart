import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n.dart';
import '../../data/photo_io.dart';
import '../color/swatch.dart';
import 'saved_colors.dart';

class MyColorsPage extends ConsumerWidget {
  const MyColorsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = ref.watch(savedColorsProvider).value ?? const [];
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('My colors', '내 색 목록')),
        actions: [
          if (colors.isNotEmpty)
            Builder(
              builder: (context) => IconButton(
                tooltip: context.t('Share list', '목록 공유'),
                icon: const Icon(Icons.share_outlined),
                onPressed: () => ref
                    .read(photoIoProvider)
                    .shareText(
                      colors.map(describeColor).join('\n'),
                      originOf(context),
                    ),
              ),
            ),
        ],
      ),
      body: colors.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  context.t(
                    'Colors you keep will appear here.',
                    '저장한 색이 여기에 모입니다.',
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView(
              children: [
                for (final color in colors)
                  ListTile(
                    leading: Swatch(color),
                    title: Text(color.hex),
                    subtitle: Text('RGB ${color.r}, ${color.g}, ${color.b}'),
                    onTap: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      final copied = context.t('Copied', '복사했습니다');
                      await Clipboard.setData(ClipboardData(text: color.hex));
                      showMessage(messenger, '$copied ${color.hex}');
                    },
                    trailing: IconButton(
                      tooltip: context.t('Remove', '삭제'),
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () =>
                          ref.read(savedColorsProvider.notifier).remove(color),
                    ),
                  ),
              ],
            ),
    );
  }
}
