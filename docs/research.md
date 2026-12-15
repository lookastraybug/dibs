# Research notes

Notes from before and during the comparison of the eight directions. Results are in [results](../results).

## Directions

This is an open comparison. No direction is preferred until it is measured. Delay figures below are from the linked sources, not from this Mac.

| | Direction | Handles | Delay | Availability | Status |
| --- | --- | --- | --- | --- | --- |
| A | Voiceprint gate: drop chunks that do not match me | Taking turns. Cannot split two voices in one chunk | About 30 to 50 ms per chunk for the voice check, on synthetic speech | Ready models in FluidAudio | Run. Good for taking turns, no help in overlap |
| B | Streaming diarization: label who speaks, keep only me | Taking turns. Can flag overlap but not separate it | LS-EEND: 900 ms warmup, 100 ms updates. Sortformer low-latency: 1040 ms warmup, 480 ms updates ([source](https://github.com/FluidInference/FluidAudio/blob/v0.18.7/Documentation/Models.md)) | Ready models in FluidAudio | Run. Better than A in overlap, but cannot recover hidden words |
| C | Extract my voice from the audio, then transcribe | Overlap | 20 to 100 ms for most online systems in [REAL-TSE](https://arxiv.org/html/2607.15198v1), not counting compute time | WeSep: older checkpoints, new ones not released. OpenSpeakerBeam-SS: weights, but its author calls performance modest. ClearerVoice: audio-only version is 8 kHz | Run. Second best, with the gate on top |
| D | Filter the ASR's input features, VoiceFilter-Lite style | Overlap | Streaming by design. Not measured | No official weights found. Train our own | Tried once, not usable. It does not choose a person |
| E | ASR that follows one speaker | Overlap | Listen-Then-Resynthesize: 80 ms to 2 s chunks on an NVIDIA GPU. DiCoW: not checked | Research code and weights. DiCoW also needs to be told who speaks when | Run. Best so far. About 0.6 s wait after a 10 s sentence, added up from its parts. [Live version](../results/live.md) built |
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

Audio: solo A, solo B, both at once, taking turns, and offline mixes. See the [recording plan](recording.md). Live recordings decide the result, since mixes miss some real room effects.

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

CC BY requires credit when the app is shared. The credits for what Dibs ships with are in [THIRD_PARTY_NOTICES.md](../THIRD_PARTY_NOTICES.md).
