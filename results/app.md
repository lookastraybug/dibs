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
| Icon only | Built, not seen live |
| Pulsing caret, edge glow | Built, not seen live. The caret depends on each app saying where its cursor is, and falls back to the pill |
| Long-press the trackpad, with the ring | Works with simulated presses. Not tried with a finger yet. ⌥ Space keeps working when it is chosen |
| Microphone, shortcut, typing into other apps | Built, not tried live |

DiCoW still writes without capitals or punctuation.

## Why it often did nothing (14 December)

From the app's log of arya's tries between 10:30 and 10:34:

| Start | Length | What happened |
| --- | --- | --- |
| 10:31:01 | 7 s | Nothing typed. Finished too fast for any speech to text |
| 10:31:39 | 7 s | Nothing typed. Finished 0.4 s after the stop, so it was turned down by the voice check |
| 10:33:06 | 10 s | Voice set up again |
| 10:33:20 | 4 s | Typed |

- **The real fault was silence.** The app knew it had not recognized anyone, but said so only inside the menu. The display was "Icon only", so it looked dead. Every failure now shows a short message on screen, in every display style.
- **A voice was set up the whole time,** from 09:34. So a missing setup does not explain it.
- **Why the first two were turned down is unknown.** Those takes were not kept. The old setup recording is not clearly bad: the old and new ones match each other at 0.79 and 0.80, well over the 0.5 to 0.6 needed, also after a restart. From now on the log keeps how long and loud each dictation was and how well each voice matched, never the words.
- The speech engine is started again, and the dictation retried once, if it stops halfway. Not tested.

Read the log: `log show --last 1h --predicate 'subsystem == "com.lookastraybug.speaker-lock"'`

## Start to finish, with recordings

`app/rehearse.sh` presses the keys and the trackpad button, plays a recording in place of the microphone, and types into a window of its own. It stops if another app comes to the front. An earlier version did not, and typed test sentences into the Claude app.

Two clips from the real session, each with the shortcut and a long press, with tap and with hold: 8 of 8 typed the same text as `app/check.sh`.

## The trackpad

- **Deep presses never arrive.** The app was allowed to watch and was watching, and Force Click is on, but arya's holds produced no event. [Another project](https://github.com/subhb-hub/Click2Read) saw the same.
- **It now uses a long press:** click down and hold still for 0.4 s. Every app can see that. With tap to click, a resting finger is not a press, so it has to be a real click.
- **The first click still reaches the app in front.** Holding every click back would make the whole Mac feel slow. So a long press on a button also clicks it on release. Dragging is kept from the app during the press.
