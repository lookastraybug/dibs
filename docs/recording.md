# Recording plan

Nothing is recorded yet. Get the other speaker's agreement first.

## Session

Speaker A is the enrolled speaker. Record each take on the built-in microphone, then repeat with the headset worn by A.

1. Room silence, 10 s.
2. A talks freely for 30 s. This is the enrollment clip and is never used as test audio.
3. A reads [script A](../scripts/speaker-a.txt) alone.
4. B reads [script B](../scripts/speaker-b.txt) alone.
5. Both read at once, starting together, from normal seats.
6. Both read at once, with B closer to the Mac than A.
7. Take turns, one paragraph each, with no overlap.

## Files

`recordings/<date>/<mic>-<take>.wav`. Takes: `silence`, `enroll`, `solo-a`, `solo-b`, `overlap`, `overlap-close`, `turns`. Git ignores this folder.

## Recorder

A `lockbench record <mic> <take>` command:

- Lists microphones and records the chosen one with AVFoundation.
- Saves the original sample rate, with macOS voice processing off, so every direction gets unprocessed audio.
- Shows elapsed time and level, and warns about clipping.
- Stops on Return and never overwrites a take.

macOS will ask for microphone access the first time.

## Offline mixes

Mix `solo-a` with `solo-b` at overlaps of 25%, 50% and 100%, with B at -10, -5, 0 and +5 dB compared with A. That is 12 mixes per microphone.
