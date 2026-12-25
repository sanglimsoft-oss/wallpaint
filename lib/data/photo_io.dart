import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart' show Rect;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gal/gal.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:wallpaint_core/wallpaint_core.dart';

/// Longest side of the working photo and of saved pictures.
const photoSize = 1600;

/// Everything that touches the system: pickers, codecs, gallery, share sheet.
class PhotoIo {
  const PhotoIo();

  /// The chosen or taken picture, or `null` when the user cancels.
  Future<Uint8List?> pick({required bool camera}) async {
    final file = await ImagePicker().pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: photoSize.toDouble(),
      maxHeight: photoSize.toDouble(),
      requestFullMetadata: false,
    );
    return file?.readAsBytes();
  }

  /// The picture a picker returned after Android had closed the app.
  Future<Uint8List?> retrieveLost() async {
    if (defaultTargetPlatform != TargetPlatform.android) return null;
    final response = await ImagePicker().retrieveLostData();
    return response.file?.readAsBytes();
  }

  /// Decodes with the platform codecs, no longer than [photoSize].
  Future<RgbaImage> decode(Uint8List encoded) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(encoded);
    final codec = await ui.instantiateImageCodecWithSize(
      buffer,
      getTargetSize: (width, height) {
        if (width <= photoSize && height <= photoSize) {
          return const ui.TargetImageSize();
        }
        return width >= height
            ? const ui.TargetImageSize(width: photoSize)
            : const ui.TargetImageSize(height: photoSize);
      },
    );
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    final data = await image.toByteData(
      format: ui.ImageByteFormat.rawStraightRgba,
    );
    final width = image.width;
    final height = image.height;
    image.dispose();
    if (data == null) throw const FormatException('Unreadable picture');
    return RgbaImage(width, height, data.buffer.asUint8List());
  }

  Future<Uint8List> encodePng(Uint8List rgba, int width, int height) async {
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      rgba,
      width,
      height,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    final image = await completer.future;
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (data == null) throw const FormatException('Could not write picture');
    return data.buffer.asUint8List();
  }

  /// Adds the picture to the gallery. Returns `false` when access is denied.
  Future<bool> saveToGallery(Uint8List png, String name) async {
    try {
      if (!await Gal.hasPermission() && !await Gal.requestPermission()) {
        return false;
      }
      await Gal.putImageBytes(png, name: name);
      return true;
    } on GalException catch (error) {
      if (error.type == GalExceptionType.permissionDenied) return false;
      rethrow;
    }
  }

  Future<void> sharePng(Uint8List png, String name, Rect origin) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(png, mimeType: 'image/png')],
        fileNameOverrides: ['$name.png'],
        sharePositionOrigin: origin,
      ),
    );
  }

  Future<void> shareText(String text, Rect origin) async {
    await SharePlus.instance.share(
      ShareParams(text: text, sharePositionOrigin: origin),
    );
  }
}

final photoIoProvider = Provider<PhotoIo>((ref) => const PhotoIo());
