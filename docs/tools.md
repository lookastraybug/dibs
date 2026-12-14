# Test tools and the terminal version

## Test tools

Needs Xcode 26 or later. FluidAudio is public, so the commands skip the keychain and never need a GitHub login.

```sh
swift test --disable-keychain
swift build -c release --disable-keychain
.build/release/lockbench setup
./scripts/synthetic-check.sh
```

`setup` downloads about 485 MB of models into `models/`, which Git ignores. Run commands from this folder.

```sh
.build/release/lockbench mix me.wav other.wav 0.5 -5 mix.wav
.build/release/lockbench run enroll.wav mix.wav 0.5 output.txt
.build/release/lockbench score output.txt scripts/speaker-a.txt scripts/speaker-b.txt
```

`mix` overlaps the other speaker with the last 50% of my clip, 5 dB quieter than me. The number in `run` is the voice match threshold. Use -1 to keep everything.

For real recordings, follow the [quick session](recording.md#quick-session), then run `./scripts/real-check.sh`.

## Terminal version

Needs the steps above, the Python setup in [extraction](../results/extraction.md) and DiCoW in `models/dicow/`.

```sh
live/run.sh
```

The first time, it records 10 s of my voice. Then Enter starts and stops a dictation. `--check` shows `scripts/short-a.txt` to read and scores it, while the other person reads `scripts/short-b.txt`. `--check long` uses recording scripts A and B. `--enroll` records my voice again, and `--forget` drops what it learned. Everything stays in `recordings/live`, and only the last dictation's audio is kept. The log there includes the typed text.

For a real session without scripts, `--keep` saves the audio and text in `recordings/sessions`, including anyone else's voice, so ask them first. `--review` then shows the typed text next to drafts of what each of us said. To score a take, save the right words as `NNN-mine.txt` in the session folder and run it again.
