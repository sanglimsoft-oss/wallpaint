import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sanglimsoft_design/sanglimsoft_design.dart';
import 'package:wallpaint_core/wallpaint_core.dart';

import '../../core/app_info.dart';
import '../../core/l10n.dart';
import '../../data/photo_io.dart';
import '../../data/store.dart';
import '../colors/my_colors_page.dart';
import '../editor/editor_controller.dart';
import '../editor/editor_page.dart';
import '../settings/settings_page.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _recover();
    });
  }

  /// Loads a work folder, showing [error] if the picture cannot be used.
  Future<void> _open(Future<ProjectDoc?> Function() load, String error) async {
    if (_busy) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _busy = true);
    ProjectDoc? doc;
    try {
      doc = await load();
    } on Object {
      showMessage(messenger, error);
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (doc == null) return;
    final opened = doc;
    ref.invalidate(recentProjectsProvider);
    await navigator.push(
      MaterialPageRoute<void>(builder: (_) => EditorPage(doc: opened)),
    );
    if (!mounted) return;
    // The last change may still be on its way to the disk; opening the work
    // again before then would bring back the older version.
    setState(() => _busy = true);
    await ref.read(saveTrackerProvider).done;
    if (!mounted) return;
    setState(() => _busy = false);
    ref.invalidate(recentProjectsProvider);
  }

  /// Starts a work folder around a newly chosen or taken picture.
  Future<ProjectDoc> _create(Uint8List picked) async {
    final io = ref.read(photoIoProvider);
    final store = ref.read(projectStoreProvider);
    final image = await io.decode(picked);
    final id = await store.create(
      await io.encodePng(image.bytes, image.width, image.height),
    );
    return ProjectDoc(
      id: id,
      image: image,
      project: WallProject(width: image.width, height: image.height),
    );
  }

  /// Android may close the app while the camera is open.
  Future<void> _recover() => _open(() async {
    final lost = await ref.read(photoIoProvider).retrieveLost();
    return lost == null ? null : _create(lost);
  }, context.t('Could not open that picture.', '사진을 열지 못했습니다.'));

  Future<void> _pick({required bool camera}) => _open(
    () async {
      final picked = await ref.read(photoIoProvider).pick(camera: camera);
      return picked == null ? null : _create(picked);
    },
    camera
        ? context.t(
            'Could not use the camera. Check the permission in Settings.',
            '카메라를 쓸 수 없습니다. 설정에서 권한을 확인하세요.',
          )
        : context.t('Could not open that picture.', '사진을 열지 못했습니다.'),
  );

  Future<void> _resume(String id) {
    final messenger = ScaffoldMessenger.of(context);
    final damaged = context.t(
      'The saved areas are damaged. The photo was opened without them.',
      '저장된 영역이 손상되어 사진만 열었습니다.',
    );
    return _open(() async {
      final saved = await ref.read(projectStoreProvider).load(id);
      final image = await ref.read(photoIoProvider).decode(saved.photo);
      final empty = WallProject(width: image.width, height: image.height);
      var project = empty;
      final json = saved.project;
      if (json != null) {
        try {
          final stored = WallProject.decode(json);
          if (stored.width == image.width && stored.height == image.height) {
            project = stored;
          }
        } on FormatException {
          showMessage(messenger, damaged);
        }
      }
      return ProjectDoc(id: id, image: image, project: project);
    }, context.t('Could not open this work.', '작업을 열지 못했습니다.'));
  }

  Future<void> _delete(String id) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.t('Delete this work?', '이 작업을 삭제할까요?')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.t('Cancel', '취소')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.t('Delete', '삭제')),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    await ref.read(projectStoreProvider).delete(id);
    if (mounted) ref.invalidate(recentProjectsProvider);
  }

  void _push(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final recent = ref.watch(recentProjectsProvider).value ?? const [];
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t(AppInfo.nameEn, AppInfo.nameKo)),
        actions: [
          IconButton(
            tooltip: context.t('My colors', '내 색 목록'),
            icon: const Icon(Icons.bookmarks_outlined),
            onPressed: () => _push(const MyColorsPage()),
          ),
          IconButton(
            tooltip: context.t('Settings', '설정'),
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => _push(const SettingsPage()),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: _busy
              ? const LinearProgressIndicator()
              : const SizedBox(height: 4),
        ),
      ),
      bottomNavigationBar: ActionDock(
        action: ActionDot(
          icon: Icons.photo_outlined,
          tooltip: context.t('New from a photo', '사진으로 새로 만들기'),
          onPressed: _busy ? null : () => _pick(camera: false),
        ),
        title: context.t('Choose photo', '사진 고르기'),
        onTap: _busy ? null : () => _pick(camera: false),
        trailing: IconButton(
          tooltip: context.t('Take photo', '사진 찍기'),
          icon: const Icon(Icons.photo_camera_outlined),
          onPressed: _busy ? null : () => _pick(camera: true),
        ),
      ),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverList.list(
                children: [
                  Text(
                    context.t(
                      'Try a new wall colour on a photo of your room.',
                      '내 방 사진의 벽에 새 색을 입혀 보세요.',
                    ),
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 24),
                  Text(
                    context.t('Recent work', '최근 작업'),
                    style: theme.textTheme.titleSmall,
                  ),
                  if (recent.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        context.t('Nothing yet.', '아직 작업이 없습니다.'),
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                ],
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 200,
                  mainAxisSpacing: SlGap.s,
                  crossAxisSpacing: SlGap.s,
                ),
                itemCount: recent.length,
                itemBuilder: (context, i) => _tile(recent[i]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tile(ProjectSummary work) {
    final date = MaterialLocalizations.of(context)
        .formatShortDate(work.updatedAt);
    final preview = work.preview;
    const broken = Center(child: Icon(Icons.image_outlined));
    return Card(
      key: ValueKey(work.id),
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: Stack(
        fit: StackFit.expand,
        children: [
          preview == null
              ? broken
              : Image.memory(
                  preview,
                  fit: BoxFit.cover,
                  cacheWidth: 400,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => broken,
                ),
          Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: () => _resume(work.id),
              child: Semantics(label: '${context.t('Open', '열기')} $date'),
            ),
          ),
          Positioned(
            right: 4,
            top: 4,
            child: IconButton.filledTonal(
              tooltip: context.t('Delete', '삭제'),
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _delete(work.id),
            ),
          ),
        ],
      ),
    );
  }
}
