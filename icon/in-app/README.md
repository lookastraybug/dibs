# Dibs in-app icons

The app icon redrawn for each theme, for the Settings header and the onboarding Welcome screen.
Same mark as the app icon and the menu bar glyph: a blue orb with a lens on top. Drawn on the macOS 26
icon grid (1024 canvas, 824 body, continuous corners, soft drop shadow in the padding), so they line up
with `NSApp.applicationIconImage`.

| Theme | Light | Dark |
| --- | --- | --- |
| Native (Liquid Glass) | `DibsIcon-native-light-*` | `DibsIcon-native-dark-*` |
| Sky Glass | `DibsIcon-sky-light-*` | `DibsIcon-sky-dark-*` |
| Aqua Gel | the app icon (`NSApp.applicationIconImage`) | same |

Sizes: 128, 256 and 512 pt, each as `-<pt>.png` (1x) and `-<pt>@2x.png` (2x).
`NSImage(named: "DibsIcon-native-light-128")` picks up the @2x file on its own once both are in Resources.

`preview.png` shows Aqua, Native and Sky, light on top, dark below.
`source/` has the SVGs and the generator (`python3 export_inapp.py`, needs headless Chrome).
