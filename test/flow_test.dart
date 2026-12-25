import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wallpaint/app.dart';
import 'package:wallpaint/data/photo_io.dart';
import 'package:wallpaint/data/store.dart';
import 'package:wallpaint/data/worker.dart';
import 'package:wallpaint_core/wallpaint_core.dart';

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJ'
  'AAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

class _SyncWorker extends Worker {
  const _SyncWorker();

  @override
  Future<R> run<Q, R>(ComputeCallback<Q, R> job, Q message) async =>
      job(message);
}

class _FakeIo extends PhotoIo {
  final saved = <String>[];

  @override
  Future<Uint8List?> pick({required bool camera}) async => _png;

  @override
  Future<Uint8List?> retrieveLost() async => null;

  @override
  Future<RgbaImage> decode(Uint8List encoded) async =>
      RgbaImage(40, 30, Uint8List(40 * 30 * 4)..fillRange(0, 40 * 30 * 4, 200));

  @override
  Future<Uint8List> encodePng(Uint8List rgba, int width, int height) async =>
      _png;

  @override
  Future<bool> saveToGallery(Uint8List png, String name) async {
    saved.add(name);
    return true;
  }
}

class _MemoryStore implements ProjectStore {
  final projects = <String, String?>{};
  var colors = <String>[];

  @override
  Future<List<ProjectSummary>> list() async => [
    for (final id in projects.keys)
      (id: id, updatedAt: DateTime(2026), preview: _png),
  ];

  @override
  Future<String> create(Uint8List photo) async {
    final id = '${projects.length + 1}';
    projects[id] = null;
    return id;
  }

  @override
  Future<({Uint8List photo, String? project})> load(String id) async =>
      (photo: _png, project: projects[id]);

  @override
  Future<void> save(String id, String project, Uint8List? preview) async =>
      projects[id] = project;

  @override
  Future<void> delete(String id) async => projects.remove(id);

  @override
  Future<List<String>> loadColors() async => colors;

  @override
  Future<void> saveColors(List<String> next) async => colors = next;
}

void main() {
  Future<void> start(
    WidgetTester tester,
    _MemoryStore store,
    _FakeIo io, {
    Locale locale = const Locale('en'),
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.reset);
    tester.platformDispatcher.localesTestValue = [locale];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          projectStoreProvider.overrideWithValue(store),
          photoIoProvider.overrideWithValue(io),
          workerProvider.overrideWithValue(const _SyncWorker()),
        ],
        child: const App(),
      ),
    );
    await tester.pumpAndSettle();
  }

  // The progress bar animates while work runs, so settle in fixed steps.
  Future<void> wait(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('choose a photo, paint a wall and save it', (tester) async {
    final store = _MemoryStore();
    final io = _FakeIo();
    await start(tester, store, io);

    await tester.tap(find.text('Choose photo'));
    await wait(tester);
    await tester.tap(find.byKey(const Key('photo')));
    await wait(tester);
    expect(find.text('Area 1'), findsOneWidget);
    expect(WallProject.decode(store.projects['1']!).regions, hasLength(1));

    await tester.tap(find.byTooltip('Compare and save'));
    await wait(tester);
    await tester.scrollUntilVisible(
      find.text('Save painted photo'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Save painted photo'));
    await wait(tester);
    expect(io.saved, hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('saved areas come back after a restart', (tester) async {
    final store = _MemoryStore();
    await start(tester, store, _FakeIo());
    await tester.tap(find.text('Choose photo'));
    await wait(tester);
    await tester.tap(find.byKey(const Key('photo')));
    await wait(tester);

    await tester.pumpWidget(const SizedBox());
    await start(tester, store, _FakeIo());
    await tester.tap(find.byKey(const ValueKey('1')));
    await wait(tester);
    expect(find.text('Area 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('damaged areas still open the photo', (tester) async {
    final store = _MemoryStore()..projects['1'] = '{"version":1';
    await start(tester, store, _FakeIo());
    await tester.tap(find.byKey(const ValueKey('1')));
    await wait(tester);
    expect(find.byKey(const Key('photo')), findsOneWidget);
    expect(find.textContaining('damaged'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pick a colour by HEX and keep it', (tester) async {
    final store = _MemoryStore();
    await start(tester, store, _FakeIo(), locale: const Locale('ko'));

    await tester.tap(find.text('사진 고르기'));
    await wait(tester);
    await tester.tap(find.textContaining('색 고르기'));
    await wait(tester);
    await tester.tap(find.text('색상환'));
    await wait(tester);
    await tester.tap(find.text('HEX'));
    await wait(tester);
    await tester.enterText(find.byType(TextField), '#336699');
    await tester.tap(find.byTooltip('내 색에 저장'));
    await tester.tap(find.text('적용'));
    await wait(tester);
    expect(store.colors, ['#336699']);
    expect(find.textContaining('#336699'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
