# wallpaint_core

Pure Dart logic for previewing a new wall colour on a photo: colour space
conversions (sRGB, linear, CIE Lab D65, LCh), CIEDE2000, WCAG contrast,
colour-aware region filling, mask brushes with run-length JSON, shading-aware
recolouring, a generated 300-colour palette and a project file model.

The package does no file or image decoding. The app passes RGBA bytes in and
gets RGBA bytes back.

```dart
final photo = RgbaImage(width, height, rgbaBytes);
var wall = floodFill(photo, tapX, tapY);
wall = feather(fillHoles(wall, maxArea: 400), 2);
final paint = generatePalette()[120].color;
final preview = recolor(photo, [PaintLayer(mask: wall, color: paint)]);
```

## Limits

- Selection relies on colour similarity only. It does not recognise walls, so
  objects of a similar colour need the eraser.
- The preview is an approximation. Screen, camera white balance and lighting
  differ from real paint; do not use it to match a physical colour.
- Palette entries are generated numbers, not products of any paint maker.
- Work runs on the calling isolate; scale large photos down first.

Licensed under Apache-2.0; see `LICENSE`.
