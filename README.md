# Speaker-locked dictation

A native Mac dictation app that types only the enrolled speaker's words, even when someone else talks at the same time.

Source: [lookastraybug/speaker-locked-dictation](https://github.com/lookastraybug/speaker-locked-dictation) (private).

## Question

Can a local Mac pipeline transcribe only my voice when someone else talks over me, with low leak and under ~2 s delay?

Decisions are in [DECISIONS.md](DECISIONS.md).

## Directions

This is an open comparison. No direction is preferred until it is measured. Delay figures below are from the linked sources, not from this Mac.

| | Direction | Handles | Delay | Availability | Status |
| --- | --- | --- | --- | --- | --- |
| A | Voiceprint gate: drop chunks that do not match me | Taking turns. Cannot split two voices in one chunk | About 30 to 50 ms per chunk for the voice check, on synthetic speech | Ready models in FluidAudio | Run. Good for taking turns, no help in overlap |
| B | Streaming diarization: label who speaks, keep only me | Taking turns. Can flag overlap but not separate it | LS-EEND: 900 ms warmup, 100 ms updates. Sortformer low-latency: 1040 ms warmup, 480 ms updates ([source](https://github.com/FluidInference/FluidAudio/blob/v0.18.7/Documentation/Models.md)) | Ready models in FluidAudio | Run. Better than A in overlap, but cannot recover hidden words |
| C | Extract my voice from the audio, then transcribe | Overlap | 20 to 100 ms for most online systems in [REAL-TSE](https://arxiv.org/html/2607.15198v1), not counting compute time | WeSep: older checkpoints, new ones not released. OpenSpeakerBeam-SS: weights, but its author calls performance modest. ClearerVoice: audio-only version is 8 kHz | Run. Second best, with the gate on top |
| D | Filter the ASR's input features, VoiceFilter-Lite style | Overlap | Streaming by design. Not measured | No official weights found. Train our own | Tried once, not usable. It does not choose a person |
| E | ASR that follows one speaker | Overlap | Listen-Then-Resynthesize: 80 ms to 2 s chunks on an NVIDIA GPU. DiCoW: not checked | Research code and weights. DiCoW also needs to be told who speaks when | Run. Best so far. About 0.6 s wait after a 10 s sentence, added up from its parts. [Live version](results/live.md) built |
| F | Passive personalization: keep improving from everyday dictation, using only confident chunks with one speaker | Depends on the base model | Not measured | Build our own. No long recording: enrollment stays at 60 s or less | Simulated. Fewer short phrases dropped, so worth adding to E. Not tried in a live app |
| G | Personal VAD: label each moment as me, someone else or silence | Taking turns. Could trigger C or D during overlap | Frame by frame. Not measured | Train our own | Tried twice, not usable. It does not carry over from clean training speech to the MacBook mic |
| H | Hardware: close headset mic, contact or throat mic, built-in mics | Can make the other voice quieter before any model runs | None from models | Headset or built-in first. A contact mic would be a purchase | Not started |

Combinations to try: headset + A, contact mic as the "is it me" signal + C, G + C, B + C.

## Evaluation

Every direction gets the same recordings and implements the same `Direction` interface.

| Metric | Meaning | Target |
| --- | --- | --- |
| Own word error rate (WER) | Errors in my words, compared with my solo reading | Set after the solo baseline |
| Leak rate | Share of the other speaker's words that get typed | < 2% |
| Added delay | Extra wait after I stop, compared with ASR alone | < 0.5 s |
| Real-time factor | Processing time divided by audio length | Not set |
| Peak memory | During transcription | Not set |

Targets are guesses. Total delay after I stop should stay under about 2 s.

Audio: solo A, solo B, both at once, taking turns, and offline mixes. See the [recording plan](docs/recording.md). Live recordings decide the result, since mixes miss some real room effects.

### Results

One take of each clip, one mic, one pair of voices. Use these to compare directions, not to predict other rooms or people. Details are in [results](results).

- `both` is the only realistic overlap clip. The MacBook was near me and the other person was in their own seat, so it may be an easy case.
- In `other_solo` the MacBook was handed to the other person. Mixes made from it are a stress test with a close, clear voice, not a copy of the room.
- Still to record: `other_solo_seat` (the other person reads script B from their seat, MacBook near me) and `both_loud` (both at once, the other person at full dictation volume).

| Direction | Me alone, own WER | `both`, own WER | `both`, leak | Log |
| --- | --- | --- | --- | --- |
| None, Parakeet only | 6.7% | 23.3% | 0% | |
| A, gate at 0.5 | 7.3% | 23.3% | 0% | [voiceprint-gate](results/voiceprint-gate.md) |
| B, LS-EEND DIHARD III | 6.7% | 17.3% | 0.7% | [streaming-diarization](results/streaming-diarization.md) |
| C + gate, WeSep, whole clip | 7.3% | 8.7% | 0.7% | [extraction](results/extraction.md) |
| C + gate, WeSep, 1 s steps | 8.0% | 12.0% | 2.1% | [extraction](results/extraction.md) |
| **E, DiCoW with A and B choosing the speaker** | 3.3% | 4.0% | 0% | [target-speaker-asr](results/target-speaker-asr.md) |
| G, second try, 57 training voices | 96.7% | 21.3% | 0.7% | [personal-vad](results/personal-vad.md) |
| D, 25 minutes of training | 11.3% | 22.7% | 0.7% | [voicefilter-lite](results/voicefilter-lite.md) |
| F, on top of A | | | | [passive-personalization](results/passive-personalization.md): drops fewer short phrases |
| H, loudness | | | | [loudness](results/loudness.md): not tested yet. The laptop moved between clips |

On public voices, 10 s of enrollment works about as well as 60 s for A, C and E.

## Structure

- `Sources/LockCore`: audio, mixing, scoring, and the `Direction` interface
- `directions/<name>`: one folder per direction
- `Sources/FluidModels`: FluidAudio's models behind the shared interfaces
- `Sources/lockbench`: command-line tool
- `Sources/LiveListening`: microphone, speaker labels and learning, shared by the app and the live version
- `Sources/locklive` and `live/`: the live version, in the terminal
- `results/`: one log per direction
- `bench/`: Python or MLX model comparisons, when needed. Not part of the app

- `app/`: the menu bar app. `Sources/Engine` listens, transcribes and types. `Sources/Interface` is only views, so the design can change on its own
- `site/`: the product website

## Run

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

For real recordings, follow the [quick session](docs/recording.md#quick-session), then run `./scripts/real-check.sh`.

### Dibs, the menu bar app

Needs the steps above and DiCoW in `models/dicow/`. The app itself is all Swift. Python, set up as in [extraction](results/extraction.md), is needed once, to convert the model:

```sh
bench/.venv/bin/python directions/native-port/convert.py
"$(directions/native-port/build.sh)" shrink 8 models/dicow-mlx models/dicow-mlx-8bit
app/build.sh
open "app/build/Dibs.app"
```

⌥ Space starts and stops a dictation, and the text is typed into the app in front. macOS asks for the microphone, for this Documents folder, and for Accessibility, which is what lets it type. If it cannot type, the text waits in the menu. It shares my voice with the terminal version, in `recordings/live`. Build again if this folder moves.

Keep audio saves every dictation in `recordings/sessions`, including anyone else's voice, so ask them first. It is off by default, and `live/run.sh --review` reads what it saves. What was tested is in [results/app.md](results/app.md).

```sh
app/check.sh enroll.m4a clip.m4a     # recordings instead of the microphone, and no typing
app/rehearse.sh enroll.m4a clip.m4a  # the same, with real key presses, a long press, and typing into its own window
SCREENS=<folder> swift test --disable-keychain --filter screens    # draw the screens to files
```

### Dictate live

Needs the steps above, the Python setup in [extraction](results/extraction.md) and DiCoW in `models/dicow/`.

```sh
live/run.sh
```

The first time, it records 10 s of my voice. Then Enter starts and stops a dictation. `--check` shows `scripts/short-a.txt` to read and scores it, while the other person reads `scripts/short-b.txt`. `--check long` uses recording scripts A and B. `--enroll` records my voice again, and `--forget` drops what it learned. Everything stays in `recordings/live`, and only the last dictation's audio is kept. The log there includes the typed text.

For a real session without scripts, `--keep` saves the audio and text in `recordings/sessions`, including anyone else's voice, so ask them first. `--review` then shows the typed text next to drafts of what each of us said. To score a take, save the right words as `NNN-mine.txt` in the session folder and run it again.

### Website

`site/` is the product website: plain HTML, CSS and JavaScript, no build step. The homepage's 3D story is CSS 3D in `home.js`, with no libraries. Text in square brackets is still to confirm before launch.

```sh
python3 -m http.server 8090 -d site
```

Then open http://localhost:8090. Nothing is deployed.

## Speed techniques to test

- **Extract only during overlap.** Use a cheap check first, so the heavier model rarely runs.
- **Personal VAD.** A [130K-parameter network](https://arxiv.org/abs/1908.04284) uses the enrolled voiceprint to label each frame as target speech, other speech or no speech. It beat running separate VAD and speaker recognition in the paper's setup.
- **Short chunks and little look-ahead.** In [REAL-TSE](https://arxiv.org/html/2607.15198v1), most online systems were compact BSRNN or TF-GridNet models. Their delay came mainly from STFT, hop buffering, look-ahead and chunking.
- **Adapt to real recordings.** In the same challenge, adapting to real data consistently beat training on synthetic mixes alone. The microphone recording the conversation mattered more than the enrollment microphone, and the farthest one did worst.
- **Smaller numbers.** Quantize models and run them on the Neural Engine through Core ML.
- **Filter features, not audio.** See below.
- **Quality reference.** [Listen, Then Resynthesize](https://arxiv.org/abs/2612.05293) ([code](https://github.com/AmphionTeam/Listen-Then-Resynthesize)) recognizes the target's words, then regenerates their voice. It needs Linux and an NVIDIA GPU, and its weights are non-commercial, so it is a reference and not an app candidate.

REAL-TSE is also a warning: its four baseline systems had token error rates of 80% to 84% on the two evaluation sets. Real overlapped conversation is much harder than clean mixes.

### VoiceFilter-Lite

[Paper](https://arxiv.org/abs/2009.04323), [Google's summary](https://research.google/blog/improving-on-device-speech-recognition-with-voicefilter-lite/).

- It filters the ASR's own input: 128 log-Mel bands, stacked by 4. It never rebuilds audio.
- It uses three one-directional LSTM layers. The 256-unit version is 2.2 MB in 8-bit.
- On Google's speech queries with added competing speech, that version cut WER from 56.5% to 31.4%. Google's "25.1%" is this difference in percentage points. Clean WER went from 15.2% to 15.4%.
- With added echo, WER went from 53.8% to 39.1%.
- Its training loss penalizes deleting the target's words more than leaving noise in. It filters harder when it detects overlap.

Open versions ([maum-ai/voicefilter](https://github.com/maum-ai/voicefilter), [Edresson/VoiceSplit](https://github.com/Edresson/VoiceSplit)) follow the older 2018 VoiceFilter. The first one's author warns it can be unreliable, and it has no license file that GitHub recognizes.

Where the filter could go:

- **Parakeet in FluidAudio 0.18.7:** possible. The 0.6B v3 model has separate Core ML steps. `Preprocessor` outputs `mel` as 1 × 128 × 1501 for 15 s of audio, and `Encoder` takes that same array. FluidAudio's `AsrModels` also has a public initializer that accepts the two steps separately. The 110M model joins them, so it would not work.
- **Whisper large-v3-turbo:** it also uses 128 bands, with a 10 ms hop.

Matching shapes are not enough. The filter must be trained on the exact features, including normalization, that its ASR expects.

Later training plan: a small LSTM that takes the voiceprint, trained on synthetic two-person mixes, then tuned on my recordings. Check dataset licenses and ask before downloading any.

## Licenses and sizes

Checked 2026-12-13 from GitHub and Hugging Face. FluidAudio, Parakeet 0.6B v3, Silero VAD and the older speaker embedding set are installed.

| Part | License | Size |
| --- | --- | --- |
| [FluidAudio 0.18.7](https://github.com/FluidInference/FluidAudio) | Apache 2.0. Its prebuilt text-normalization library is switched off here, but Swift still downloads it (94 MB) | About 300 MB repository |
| [Parakeet 0.6B v3](https://huggingface.co/FluidInference/parakeet-tdt-0.6b-v3-coreml) | CC BY 4.0 | 470 MB installed |
| [Parakeet Ultra](https://huggingface.co/FluidInference/parakeet-ultra-coreml) | CC BY 4.0 | 632 MB |
| [Silero VAD](https://huggingface.co/FluidInference/silero-vad-coreml) | MIT | 1 MB installed |
| [Speaker embeddings](https://huggingface.co/FluidInference/speaker-diarization-coreml) | CC BY 4.0, with an MIT segmentation model in the older set | 13 MB installed |
| [LS-EEND](https://huggingface.co/FluidInference/ls-eend-coreml) | MIT | 45 MB per variant installed |
| [Sortformer](https://huggingface.co/FluidInference/diar-streaming-sortformer-coreml) | CC BY 4.0 on the model page | About 250 MB per variant |
| [WeSep 2024](https://github.com/wenet-e2e/wesep/tree/wesep_2024) | Apache 2.0, with exceptions for some third-party parts. Checkpoint listed as Apache 2.0, trained on VoxCeleb | 270 MB installed |
| [OpenSpeakerBeam-SS](https://github.com/helloooideeeeea/OpenSpeakerBeam-SS) | MIT | Not checked |
| [ClearerVoice](https://github.com/modelscope/ClearerVoice-Studio) | Apache 2.0 code | Not checked |
| [DiCoW v3.3](https://huggingface.co/BUT-FIT/DiCoW_v3_3) | CC BY 4.0 | 3.6 GB installed |
| [LibriSpeech](https://huggingface.co/datasets/openslr/librispeech_asr), test and training speech | CC BY 4.0 | 350 MB test set |
| [Listen-Then-Resynthesize](https://huggingface.co/eelx/LTR-STSE) | MIT code, CC BY-NC 4.0 weights | Not checked |

CC BY requires credit if the app is shared.

## Findings

Still open, with two strong leads on the one real overlap clip. DiCoW, with the voiceprint and speaker labels choosing me, makes 4.0% errors. Extracting my voice before Parakeet makes 8.7%, or about 9 to 12% in live steps. Parakeet alone makes 23.3%. The gate alone handles taking turns but not overlap. The [live version](results/live.md) of DiCoW gets the same 4.0% with recordings played at real speed, and text about 0.6 s after a 10 s dictation. In the first live take with the other person talking, it typed all 43 of my words correctly and none of theirs, 0.9 s after I stopped. Of two shorter takes with both of us speaking freely, one was clean and one probably let some of their words through. In a real five-take session with both of us speaking freely, about 8% of my words were wrong and I found none of theirs.
