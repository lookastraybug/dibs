# Menu bar app

First version, 2026-12-14. Recordings played at real speed through the built app with `app/check.sh`, so everything ran except the microphone and the typing.

| Clip | Own WER | Leak | Wait |
| --- | --- | --- | --- |
| `both` | 4.0% | 0% | 2.2 s after 62 s |
| `other_solo` | | 0%, nothing typed | 0.1 s |
| Real session, 5 takes | 12 of 151 words | 0 of 91 | 0.5 to 0.9 s |

Same text quality as the terminal version.

- **Memory:** about 2.8 GB for the speech engine and 0.1 GB for the app, for as long as it is open. That was with Python. It is now about 1.2 GB, see [native-port](native-port.md).
- **One test stopped early.** The first version ended after three of five clips, with no error. Repeats with the same version finished, and so did the final one. The cause is not known. The app now asks macOS not to slow it down while it works, which may or may not be related.

| Part | State |
| --- | --- |
| Settings, popover, voice window | Built. Drawn and checked in a test |
| Pill | Built. Appears on screen while working. Its live bars need the microphone |
| Icon only | Built, not seen live |
| Pulsing caret, edge glow | Built, not seen live. The caret depends on each app saying where its cursor is, and falls back to the pill |
| Long-press the trackpad, with the ring | Works with simulated presses. Not tried with a finger yet. ⌥ Space keeps working when it is chosen |
| Microphone, shortcut, typing into other apps | Used by arya, who says it mostly works |

DiCoW writes without capitals or punctuation. See [below](#capitals-and-punctuation).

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

Read the log: `log show --last 1h --predicate 'subsystem == "com.lookastraybug.dibs"'`

## Start to finish, with recordings

`app/rehearse.sh` presses the keys and the trackpad button, plays a recording in place of the microphone, and types into a window of its own. It stops if another app comes to the front. An earlier version did not, and typed test sentences into the Claude app.

Two clips from the real session, each with the shortcut and a long press, with tap and with hold: 8 of 8 typed the same text as `app/check.sh`.

## The trackpad

- **Deep presses never arrive.** The app was allowed to watch and was watching, and Force Click is on, but arya's holds produced no event. [Another project](https://github.com/subhb-hub/Click2Read) saw the same.
- **It now uses a long press:** click down and hold still for 0.4 s. Every app can see that. With tap to click, a resting finger is not a press, so it has to be a real click.
- **The first click still reaches the app in front.** Holding every click back would make the whole Mac feel slow. So a long press on a button also clicks it on release. Dragging is kept from the app during the press.

## Text while I talk

"As I talk" shows rough words in the pill, up to about two lines. The final text is still typed once, at the end, by the same steps as before.

- Parakeet reads each phrase again about twice a second. Phrases that match my voice under 0.5 are left out.
- **It can briefly show the other person's words.** In `both`, with two people at once, the first words shown were not mine, and were gone a moment later. `other_solo` showed nothing.
- It drops words now and then that the final text has, such as parts of sentences spoken over someone else.

## Voice setup that follows the words

Two or three sentences to read, with no clock. Each word turns dark once it is heard, and the bar fills with speech, not time.

| Tried with | Result |
| --- | --- |
| arya, with the microphone | 51 of 51 words, 21.9 s kept |
| Computer voice, fast | 50 of 51 words, done at the end of the text |
| Computer voice, pauses of 3 to 5 s | 51 of 51, pauses cut out of the recording |
| Computer voice, other words | Accepted after 15 s of speech, at the next pause |
| Computer voice, one short line | "Only heard 2 s of speech" |

With arya's new setup, all 5 takes of the real session were typed, and the other person's clip was not. An older 31 s recording in other words did worse: it lost one take and most of another, where its first 10 s alone lost only the shortest take. So setup now stops after 25 s of speech at most. One recording does not show that longer is worse.

## Edge glow

- The shape comes from macOS itself: round corners at the top, the notch, and square corners at the bottom. The call is private, so a plain shape with round top corners takes over if it disappears.
- Three soft layers, drawn once and then only faded by macOS. The app itself uses almost no processor while it shows. Drawing takes about 0.4 s, so it is done before the first dictation.
- It turns faint grey while someone who clearly is not me talks. In a test with us taking turns, that came 4 s late.

## Taking turns

Found while testing the glow: when the other person spoke between two parts of my sentence, the diarizer took both of us for one person, and their words were typed. Earlier tests had both at once or one alone.

Now every phrase labelled as me is checked against my voice before anything is typed. Under 0.35 it counts as someone else. A phrase under 1 s is too short to check, so it goes with the nearest one.

| Clip | Their words typed, before | After | My words lost by the check |
| --- | --- | --- | --- |
| Joined: take 5, them, take 5 | 10 | 0 | 1 ("and") |
| Slow turns, 1 s apart | about 13 | 0 | 0 |
| Quick turns, 0.2 s apart | 0 | 0 | 0 |
| They start | about 16 | At most 1 | 0 |
| 5 real takes, `both` | 0 | 0 | 0, same text |
| `other_solo` | 0 | 0 | |
| 12 public pairs in turn | 1 of 163 | 1 of 163 | 0, same score |

Counted by hand, except the public pairs. These are recordings joined together, with `bench/turns.py`, not a real conversation.

The bar comes from 79 public people and `bench/phrases.py`. At 0.35 it turns down 2.5% of my own phrases at 1 s and 0.4 to 0.8% from 1.5 s up, and lets through 1 to 2% of other people's. arya's lowest was 0.45 and the other person's highest was 0.35, over two setup recordings, so there was no need for a lower bar for short phrases. It checks only parts where one person is heard, so it does not help when the diarizer misses that two people talk at once.

## Testing beside the real app

`app/check.sh` and `app/rehearse.sh` build and use a separate copy, `app/build-test/Speaker Lock Test.app`. Opened by itself it quits, so it never takes the shortcut. Before this, every check put a second icon in the menu bar, and arya quit some of them, which cut tests short.

## Capitals and punctuation

DiCoW has none because it was trained without them: the [training settings](https://github.com/BUTSpeechFIT/TS-ASR-Whisper/blob/main/configs/base.yaml) clean the text with `train_text_norm: "whisper_nsf"`. Nothing in Dibs removed them.

| Tried | Result |
| --- | --- |
| An example with punctuation before DiCoW starts writing | No capitals or punctuation, and take 3 came out empty |
| Copying them from Parakeet, word by word | Works, used |

Parakeet reads the same audio at the same time, with the parts where only others talk silenced. Its transcript is lined up with DiCoW's, and only capitals and marks are copied. Its words never are, so it cannot add a word or leak one. A mark counts only if the same words follow it. Every text starts with a capital and ends with a mark.

| | Before | After |
| --- | --- | --- |
| Words in the 5 takes, `joined`, `other_solo` | | All the same |
| Wait, 5 takes | 0.42 to 0.69 s | 0.40 to 0.70 s |
| Wait, `both`, 62 s | 1.6 to 1.8 s | 1.6 s |
| Memory, whole app | 1.2 GB, at most 1.7 GB | 1.3 GB, at most 1.8 GB |
| Extra download | | None |

Mistakes in the takes: take 5 got a full stop in the middle of a sentence ("being recorded. While you both"), and "k v r" stays in small letters. Scoring ignores capitals and punctuation, as before.
