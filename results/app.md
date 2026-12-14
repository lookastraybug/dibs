# Menu bar app

First version, 2026-12-14. Recordings played at real speed through the built app with `app/check.sh`, so everything ran except the microphone and the typing.

| Clip | Own WER | Leak | Wait |
| --- | --- | --- | --- |
| `both` | 4.0% | 0% | 2.2 s after 62 s |
| `other_solo` | | 0%, nothing typed | 0.1 s |
| Real session, 5 takes | 12 of 151 words | 0 of 91 | 0.5 to 0.9 s |

Same text quality as the terminal version.

- **Memory:** about 2.8 GB for the speech engine and 0.1 GB for the app, for as long as it is open.
- **One test stopped early.** The first version ended after three of five clips, with no error. Repeats with the same version finished, and so did the final one. The cause is not known. The app now asks macOS not to slow it down while it works, which may or may not be related.

| Part | State |
| --- | --- |
| Settings, popover, voice window | Built. Drawn and checked in a test |
| Pill | Built. Appears on screen while working. Its live bars need the microphone |
| Icon only, nothing | Built, not seen live |
| Pulsing caret, edge glow | Built, not seen live. The caret depends on each app saying where its cursor is, and falls back to the pill |
| Trackpad press, with the ring | Built, not tested. macOS may not share deep presses with other apps. ⌥ Space keeps working when it is chosen |
| Microphone, shortcut, typing into other apps | Built, not tried live |

DiCoW still writes without capitals or punctuation.
