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
  testWidgets('the strength of an area is saved', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 900);
    addTearDown(tester.view.reset);
    tester.platformDispatcher.localesTestValue = [const Locale('en')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final store = _MemoryStore();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          projectStoreProvider.overrideWithValue(store),
          photoIoProvider.overrideWithValue(_FakeIo()),
          workerProvider.overrideWithValue(const _SyncWorker()),
        ],
        child: const App(),
      ),
    );
    await tester.pumpAndSettle();
    // The progress bar animates while work runs, so settle in fixed steps.
    Future<void> wait() async {
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await tester.tap(find.text('Choose photo'));
    await wait();
    await tester.tap(find.byKey(const Key('photo')));
    await wait();
    final slider = find.byKey(const Key('opacity'));
    await tester.ensureVisible(slider);
    await tester.drag(slider, const Offset(-500, 0));
    await wait();

    final region = WallProject.decode(store.projects['1']!).regions.single;
    expect(region.opacity, closeTo(0.1, 0.001));
    expect(find.textContaining('Paint strength 10%'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
