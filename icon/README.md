# Dibs icon: Aqua gel

arya picked direction 10, Aqua gel, on 2026-12-14. Canvas: https://claude.ai/artifact/Y6J4BhYKiwvEwQP2ND56GD

## Files

- `Dibs.icon`: an Icon Composer document for macOS 26 and later. Its groups, from front to back, are Gel (gel and shine), Shadow and Pinstripes. Liquid Glass, specular and the system shadow are off, so the gel looks exactly as drawn. The dark appearance uses graphite pinstripes and a deeper gel. macOS makes the clear and tinted versions itself.
- `Dibs-1024.png` and `Dibs-1024-dark.png`: unmasked squares for previews, the website and the README.
- `Dibs.iconset` and `Dibs.icns`: a pre-masked fallback on the Big Sur grid (824 px body). The 16 and 32 px sizes are drawn separately, without pinstripes and with a bigger gel.
- `menubar/`: 18 pt glyphs as SVG, plus PNG at 1x and 2x. None of them is a microphone, because macOS already shows a mic indicator next to them. A name ending in `Template` marks a template image, which macOS tints. Listening is a small colour gel instead of a template.
- `source/`: the generator. `python3 source/export.py <out>` rebuilds everything. It needs Google Chrome.

## Menu bar states

| App state (`Dictation.icon` in StatusMenu.swift) | Image |
|---|---|
| ready | `DibsMenuReadyTemplate` |
| ready with a problem, failed | `DibsMenuProblemTemplate` |
| startingMicrophone, listening, recordingVoice | `DibsMenuListening` |
| loading, checkingVoice, transcribing | `DibsMenuBusyTemplate` |
| needsModels, while downloading | `DibsMenuDownloadTemplate` |
| needsModels before the download, needsVoice, ready without permission to type | `DibsMenuOffTemplate` |

## Wiring it into the build (SwiftPM, no Xcode project)

1. Compile the icon into the bundle. This needs actool from Xcode 26 or later:

   ```sh
   xcrun actool icon/Dibs.icon --compile "$APP/Contents/Resources" \
     --output-format human-readable-text --notices --warnings \
     --output-partial-info-plist /tmp/dibs-icon.plist \
     --app-icon Dibs --include-all-app-icons \
     --enable-on-demand-resources NO --development-region en \
     --target-device mac --minimum-deployment-target 26.0 --platform macosx
   ```

   It writes `Assets.car` and should also write `Dibs.icns`. Add `CFBundleIconName` = `Dibs` and `CFBundleIconFile` = `Dibs` to Info.plist (the partial plist actool writes lists them). If actool rejects the hand-written `icon.json`, open `Dibs.icon` once in Icon Composer (Xcode > Open Developer Tool > Icon Composer) and save it. As a last resort, copy `Dibs.icns` into `Contents/Resources` with only `CFBundleIconFile`.

2. Menu bar: copy `menubar/*.png` into `Contents/Resources`. `NSImage(named: "DibsMenuReadyTemplate")` finds the 2x file by itself, and the `Template` suffix sets `isTemplate`. Keep the accessibility description. Drop the `systemSymbolName` call and the red palette for listening.
