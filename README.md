# Speaker-locked dictation

A native Mac dictation app that types only the enrolled speaker's words, even when someone else talks at the same time.

Source: [lookastraybug/speaker-locked-dictation](https://github.com/lookastraybug/speaker-locked-dictation) (private).

## Question

Can a local Mac pipeline transcribe only my voice when someone else talks over me, with low leak and under ~2 s delay?

## Approach

1. Enroll once: record my voice and save a voiceprint.
2. Voice activity detection (VAD) finds speech.
3. Cut speech into chunks of about 5 s.
4. Check each chunk against the voiceprint, with loudness as a second signal. Drop chunks that are not me.
5. Optionally extract only my voice from overlapped chunks, using the voiceprint.
6. Transcribe (ASR).

The voiceprint check alone cannot separate two people inside one chunk. Step 5, or an ASR model that targets one speaker, has to handle overlap.

## Stack

- App: Swift and SwiftUI, in the menu bar.
- Primary candidate: FluidAudio, for Parakeet ASR on Core ML, Silero VAD, and speaker embeddings.
- `bench/`: Python and MLX, only for comparing models offline. Not part of the app.

## Test matrix

Candidates still need checks for Mac support, license, and speed.

| Part | Candidates |
| --- | --- |
| ASR | Parakeet via FluidAudio; Whisper large-v3-turbo via MLX or whisper.cpp |
| Overlap handling | None (voiceprint gate only); OpenSpeakerBeam-SS; WeSep; DiCoW (target-speaker ASR, replaces the ASR step) |
| Microphone | Built-in; headset |

## Metrics

Targets are guesses until there is a baseline.

| Metric | Meaning | Target |
| --- | --- | --- |
| Own-speech word error rate (WER) | Errors in my words during overlap, compared with my solo reading | Set after the solo baseline |
| Leak rate | Share of the other speaker's words that get typed | < 2% |
| Added delay | Extra wait after I stop, compared with ASR alone | < 0.5 s |

Total delay after I stop should stay under about 2 s.

## Test protocol

1. Record a separate enrollment clip of my voice. Do not reuse it as test audio.
2. Each person reads a different known script alone, on each microphone.
3. Both people read their scripts at the same time, on each microphone.
4. Mix the solo recordings offline at several overlap amounts and loudness differences.
5. Run every combination on the same audio and score it against the scripts.

Live recordings decide the result. Offline mixes help explain it, since they miss some real room effects.

Get the other speaker's consent before recording. Recordings and voiceprints stay on this Mac and out of Git.

## Run

Nothing to run yet.

## Findings

None yet.
