# Wall Paint Tester

Open-source app by SanglimSoft for iOS and Android. 한국어 이름: 벽 색 미리보기

See how a wall would look in another colour, on your own photo. No ads, no account, no network: everything stays on the device.

| Photos | Paint | Compare |
|---|---|---|
| <img src="docs/home.png" width="240" alt="Saved photos on the home screen"> | <img src="docs/editor.png" width="240" alt="Wall selected and painted on the photo"> | <img src="docs/result.png" width="240" alt="Before and after comparison with save options"> |

## Features

- Choose a photo or take one with the system camera
- Tap a wall to select the area of similar colour, with a range slider
- Refine with a brush and eraser, zoom in, undo
- Several areas, each with its own colour
- 300-colour generated palette, colour wheel and HEX input
- Shading and texture are kept when the colour changes
- Before/after slider; save or share the painted photo or a before-and-after pair
- Keep a list of colours with HEX and RGB values
- English and Korean, light and dark themes

Photos are scaled to at most 1600 px on the longer side. Screen colours may differ from real paint.

- `lib/` — the Flutter app
- `packages/wallpaint_core/` — the logic, in pure Dart

## Build

```sh
flutter pub get
flutter run
```

iOS 15.0 or later. Tests: `flutter test` in the root and `dart test` in `packages/wallpaint_core`.

## License

Apache-2.0. The SanglimSoft name, the app name and the icons are not included; see `NOTICE`.
