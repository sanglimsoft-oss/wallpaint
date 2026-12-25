import 'dart:convert';

import 'color.dart';
import 'image.dart';
import 'mask.dart';
import 'recolor.dart';

/// A named wall area with its chosen colour.
final class PaintRegion {
  /// Creates a region; [id] must not be empty.
  PaintRegion({
    required this.id,
    required this.mask,
    required this.color,
    this.opacity = 1,
  }) {
    if (id.isEmpty) throw ArgumentError.value(id, 'id', 'must not be empty');
    if (!(opacity >= 0 && opacity <= 1)) {
      throw ArgumentError.value(opacity, 'opacity', 'must be in 0..1');
    }
  }

  /// Decodes [toJson] output.
  factory PaintRegion.fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final mask = json['mask'];
    final color = json['color'];
    final opacity = json['opacity'];
    if (json['version'] != 1 ||
        id is! String ||
        id.isEmpty ||
        mask is! Map<String, Object?> ||
        color is! String ||
        opacity is! num ||
        !(opacity >= 0 && opacity <= 1)) {
      throw const FormatException('Invalid region');
    }
    return PaintRegion(
      id: id,
      mask: Mask.fromJson(mask),
      color: RgbColor.fromHex(color),
      opacity: opacity.toDouble(),
    );
  }

  /// Identifier unique within a project.
  final String id;

  /// Selected pixels.
  final Mask mask;

  /// Chosen colour.
  final RgbColor color;

  /// Strength in `0..1`.
  final double opacity;

  /// The layer to pass to [recolor].
  PaintLayer get layer =>
      PaintLayer(mask: mask, color: color, opacity: opacity);

  /// Returns a changed copy.
  PaintRegion copyWith({
    String? id,
    Mask? mask,
    RgbColor? color,
    double? opacity,
  }) =>
      PaintRegion(
        id: id ?? this.id,
        mask: mask ?? this.mask,
        color: color ?? this.color,
        opacity: opacity ?? this.opacity,
      );

  /// Encodes the region.
  Map<String, Object?> toJson() => {
        'version': 1,
        'id': id,
        'color': color.hex,
        'opacity': opacity,
        'mask': mask.toJson(),
      };
}

/// Everything the app stores in `project.json` for one photo.
final class WallProject {
  /// Creates a project whose region masks all match the photo size.
  WallProject({
    required this.width,
    required this.height,
    List<PaintRegion> regions = const [],
    this.updatedAt,
  }) : regions = List.unmodifiable(regions) {
    checkDimensions(width, height);
    final ids = <String>{};
    for (final region in regions) {
      if (region.mask.width != width || region.mask.height != height) {
        throw ArgumentError('Region ${region.id} does not match the photo');
      }
      if (!ids.add(region.id)) {
        throw ArgumentError('Duplicate region id ${region.id}');
      }
    }
  }

  /// Decodes [toJson] output.
  factory WallProject.fromJson(Map<String, Object?> json) {
    final width = json['width'];
    final height = json['height'];
    final regions = json['regions'];
    final updatedAt = json['updatedAt'];
    if (json['version'] != 1 ||
        width is! int ||
        height is! int ||
        regions is! List ||
        (updatedAt != null && updatedAt is! String)) {
      throw const FormatException('Invalid project');
    }
    try {
      return WallProject(
        width: width,
        height: height,
        regions: [
          for (final region in regions)
            if (region is Map<String, Object?>)
              PaintRegion.fromJson(region)
            else
              throw const FormatException('Invalid region'),
        ],
        updatedAt: updatedAt is String ? DateTime.parse(updatedAt) : null,
      );
    } on ArgumentError catch (error) {
      throw FormatException('Invalid project: ${error.message}');
    }
  }

  /// Parses the text of a `project.json` file.
  factory WallProject.decode(String source) {
    final json = jsonDecode(source);
    if (json is! Map<String, Object?>) {
      throw const FormatException('Invalid project');
    }
    return WallProject.fromJson(json);
  }

  /// Photo width in pixels.
  final int width;

  /// Photo height in pixels.
  final int height;

  /// Regions in painting order.
  final List<PaintRegion> regions;

  /// Last change time supplied by the app.
  final DateTime? updatedAt;

  /// Returns a changed copy.
  WallProject copyWith({List<PaintRegion>? regions, DateTime? updatedAt}) =>
      WallProject(
        width: width,
        height: height,
        regions: regions ?? this.regions,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  /// Encodes the project.
  Map<String, Object?> toJson() => {
        'version': 1,
        'width': width,
        'height': height,
        if (updatedAt != null) 'updatedAt': updatedAt!.toIso8601String(),
        'regions': [for (final region in regions) region.toJson()],
      };

  /// The text to write to `project.json`.
  String encode() => jsonEncode(toJson());
}
