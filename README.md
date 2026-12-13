# Speaker-locked dictation

A native Mac dictation app that types only the enrolled speaker's words, even when someone else talks at the same time.

Source: [lookastraybug/speaker-locked-dictation](https://github.com/lookastraybug/speaker-locked-dictation) (private).

## Question

Can a local Mac pipeline transcribe only my voice when someone else talks over me, with low leak and under ~2 s delay?

## Directions

This is an open comparison. No direction is preferred until it is measured. Delay figures below are from the linked sources, not from this Mac.

| | Direction | Handles | Delay | Availability | Status |
| --- | --- | --- | --- | --- | --- |
| A | Voiceprint gate: drop chunks that do not match me | Taking turns. Cannot split two voices in one chunk | Not measured | Ready models in FluidAudio | Gate logic tested with fake models. Real models not installed |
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

Nothing measured yet.

## Structure

- `Sources/LockCore`: audio, mixing, scoring, and the `Direction` interface
- `directions/<name>`: one folder per direction
- `Sources/lockbench`: command-line tool
- `bench/`: Python or MLX model comparisons, when needed. Not part of the app

The SwiftUI menu bar app will use whichever direction wins.

## Run

Needs Xcode. No other dependencies.

```sh
swift test
swift run lockbench mix me.wav other.wav 0.5 -5 mix.wav
swift run lockbench score output.txt scripts/speaker-a.txt scripts/speaker-b.txt
```

`mix` overlaps the other speaker with the last 50% of my clip, 5 dB quieter than me.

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

Checked 2026-12-13 from GitHub and Hugging Face. Nothing is downloaded.

| Part | License | Size |
| --- | --- | --- |
| [FluidAudio 0.18.7](https://github.com/FluidInference/FluidAudio) | Apache 2.0. Also fetches a prebuilt text-normalization library, which Swift 6.2 and later can switch off | About 300 MB repository |
| [Parakeet 0.6B v3](https://huggingface.co/FluidInference/parakeet-tdt-0.6b-v3-coreml) | CC BY 4.0 | About 0.5 GB for the standard model files |
| [Parakeet Ultra](https://huggingface.co/FluidInference/parakeet-ultra-coreml) | CC BY 4.0 | 632 MB |
| [Silero VAD](https://huggingface.co/FluidInference/silero-vad-coreml) | MIT | About 1 MB per version |
| [Speaker embeddings](https://huggingface.co/FluidInference/speaker-diarization-coreml) | CC BY 4.0, with an MIT segmentation model in the older set | 129 MB for the whole repository, less for one set |
| [LS-EEND](https://huggingface.co/FluidInference/ls-eend-coreml) | MIT | Not checked |
| [Sortformer](https://huggingface.co/FluidInference/diar-streaming-sortformer-coreml) | CC BY 4.0 on the model page | About 250 MB per variant |
| [WeSep](https://github.com/wenet-e2e/wesep) | Apache 2.0, with exceptions for some third-party parts | Not checked |
| [OpenSpeakerBeam-SS](https://github.com/helloooideeeeea/OpenSpeakerBeam-SS) | MIT | Not checked |
| [ClearerVoice](https://github.com/modelscope/ClearerVoice-Studio) | Apache 2.0 code | Not checked |
| [DiCoW v3.3](https://huggingface.co/BUT-FIT/DiCoW_v3_3) | CC BY 4.0 | Not checked |
| [Listen-Then-Resynthesize](https://huggingface.co/eelx/LTR-STSE) | MIT code, CC BY-NC 4.0 weights | Not checked |

CC BY requires credit if the app is shared.

## Findings

No experiment findings yet.
