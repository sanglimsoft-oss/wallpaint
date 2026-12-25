import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Draws raw RGBA bytes, keeping the previous frame while the next decodes.
class RgbaView extends StatefulWidget {
  const RgbaView({
    super.key,
    required this.pixels,
    required this.width,
    required this.height,
  });

  final Uint8List pixels;
  final int width;
  final int height;

  @override
  State<RgbaView> createState() => _RgbaViewState();
}

class _RgbaViewState extends State<RgbaView> {
  ui.Image? _image;

  @override
  void initState() {
    super.initState();
    _decode();
  }

  @override
  void didUpdateWidget(RgbaView old) {
    super.didUpdateWidget(old);
    if (!identical(old.pixels, widget.pixels)) _decode();
  }

  void _decode() {
    final pixels = widget.pixels;
    ui.decodeImageFromPixels(
      pixels,
      widget.width,
      widget.height,
      ui.PixelFormat.rgba8888,
      (image) {
        if (!mounted || !identical(pixels, widget.pixels)) {
          image.dispose();
          return;
        }
        final old = _image;
        setState(() => _image = image);
        old?.dispose();
      },
    );
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _image == null
      ? const SizedBox.expand()
      : RawImage(image: _image, fit: BoxFit.fill);
}
