// Walks through the main screens with a drawn room. To save them for the README:
// SHOTS=1 flutter test test/readme
import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wallpaint/app.dart';
import 'package:wallpaint/data/photo_io.dart';
import 'package:wallpaint/data/store.dart';
import 'package:wallpaint/data/worker.dart';
import 'package:wallpaint_core/wallpaint_core.dart';

import 'shot.dart';

const _width = 600, _height = 750;

/// A drawn room standing in for the user's photo; the wall fills the middle.
Uint8List _room() {
  final bytes = Uint8List(_width * _height * 4);
  void fill(int left, int top, int width, int height, int rgb) {
    for (var y = top; y < top + height; y++) {
      for (var x = left; x < left + width; x++) {
        // Light falls from the left, so the shading shows after painting.
        final shade = 1.04 - 0.16 * x / _width;
        final i = (y * _width + x) * 4;
        for (final (c, shift) in [16, 8, 0].indexed) {
          bytes[i + c] = (((rgb >> shift) & 0xFF) * shade).round().clamp(
            0,
            255,
          );
        }
        bytes[i + 3] = 255;
      }
    }
  }

  fill(0, 0, _width, 560, 0xD9D2C5); // wall
  fill(0, 560, _width, 190, 0x8A6A4F); // floor
  fill(0, 560, _width, 14, 0xF4F1EA); // skirting
  fill(60, 90, 170, 210, 0xF4F1EA); // window frame
  fill(72, 102, 146, 186, 0x9CC7E0); // glass
  fill(380, 140, 140, 100, 0x4A4A52); // picture frame
  fill(392, 152, 116, 76, 0xE7B66B);
  fill(150, 430, 340, 110, 0x3F6B5C); // sofa back
  fill(120, 500, 400, 100, 0x34584C); // sofa seat
  fill(140, 600, 20, 30, 0x2E2620);
  fill(480, 600, 20, 30, 0x2E2620);
  return bytes;
}

Future<Uint8List> _png(Uint8List rgba, int width, int height) async {
  final done = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    rgba,
    width,
    height,
    ui.PixelFormat.rgba8888,
    done.complete,
  );
  final image = await done.future;
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

class _SyncWorker extends Worker {
  const _SyncWorker();

  @override
  Future<R> run<Q, R>(ComputeCallback<Q, R> job, Q message) async =>
      job(message);
}

class _FakeIo extends PhotoIo {
  _FakeIo(this.photo);

  final Uint8List photo;

  @override
  Future<Uint8List?> pick({required bool camera}) async => photo;

  @override
  Future<Uint8List?> retrieveLost() async => null;

  @override
  Future<RgbaImage> decode(Uint8List encoded) async =>
      RgbaImage(_width, _height, _room());

  @override
  Future<Uint8List> encodePng(Uint8List rgba, int width, int height) =>
      _png(rgba, width, height);

  @override
  Future<bool> saveToGallery(Uint8List png, String name) async => true;
}

class _MemoryStore implements ProjectStore {
  _MemoryStore(this.photo);

  final Uint8List photo;
  final projects = <String, String?>{};
  final previews = <String, Uint8List>{};
  var colors = <String>[];

  @override
  Future<List<ProjectSummary>> list() async => [
    for (final id in projects.keys)
      (
        id: id,
        updatedAt: DateTime(2026, 12, 19),
        preview: previews[id] ?? photo,
      ),
  ];

  @override
  Future<String> create(Uint8List photo) async {
    final id = '${projects.length + 1}';
    projects[id] = null;
    return id;
  }

  @override
  Future<({Uint8List photo, String? project})> load(String id) async =>
      (photo: photo, project: projects[id]);

  @override
  Future<void> save(String id, String project, Uint8List? preview) async {
    projects[id] = project;
    if (preview != null) previews[id] = preview;
  }

  @override
  Future<void> delete(String id) async => projects.remove(id);

  @override
  Future<List<String>> loadColors() async => colors;

  @override
  Future<void> saveColors(List<String> next) async => colors = next;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 15; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(loadShotFonts);

  testWidgets('screenshots', (tester) async {
    usePhone(tester);
    late final Uint8List photo;
    await tester.runAsync(
      () async => photo = await _png(_room(), _width, _height),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          projectStoreProvider.overrideWithValue(_MemoryStore(photo)),
          photoIoProvider.overrideWithValue(_FakeIo(photo)),
          workerProvider.overrideWithValue(const _SyncWorker()),
        ],
        child: const App(),
      ),
    );
    await _settle(tester);

    await tester.tap(find.text('Choose photo'));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('photo')));
    await _settle(tester);
    await saveShot(tester, 'editor');

    await tester.tap(find.byTooltip('Compare and save'));
    await _settle(tester);
    await saveShot(tester, 'result');

    await tester.tap(find.byType(BackButton));
    await _settle(tester);
    await tester.tap(find.byType(BackButton));
    await _settle(tester);
    await saveShot(tester, 'home');
  });
}
