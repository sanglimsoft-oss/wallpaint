import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wallpaint_core/wallpaint_core.dart';

import '../../data/jobs.dart';
import '../../data/photo_io.dart';
import '../../data/store.dart';
import '../../data/worker.dart';

/// An opened work folder.
final class ProjectDoc {
  ProjectDoc({required this.id, required this.image, required this.project});

  final String id;
  final RgbaImage image;
  final WallProject project;
}

enum EditTool { select, brush, erase, move }

const defaultTolerance = 12.0;

final class EditorState {
  const EditorState({
    required this.regions,
    required this.pixels,
    required this.color,
    this.active,
    this.tool = EditTool.select,
    this.tolerance = defaultTolerance,
    this.brushSize = 0.03,
    this.busy = false,
    this.canUndo = false,
    this.failed = false,
  });

  final List<PaintRegion> regions;

  /// The painted photo as RGBA.
  final Uint8List pixels;

  /// Colour for the next area, and of the active one.
  final RgbColor color;

  /// Index into [regions]; `null` means the next tap starts a new area.
  final int? active;

  final EditTool tool;
  final double tolerance;

  /// Brush radius as a share of the longer photo side.
  final double brushSize;

  final bool busy;
  final bool canUndo;

  /// The last change could not be processed or stored.
  final bool failed;

  EditorState copyWith({
    List<PaintRegion>? regions,
    Uint8List? pixels,
    RgbColor? color,
    int? Function()? active,
    EditTool? tool,
    double? tolerance,
    double? brushSize,
    bool? busy,
    bool? canUndo,
    bool? failed,
  }) => EditorState(
    regions: regions ?? this.regions,
    pixels: pixels ?? this.pixels,
    color: color ?? this.color,
    active: active == null ? this.active : active(),
    tool: tool ?? this.tool,
    tolerance: tolerance ?? this.tolerance,
    brushSize: brushSize ?? this.brushSize,
    busy: busy ?? this.busy,
    canUndo: canUndo ?? this.canUndo,
    failed: failed ?? this.failed,
  );
}

typedef _Snapshot = ({List<PaintRegion> regions, int? active});

/// The last automatic selection, so that the range slider can redo it.
typedef _Tap = ({int x, int y, int region, Mask? base});

/// The newest queued edit, so that home can wait for it to reach the disk.
class SaveTracker {
  Future<void> done = Future.value();
}

final saveTrackerProvider = Provider<SaveTracker>((ref) => SaveTracker());

class EditorController extends Notifier<EditorState> {
  EditorController(this.doc);

  static const _undoLimit = 10;

  final ProjectDoc doc;
  late final Uint8List _original = doc.image.bytes;
  final _undo = <_Snapshot>[];
  _Tap? _tap;
  RgbaImage? _small;
  Future<void> _queue = Future.value();
  int _pending = 0;
  int _nextId = 0;
  late ProjectStore _store;
  late Worker _worker;
  late PhotoIo _io;
  late SaveTracker _tracker;

  @override
  EditorState build() {
    _store = ref.watch(projectStoreProvider);
    _worker = ref.watch(workerProvider);
    _io = ref.watch(photoIoProvider);
    _tracker = ref.watch(saveTrackerProvider);
    final regions = doc.project.regions;
    for (final region in regions) {
      _nextId = math.max(_nextId, int.tryParse(region.id) ?? 0);
    }
    if (regions.isNotEmpty) Future.microtask(() => _change((s) async => s));
    return EditorState(
      regions: regions,
      pixels: _original,
      color: regions.isEmpty ? RgbColor(143, 163, 146) : regions.last.color,
      active: regions.isEmpty ? null : regions.length - 1,
    );
  }

  /// Completes when every requested change is applied and stored.
  Future<void> get settled => _queue;

  void setTool(EditTool tool) => state = state.copyWith(tool: tool);

  void setBrushSize(double size) => state = state.copyWith(brushSize: size);

  void setTolerance(double tolerance) =>
      state = state.copyWith(tolerance: tolerance);

  /// Makes [index] the area being edited, or prepares a new one.
  void activate(int? index) {
    _tap = null;
    state = state.copyWith(
      active: () => index,
      color: index == null ? null : state.regions[index].color,
      tool: index == null ? EditTool.select : null,
    );
  }

  /// Adds the wall around photo pixel ([x], [y]) to the active area.
  Future<void> select(int x, int y) => _change((s) async {
    final index = s.active;
    final base = index == null ? null : s.regions[index].mask;
    final next = await _fill(s, x, y, index, base);
    _tap = (x: x, y: y, region: next.active!, base: base);
    return next;
  });

  /// Runs the last tap again with the current range.
  Future<void> reselect() => _change((s) async {
    final tap = _tap;
    if (tap == null || tap.region >= s.regions.length) return s;
    return _fill(s, tap.x, tap.y, tap.region, tap.base);
  }, undoable: false);

  Future<EditorState> _fill(
    EditorState s,
    int x,
    int y,
    int? index,
    Mask? base,
  ) async {
    final image = doc.image;
    final scale = selectionScale(image.width, image.height);
    var small = _small;
    if (small == null) {
      small = await _worker.run<({RgbaImage image, int scale}), RgbaImage>(
        _shrinkJob,
        (image: image, scale: scale),
      );
      _small = small;
    }
    final found = await _worker.run(selectArea, (
      small: small,
      scale: scale,
      width: image.width,
      height: image.height,
      x: x,
      y: y,
      tolerance: s.tolerance,
    ));
    return _withMask(s, index, base == null ? found : base.union(found));
  }

  /// Paints or erases along [points], given in photo pixels.
  Future<void> stroke(List<BrushPoint> points) {
    // The tool may change before a queued stroke runs.
    final erase = state.tool == EditTool.erase;
    return _change((s) async {
      final index = s.active;
      if (points.isEmpty || (erase && index == null)) return s;
      _tap = null;
      final mask = await _worker.run(applyStroke, (
        mask: index == null
            ? Mask.empty(doc.image.width, doc.image.height)
            : s.regions[index].mask,
        brush: Brush(
          radius: math.max(
            1,
            s.brushSize * math.max(doc.image.width, doc.image.height),
          ),
          softness: 0.4,
          erase: erase,
        ),
        points: points,
      ));
      return _withMask(s, index, mask);
    });
  }

  Future<void> setColor(RgbColor color) => _change((s) async {
    final index = s.active;
    if (index == null) return s.copyWith(color: color);
    return s.copyWith(
      color: color,
      regions: [
        for (var i = 0; i < s.regions.length; i++)
          i == index ? s.regions[i].copyWith(color: color) : s.regions[i],
      ],
    );
  });

  /// Sets how strongly the active area is painted, in `0..1`.
  Future<void> setOpacity(double opacity) => _change((s) async {
    final index = s.active;
    if (index == null || s.regions[index].opacity == opacity) return s;
    return s.copyWith(
      regions: [
        for (var i = 0; i < s.regions.length; i++)
          i == index ? s.regions[i].copyWith(opacity: opacity) : s.regions[i],
      ],
    );
  });

  Future<void> removeActive() => _change((s) async {
    final index = s.active;
    if (index == null) return s;
    _tap = null;
    final regions = [...s.regions]..removeAt(index);
    return s.copyWith(
      regions: regions,
      active: () =>
          regions.isEmpty ? null : math.min(index, regions.length - 1),
    );
  });

  Future<void> undo() => _change((s) async {
    if (_undo.isEmpty) return s;
    _tap = null;
    final last = _undo.removeLast();
    return s.copyWith(
      regions: last.regions,
      active: () => last.active,
      color: last.active == null ? null : last.regions[last.active!].color,
    );
  }, undoable: false);

  EditorState _withMask(EditorState s, int? index, Mask mask) {
    final regions = [...s.regions];
    if (index == null) {
      if (mask.isEmpty) return s;
      regions.add(PaintRegion(id: '${++_nextId}', mask: mask, color: s.color));
      return s.copyWith(regions: regions, active: () => regions.length - 1);
    }
    if (mask.isEmpty) {
      regions.removeAt(index);
      return s.copyWith(regions: regions, active: () => null);
    }
    regions[index] = regions[index].copyWith(mask: mask);
    return s.copyWith(regions: regions);
  }

  /// Applies changes one at a time, then repaints and stores the result.
  Future<void> _change(
    Future<EditorState> Function(EditorState) edit, {
    bool undoable = true,
  }) {
    _pending++;
    // The screen may close while work is queued; it still has to be stored.
    final link = ref.keepAlive();
    state = state.copyWith(busy: true, failed: false);
    return _tracker.done = _queue = _queue.then((_) async {
      try {
        final before = state;
        final next = await edit(before);
        final changed = !identical(next.regions, before.regions);
        final repaint = changed || identical(before.pixels, _original);
        var pixels = before.pixels;
        if (repaint) {
          pixels = next.regions.isEmpty
              ? _original
              : await _worker.run(renderRegions, (
                  image: doc.image,
                  regions: next.regions,
                ));
        }
        if (changed && undoable) {
          _undo.add((regions: before.regions, active: before.active));
          if (_undo.length > _undoLimit) _undo.removeAt(0);
        }
        // Tools, sliders and the chosen area may have moved while this ran.
        final chosen = state.active;
        final keepChoice =
            next.active == before.active &&
            (chosen == null || chosen < next.regions.length);
        // A colour set by this change applies while its area is still chosen.
        final recolored = next.color != before.color && chosen == before.active;
        state = state.copyWith(
          regions: next.regions,
          pixels: pixels,
          color: keepChoice && !recolored ? null : next.color,
          active: keepChoice ? null : () => next.active,
          canUndo: _undo.isNotEmpty,
        );
        if (changed) await _persist(next.regions, pixels);
      } on Object {
        state = state.copyWith(failed: true);
      } finally {
        _pending--;
        if (_pending == 0) state = state.copyWith(busy: false);
        link.close();
      }
    });
  }

  Future<void> _persist(List<PaintRegion> regions, Uint8List pixels) async {
    final image = doc.image;
    final json = await _worker.run(
      encodeProject,
      WallProject(
        width: image.width,
        height: image.height,
        regions: regions,
        updatedAt: DateTime.now(),
      ),
    );
    final scale = math.max(1, math.max(image.width, image.height) ~/ 400);
    final small = await _worker.run(_shrinkJob, (
      image: RgbaImage(image.width, image.height, pixels),
      scale: scale,
    ));
    await _store.save(
      doc.id,
      json,
      await _io.encodePng(small.bytes, small.width, small.height),
    );
  }
}

RgbaImage _shrinkJob(({RgbaImage image, int scale}) args) =>
    shrink(args.image, args.scale);

final editorProvider = NotifierProvider.autoDispose
    .family<EditorController, EditorState, ProjectDoc>(EditorController.new);
