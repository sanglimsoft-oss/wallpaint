import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n.dart';
import '../../data/jobs.dart';
import '../../data/photo_io.dart';
import '../../data/worker.dart';
import '../color/swatch.dart';
import '../colors/saved_colors.dart';
import '../editor/editor_controller.dart';
import '../editor/photo_view.dart';

/// Before and after, saving and sharing.
class ResultPage extends ConsumerStatefulWidget {
  const ResultPage({super.key, required this.doc});

  final ProjectDoc doc;

  @override
  ConsumerState<ResultPage> createState() => _ResultPageState();
}

class _ResultPageState extends ConsumerState<ResultPage> {
  double _split = 0.5;
  bool _busy = false;
  late final Uint8List _before = widget.doc.image.bytes;

  Future<Uint8List> _png(Uint8List after, {required bool pair}) async {
    final image = widget.doc.image;
    final io = ref.read(photoIoProvider);
    if (!pair) return io.encodePng(after, image.width, image.height);
    final joined = await ref.read(workerProvider).run(joinPair, (
      before: _before,
      after: after,
      width: image.width,
      height: image.height,
    ));
    return io.encodePng(joined.bytes, joined.width, joined.height);
  }

  Future<void> _run(Future<String?> Function() action) async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.t('Something went wrong.', '처리하지 못했습니다.');
    setState(() => _busy = true);
    String? message;
    try {
      message = await action();
    } on Object {
      message = failed;
    }
    if (mounted) setState(() => _busy = false);
    if (message != null) showMessage(messenger, message);
  }

  Future<void> _save(Uint8List after, {required bool pair}) {
    final saved = context.t('Saved to your photos.', '사진에 저장했습니다.');
    final denied = context.t(
      'Allow adding photos in Settings to save.',
      '저장하려면 설정에서 사진 추가를 허용하세요.',
    );
    // Read before any await: the page may be closed while the file is made.
    final io = ref.read(photoIoProvider);
    return _run(() async {
      final png = await _png(after, pair: pair);
      final ok = await io.saveToGallery(
        png,
        'wall-${DateTime.now().millisecondsSinceEpoch}',
      );
      return ok ? saved : denied;
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(editorProvider(widget.doc));
    final image = widget.doc.image;
    final colors = {for (final r in state.regions) r.color}.toList();
    final kept = ref.watch(savedColorsProvider).value ?? const [];
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('Compare and save', '비교·저장')),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: _busy
              ? const LinearProgressIndicator()
              : const SizedBox(height: 4),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.5,
              ),
              child: Center(
                child: AspectRatio(
                  aspectRatio: image.width / image.height,
                  child: _compare(state.pixels),
                ),
              ),
            ),
            Slider(
              value: _split,
              semanticFormatterCallback: (v) =>
                  '${context.t('Before', '전')} ${(v * 100).round()}%',
              onChanged: (v) => setState(() => _split = v),
            ),
            Text(
              context.t('Left: before · right: after', '왼쪽: 칠하기 전 · 오른쪽: 칠한 뒤'),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _busy ? null : () => _save(state.pixels, pair: false),
              icon: const Icon(Icons.save_alt),
              label: Text(context.t('Save painted photo', '칠한 사진 저장')),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _save(state.pixels, pair: true),
              icon: const Icon(Icons.splitscreen),
              label: Text(context.t('Save before and after', '전·후 붙여 저장')),
            ),
            const SizedBox(height: 8),
            Builder(
              builder: (context) => OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () {
                        final origin = originOf(context);
                        final io = ref.read(photoIoProvider);
                        _run(() async {
                          final png = await _png(state.pixels, pair: true);
                          await io.sharePng(png, 'wall-colors', origin);
                          return null;
                        });
                      },
                icon: const Icon(Icons.share_outlined),
                label: Text(context.t('Share before and after', '전·후 공유')),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              context.t('Colors used', '사용한 색'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            for (final color in colors)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Swatch(color),
                title: Text(color.hex),
                subtitle: Text('RGB ${color.r}, ${color.g}, ${color.b}'),
                trailing: IconButton(
                  tooltip: context.t('Keep in my colors', '내 색에 저장'),
                  icon: Icon(
                    kept.contains(color)
                        ? Icons.bookmark
                        : Icons.bookmark_border,
                  ),
                  onPressed: () {
                    final notifier = ref.read(savedColorsProvider.notifier);
                    kept.contains(color)
                        ? notifier.remove(color)
                        : notifier.add(color);
                  },
                ),
              ),
            Builder(
              builder: (context) => TextButton.icon(
                onPressed: () => ref
                    .read(photoIoProvider)
                    .shareText(
                      colors.map(describeColor).join('\n'),
                      originOf(context),
                    ),
                icon: const Icon(Icons.share_outlined),
                label: Text(context.t('Share color codes', '색 코드 공유')),
              ),
            ),
            Text(
              context.t(
                'Screen colours may differ from real paint.',
                '화면의 색은 실제 페인트 색과 다를 수 있습니다.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _compare(Uint8List after) {
    final image = widget.doc.image;
    return LayoutBuilder(
      builder: (context, constraints) {
        void drag(Offset p) => setState(
          () => _split = (p.dx / constraints.maxWidth).clamp(0.0, 1.0),
        );
        return GestureDetector(
          onTapDown: (d) => drag(d.localPosition),
          onHorizontalDragUpdate: (d) => drag(d.localPosition),
          child: Stack(
            fit: StackFit.expand,
            children: [
              RgbaView(pixels: after, width: image.width, height: image.height),
              ClipRect(
                clipper: _LeftClip(_split),
                child: RgbaView(
                  pixels: _before,
                  width: image.width,
                  height: image.height,
                ),
              ),
              Align(
                alignment: Alignment(_split * 2 - 1, 0),
                child: Container(width: 2, color: Colors.white),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _LeftClip extends CustomClipper<Rect> {
  _LeftClip(this.share);

  final double share;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width * share, size.height);

  @override
  bool shouldReclip(_LeftClip old) => old.share != share;
}
