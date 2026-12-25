import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

typedef ProjectSummary = ({String id, DateTime updatedAt, Uint8List? preview});

/// Work folders (photo copy, `project.json`, preview) and saved colours.
abstract class ProjectStore {
  /// Saved work, newest first.
  Future<List<ProjectSummary>> list();

  /// Makes a work folder around [photo] and returns its id.
  Future<String> create(Uint8List photo);

  Future<({Uint8List photo, String? project})> load(String id);

  Future<void> save(String id, String project, Uint8List? preview);

  Future<void> delete(String id);

  Future<List<String>> loadColors();

  Future<void> saveColors(List<String> colors);
}

class FileProjectStore implements ProjectStore {
  FileProjectStore([Future<Directory> Function()? root])
    : _root = root ?? getApplicationDocumentsDirectory;

  final Future<Directory> Function() _root;

  Future<Directory> _projects() async =>
      Directory('${(await _root()).path}/projects').create(recursive: true);

  Future<Directory> _folder(String id) async =>
      Directory('${(await _projects()).path}/$id');

  // Writing beside the target first keeps the old file if the app is killed.
  Future<void> _write(String path, List<int> bytes) async {
    final temporary = File('$path.tmp');
    await temporary.writeAsBytes(bytes, flush: true);
    await temporary.rename(path);
  }

  @override
  Future<List<ProjectSummary>> list() async {
    final found = <ProjectSummary>[];
    await for (final entry in (await _projects()).list()) {
      if (entry is! Directory) continue;
      final photo = File('${entry.path}/photo.png');
      if (!await photo.exists()) continue;
      final project = File('${entry.path}/project.json');
      final preview = File('${entry.path}/preview.png');
      // One unreadable folder must not hide all the others.
      try {
        final newest = await project.exists() ? project : photo;
        found.add((
          id: entry.uri.pathSegments.lastWhere((s) => s.isNotEmpty),
          updatedAt: await newest.lastModified(),
          preview: await preview.exists()
              ? await preview.readAsBytes()
              : await photo.readAsBytes(),
        ));
      } on FileSystemException {
        continue;
      }
    }
    return found..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }

  @override
  Future<String> create(Uint8List photo) async {
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    final folder = await (await _folder(id)).create(recursive: true);
    await _write('${folder.path}/photo.png', photo);
    return id;
  }

  @override
  Future<({Uint8List photo, String? project})> load(String id) async {
    final folder = await _folder(id);
    final project = File('${folder.path}/project.json');
    return (
      photo: await File('${folder.path}/photo.png').readAsBytes(),
      project: await project.exists() ? await project.readAsString() : null,
    );
  }

  @override
  Future<void> save(String id, String project, Uint8List? preview) async {
    final folder = await _folder(id);
    if (!await folder.exists()) return;
    await _write('${folder.path}/project.json', utf8.encode(project));
    if (preview != null) await _write('${folder.path}/preview.png', preview);
  }

  @override
  Future<void> delete(String id) async {
    final folder = await _folder(id);
    if (await folder.exists()) await folder.delete(recursive: true);
  }

  Future<File> _colorFile() async =>
      File('${(await _root()).path}/colors.json');

  @override
  Future<List<String>> loadColors() async {
    final file = await _colorFile();
    if (!await file.exists()) return [];
    try {
      final json = jsonDecode(await file.readAsString());
      return json is List ? json.whereType<String>().toList() : [];
    } on Exception {
      // Damaged text or bytes: start with an empty list.
      return [];
    }
  }

  Future<void> _colorWrite = Future.value();

  // Quick taps must not write the same temporary file at once.
  @override
  Future<void> saveColors(List<String> colors) {
    final previous = _colorWrite;
    return _colorWrite = () async {
      try {
        await previous;
      } on Exception {
        // The earlier caller has seen it; this list replaces that one.
      }
      await _write((await _colorFile()).path, utf8.encode(jsonEncode(colors)));
    }();
  }
}

final projectStoreProvider = Provider<ProjectStore>(
  (ref) => FileProjectStore(),
);

final recentProjectsProvider = FutureProvider<List<ProjectSummary>>(
  (ref) => ref.watch(projectStoreProvider).list(),
);
