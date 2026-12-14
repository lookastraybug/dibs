# Dibs

A Mac menu bar app for dictation that types only your voice, even when someone talks over you.

Source: [lookastraybug/dibs](https://github.com/lookastraybug/dibs) (private). Decisions are in [DECISIONS.md](DECISIONS.md).

## How it works

1. You read a short text once, about 20 s, so Dibs knows your voice.
2. While you talk, LS-EEND labels who speaks when.
3. When you stop, each phrase labelled as you is compared with your voice. Phrases that do not match are dropped. When unsure, Dibs drops your words rather than type theirs.
4. DiCoW, a Whisper model that is told who speaks when, writes your words.
5. Parakeet reads the same audio, and its capitals and punctuation are copied onto DiCoW's words. Dibs then types them into the app in front.

Parakeet also writes the rough live text and follows along during voice setup. DiCoW runs on the GPU with [MLX Swift](https://github.com/ml-explore/mlx-swift), and the other models come from [FluidAudio](https://github.com/FluidInference/FluidAudio). It is all Swift.

## Build and run

Needs macOS 26 or later, and Xcode 26 or later with its Metal toolchain. Tested only on a MacBook M5 with macOS 27.

```sh
app/build.sh
open app/build/Dibs.app
```

The first launch downloads the speech models, 1.4 GB in total. DiCoW comes from [our 8-bit version](https://huggingface.co/aryabhushan/dibs-dicow-8bit) on Hugging Face, the others from FluidAudio's public pages. If ours is not available, Dibs gets the [original DiCoW](https://huggingface.co/BUT-FIT/DiCoW_v3_3) instead, 4.1 GB in total, and shrinks it on the Mac. Full precision (16 bits) in Settings also needs the original, a 3.57 GB download the first time. Models, voice and kept dictations are in `~/Library/Application Support/Dibs`.

macOS asks for the microphone and for Accessibility, which is what lets Dibs type. ⌥ Space starts and stops. Settings has other ways to start (fn, a key of your choice, a long press on the trackpad), push to talk, typing as you speak and how it looks. If the menu bar icon is hidden, opening Dibs again shows Settings.

Tests never touch the real app. They use a separate copy, with the models in `models/` here:

```sh
swift test --disable-keychain
app/check.sh enroll.m4a clip.m4a     # recordings in place of the microphone, and no typing
app/rehearse.sh enroll.m4a clip.m4a  # the same, with real key presses and typing into its own window
```

## Privacy

Audio and text stay on the Mac. Dibs goes online only to download the models. It keeps the voice setup recording and a voiceprint in its own folder in Application Support. The voiceprint also learns from dictations where nobody else is heard. Dictations are not saved unless Keep audio is on, and that also records anyone else in the room, so ask them first. Git ignores recordings, voiceprints and models.

## Results

Own errors are the share of my words that came out wrong. Leak is the share of the other person's words that got typed.

| Test | Own errors | Leak |
| --- | --- | --- |
| Real session, 5 takes, both of us speaking freely | 12 of 151 words | 0 of 91 |
| 13 recordings and mixes of the two of us | 4.7% | 0.8% |
| 20 public pairs, me alone | 2.5% | 0.3% |
| 20 public pairs, both equally loud | 9.1% | 0.6% |
| 20 public pairs, the other 10 dB quieter | 2.9% | 0.4% |
| 12 public pairs taking turns | 9 of 300 words | 1 of 163 |

- The wait after stopping was 0.4 to 0.7 s on the five takes, and 1.6 to 1.8 s after a minute of talking.
- Dibs uses about 1.2 GB of memory while open, and up to 1.7 GB.
- The takes, mixes and public pairs ran with the half-size model. The last row ran with the Python version of DiCoW, before the move to Swift.

Not tested yet:

- A real conversation with us taking turns. Only recordings joined together were tried, where 0 or 1 of their words got typed.
- More than one pair of real voices, other rooms, other microphones, and other Macs.
- Losing the internet halfway through the first download.

Known gaps: a comma or full stop can be missing or in the wrong place, numbers stay as words, and live words shown in the pill can briefly be someone else's. Words typed as you speak go through a stricter check, and the final text replaces them.

More in [app](results/app.md) and [native-port](results/native-port.md).

## The eight directions

Compared on the same clip of two people talking at once, one take. Parakeet alone got 23.3% of my words wrong there.

| | Direction | Own errors | Leak | Outcome |
| --- | --- | --- | --- | --- |
| A | [Voiceprint gate](results/voiceprint-gate.md) | 23.3% | 0% | Used in Dibs to check each phrase. No help when both talk at once |
| B | [Streaming diarization](results/streaming-diarization.md) | 17.3% | 0.7% | Used in Dibs to label who speaks when |
| C | [Extract my voice first](results/extraction.md), with A | 8.7% | 0.7% | Second best. Not used |
| D | [Filter the speech model's input](results/voicefilter-lite.md) | 22.7% | 0.7% | Trained once, not usable |
| E | [Speech model that follows one speaker](results/target-speaker-asr.md), DiCoW | 4.0% | 0% | Best. Used in Dibs, with A and B |
| F | [Learn from everyday dictation](results/passive-personalization.md) | | | Simulated only. Drops fewer short phrases. Used in Dibs |
| G | [Personal voice detector](results/personal-vad.md) | 21.3% | 0.7% | Trained twice, not usable |
| H | [Closer microphone](results/loudness.md) | | | Not tested |

Apple's voice isolation was also tried and did not work well for this: [apple-isolation](results/apple-isolation.md).

## Folders

- `app/`: the app. `Sources/Engine` listens and types, `Sources/Interface` is only views
- `Sources/`: shared parts, and `lockbench`, the measuring tool
- `directions/`: one folder per direction, and `native-port`, which runs DiCoW in Swift
- `bench/`: Python tests and comparisons, not part of the app
- `live/`: the older terminal version
- `results/`: one log per test
- `docs/`: [research notes](docs/research.md), [test tools](docs/tools.md) and the [recording plan](docs/recording.md)
- `site/`: the website

## Website

The source is in `site/`: plain HTML, CSS and JavaScript, with no build step. It is planned for a subdomain of straybug.com and is not deployed yet. To see it, run this and open http://localhost:8090:

```sh
python3 -m http.server 8090 -d site
```

## Licenses and sizes

Checked 2026-12-13 from GitHub and Hugging Face. Dibs uses FluidAudio, Parakeet 0.6B v3, Silero VAD, the speaker embeddings, LS-EEND, DiCoW and MLX Swift. The rest was tested or considered.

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
| [MLX Swift 0.33.1](https://github.com/ml-explore/mlx-swift) | MIT | Built into the app |
| [LibriSpeech](https://huggingface.co/datasets/openslr/librispeech_asr), test and training speech | CC BY 4.0 | 350 MB test set |
| [Listen-Then-Resynthesize](https://huggingface.co/eelx/LTR-STSE) | MIT code, CC BY-NC 4.0 weights | Not checked |

CC BY requires credit if the app is shared.
