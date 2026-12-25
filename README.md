# Pinwheel

A menu-bar file converter and toolbox for macOS 14 and later. Drag files, hold a key, drop on the wheel. Files are processed on this Mac, and the app makes no internet requests.

A personal build of [Open Tangerine](https://github.com/sintaxerrorpvtltd/Open-Tangerine), without its update checker, website, analytics and Windows/Linux edition.

## Use

| While dragging files | Wheel |
|---|---|
| **Shift** | Convert to another format. Images also get Quick (resize and convert in one drop, set in Settings); PDFs also get Edit, Merge, Organize and Split |
| **Command** | Tools: compress, crop, resize, redact, PDF and media tools |
| **Control** | File actions: copy text from images and PDFs (recognized on this Mac), zip, copy files, copy paths, duplicate, SHA-256 |

The menu-bar icon opens the same wheels through a file picker. Results are saved next to the original unless you change that in Settings, and existing files are not replaced.

FFmpeg is optional (`brew install ffmpeg`) and is needed for many audio and video formats. The PDF editor opens in your browser from a local address.

## Build

Needs Xcode or its Command Line Tools with a recent Swift compiler.

```sh
./scripts/build-app.sh
open dist/
```

Drag the app to Applications. `./scripts/test.sh` runs the tests; the media tests need FFmpeg.

## Make it yours

- Name, identifier and version: `app.conf`
- Icon and accent colour: `NativeApp/Sources/UI/BrandArtwork.swift`
- What each file type can convert to: `NativeApp/Sources/Formats/ConversionMatrix.swift`

## Update from the original

```sh
git remote add upstream https://github.com/sintaxerrorpvtltd/Open-Tangerine.git
git fetch upstream
git log main..upstream/main -- NativeApp
```

Cherry-pick the commits you want. Internal Swift names were left unchanged to keep conflicts small.

## License

GPL-3.0-only; see `LICENSE`, `NOTICE` and `THIRD_PARTY_NOTICES.md`. Private use has no obligations. If you give the app to someone else, you must also offer them the source under the same license.
