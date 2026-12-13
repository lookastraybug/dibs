# Speaker-locked dictation

A native Mac dictation app that types only the enrolled speaker's words, even when someone else talks at the same time.

Source: [lookastraybug/speaker-locked-dictation](https://github.com/lookastraybug/speaker-locked-dictation) (private).

## Question

Can a local Mac pipeline transcribe only my voice when someone else talks over me, with low leak and under ~2 s delay?

## Directions

This is an open comparison. No direction is preferred until it is measured. Delay figures below are from the linked sources, not from this Mac.

| | Direction | Handles | Delay | Availability | Status |
| --- | --- | --- | --- | --- | --- |
| A | Voiceprint gate: drop chunks that do not match me | Taking turns. Cannot split two voices in one chunk | About 30 to 50 ms per chunk for the voice check, on synthetic speech | Ready models in FluidAudio | Running. First check on synthetic voices below |
| B | Streaming diarization: label who speaks, keep only me | Taking turns. Can flag overlap but not separate it | LS-EEND: 900 ms warmup, 100 ms updates. Sortformer low-latency: 1040 ms warmup, 480 ms updates ([source](https://github.com/FluidInference/FluidAudio/blob/v0.18.7/Documentation/Models.md)) | Ready models in FluidAudio | Not started |
| C | Extract my voice from the audio, then transcribe | Overlap | 20 to 100 ms for most online systems in [REAL-TSE](https://arxiv.org/html/2607.15198v1), not counting compute time | WeSep: older checkpoints, new ones not released. OpenSpeakerBeam-SS: weights, but its author calls performance modest. ClearerVoice: audio-only version is 8 kHz | Not started |
| D | Filter the ASR's input features, VoiceFilter-Lite style | Overlap | Streaming by design. Not measured | No official weights found. Train our own | Not started |
| E | ASR that follows one speaker | Overlap | Listen-Then-Resynthesize: 80 ms to 2 s chunks on an NVIDIA GPU. DiCoW: not checked | Research code and weights. DiCoW also needs to be told who speaks when | Not started |
| F | Small model tuned on my voice | Depends on the base model | Not measured | Train our own | Not started |
| G | Personal VAD: label each moment as me, someone else or silence | Taking turns. Could trigger C or D during overlap | Frame by frame. Not measured | Train our own | Not started |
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

One take of each clip, one mic, one pair of voices. Use these to compare directions, not to predict other rooms or people.

#### Two real voices, 2026-12-13

`both` is the real overlap recording. Run with `./scripts/real-check.sh`.

| Clip | Own WER, no gate | Leak, no gate | Own WER, gate 0.5 | Leak, gate 0.5 |
| --- | --- | --- | --- | --- |
| Me alone | 6.7% | 0.7% | 7.3% | 0.7% |
| Other person alone | | 91.6% | | 0% |
| `both`, real overlap | 23.3% | 0% | 23.3% | 0% |

- **The gate did nothing useful on `both`.** It dropped one chunk with no words in it. Parakeet typed none of the other person's words even without the gate, but it lost 16 points of my accuracy, mostly missing phrases.
- **Voice match:** me 0.483 to 0.839 over 19 chunks, other person 0.180 to 0.363 over 17. Any threshold from 0.37 to 0.48 separates these two clips perfectly. I kept 0.5, which costs one word but leaks less in loud mixes.
- **`both` may be an easy case.** The other person was about 9 dB louder than me in `other_solo`, yet none of their words came through in `both`. They may have been quieter or farther away.

Offline mixes of `me_solo` and `other_solo`, gate at 0.5. Run with `./scripts/mix-sweep.sh`. Overlap is the share of my clip they talk over, and level is their loudness compared with mine.

| Overlap | Level | Own WER, no gate | Leak, no gate | Own WER, gate | Leak, gate |
| --- | --- | --- | --- | --- | --- |
| None, one after the other | -10 to 5 dB | 106.7 to 108.7% | 96.5 to 97.2% | 7.3% | 0.7% |
| 25% | -5 dB | 86.7% | 74.1% | 18.0% | 0.7% |
| 25% | 5 dB | 87.3% | 74.1% | 24.0% | 4.2% |
| 50% | -5 dB | 75.3% | 55.2% | 30.7% | 9.1% |
| 50% | 5 dB | 86.0% | 67.1% | 50.7% | 5.6% |
| 100% | -10 dB | 34.7% | 2.1% | 34.7% | 2.1% |
| 100% | -5 dB | 50.7% | 7.0% | 51.3% | 2.8% |
| 100% | 0 dB | 57.3% | 16.1% | 57.3% | 11.2% |
| 100% | 5 dB | 89.3% | 42.7% | 93.3% | 9.1% |

The gate solves taking turns for these two voices. It does not recover my words during overlap.

#### Loudness as a clue, 2026-12-13

It does not work on these clips. The other person's chunks were louder than mine (median -32.1 dBFS against -40.7), so "louder is me" is right only 53% of the time. The voiceprint alone already separates every chunk, and adding loudness to it shrinks that gap. This says nothing about a headset, which changes the balance at the microphone.

#### Solo baseline, 2026-12-13

Direction A on my real voice: `me_enroll` (32 s) and `me_solo` (67 s, script A). One take, one mic, nobody else talking. Run with `./scripts/real-check.sh`.

| | No gate | Gate at 0.5 |
| --- | --- | --- |
| Own WER | 6.7% (10/150) | 7.3% (11/150) |
| Chunks kept | 19 of 19 | 18 of 19 |

- **Match:** 0.673 to 0.839 for chunks of 1.48 s or longer. The one shorter chunk, 0.97 s, scored 0.483 and was dropped, which lost the word "Then".
- **Errors:** 5 of the 10 are spelling or contractions: "harbour", "theatre", "neighbour" and "I'll" for "I will", which counts twice. Of the other 5, 4 are extra words ("build", "the damaged", "light"), 3 of them next to chunk cuts, and 1 is "gulf" for "gulls".
- **Speed:** 28 to 40 ms per chunk for the voice check and 33 to 43 ms to transcribe, with the gate on. The whole clip took 1.31 s, a real-time factor of 0.020. Peak memory was 190 MB. Delay after I stop speaking is not measured yet.
- **Leak:** the scorer reports 1 of 143 words with nobody else speaking. That is a shared common word, so it is the noise floor.
- **Short chunks:** the 0.5 threshold came from synthetic voices and is too strict for chunks under about 1 s. Do not retune it until there is a second real voice.

#### Enrollment check, 2026-12-13

One take, one mic. Voiceprint from the first 10 s of `me_enroll`, matched against the last 22 s. This only checks that enrollment works on my voice. There is no script for this clip, so no WER.

| Audio | Chunks | Match |
| --- | --- | --- |
| Me, chunks of 1.7 s or longer | 6 | 0.647 to 0.822 |
| Me, one 0.7 s chunk, possibly not speech | 1 | 0.323 |
| Daniel, a synthetic voice | 14 | -0.086 to 0.188 |

- The 0.5 threshold separates all but the 0.7 s chunk. A real second person will be a harder test than Daniel.
- Each chunk took 27 to 38 ms for the voice check and 33 to 45 ms to transcribe. Real-time factor was 0.023.
- The recording is quiet, at about -40 dBFS during speech.

#### Synthetic check, 2026-12-13

Direction A on computer-generated voices mixed digitally: Samantha as me, Daniel as the other speaker. Apple M5, Parakeet 0.6B v3, chunks up to 5 s. This shows that the pipeline runs and where it breaks. It does not predict results with real people in a room.

The 0.5 threshold was picked from these same two voices, between Samantha's lowest solo match (0.867) and Daniel's highest (0.146).

| Clip | Own WER, no gate | Leak, no gate | Own WER, gate | Leak, gate |
| --- | --- | --- | --- | --- |
| Me alone | 6.5% | 0% | 6.5% | 0% |
| Taking turns | 106.5% | 94.2% | 21.5% | 11.6% |
| Other speaker over my last half, 5 dB quieter | 69.9% | 54.7% | 18.3% | 0% |
| Other speaker over all of me, 5 dB quieter | 50.5% | 17.4% | 45.2% | 0% |
| Other speaker over all of me, 5 dB louder | 96.8% | 69.8% | 100% | 0% |

- **Full overlap:** the gate stops the leak but does not recover my lost words. When the other voice is louder, it drops everything.
- **Taking turns:** the leak came from one chunk that held the end of my speech and the start of theirs. Chunks need to split when the speaker changes.
- **Similar voices:** Karen matched Samantha at 0.50 to 0.59, so 7 of 8 chunks passed. Moira, Tessa and Kathy were all dropped, at 0.34 or lower.
- **Speed:** each chunk took about 30 to 50 ms for the voice check and usually 35 to 75 ms to transcribe. Delay after I stop speaking is not measured yet.
- **Scoring:** some solo errors are formatting, such as "$4,000" for "four thousand dollars" and "harbour" for "harbor".
- **Enrollment:** FluidAudio's voiceprint uses at most 10 s of audio at a time, so longer enrollment clips are cut.

## Structure

- `Sources/LockCore`: audio, mixing, scoring, and the `Direction` interface
- `directions/<name>`: one folder per direction
- `Sources/FluidModels`: FluidAudio's models behind the shared interfaces
- `Sources/lockbench`: command-line tool
- `bench/`: Python or MLX model comparisons, when needed. Not part of the app

The SwiftUI menu bar app will use whichever direction wins.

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
| [LS-EEND](https://huggingface.co/FluidInference/ls-eend-coreml) | MIT | Not checked |
| [Sortformer](https://huggingface.co/FluidInference/diar-streaming-sortformer-coreml) | CC BY 4.0 on the model page | About 250 MB per variant |
| [WeSep](https://github.com/wenet-e2e/wesep) | Apache 2.0, with exceptions for some third-party parts | Not checked |
| [OpenSpeakerBeam-SS](https://github.com/helloooideeeeea/OpenSpeakerBeam-SS) | MIT | Not checked |
| [ClearerVoice](https://github.com/modelscope/ClearerVoice-Studio) | Apache 2.0 code | Not checked |
| [DiCoW v3.3](https://huggingface.co/BUT-FIT/DiCoW_v3_3) | CC BY 4.0 | Not checked |
| [Listen-Then-Resynthesize](https://huggingface.co/eelx/LTR-STSE) | MIT code, CC BY-NC 4.0 weights | Not checked |

CC BY requires credit if the app is shared.

## Findings

The question is still open. On synthetic voices, the voiceprint gate helps when people take turns but cannot recover my words during full overlap. With two real voices, the gate works when we take turns and does not help when we overlap.
