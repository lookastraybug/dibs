# Direction B: streaming speaker labels

One take of each clip, one mic, one pair of voices. Use these to compare directions, not to predict other rooms or people.

The mixes are a stress test: `other_solo` was recorded with the MacBook close to the other person.

## LS-EEND through FluidAudio, 2026-12-13

LS-EEND hears `me_enroll` first and names that speaker "me". The clip then streams in 100 ms steps, and Parakeet transcribes only the parts labelled as me. Three published variants, named after the datasets they were tuned on. My parts are padded by 0.15 s, gaps under 0.4 s are joined, and pieces under 0.5 s are dropped. These numbers were not tuned.

| Clip | DIHARD III, own WER | Leak | AMI, own WER | Leak | CALLHOME, own WER | Leak |
| --- | --- | --- | --- | --- | --- | --- |
| `me_solo` | 6.7% | 0.7% | 10.0% | 0.7% | 19.3% | 1.4% |
| `other_solo` | | 5.6% | | 0% | | 2.1% |
| `both` | 17.3% | 0.7% | 19.3% | 0.7% | 21.3% | 0% |
| Taking turns, -5 dB | 14.0% | 4.2% | 16.7% | 2.1% | 41.3% | 19.6% |
| 50% overlap, -5 dB | 26.7% | 1.4% | 34.7% | 2.8% | 30.7% | 2.8% |
| 50% overlap, 5 dB | 48.0% | 25.2% | 54.7% | 21.0% | 55.3% | 22.4% |
| 100% overlap, -5 dB | 26.0% | 3.5% | 33.3% | 4.2% | 30.0% | 0.7% |
| 100% overlap, 5 dB | 74.0% | 23.8% | 70.0% | 24.5% | 74.0% | 32.9% |

- DIHARD III is the best variant on most clips. On `both` it beats the voiceprint gate (17.3% against 23.3%), probably because it cuts the audio where I start and stop.
- It is worse than the gate when we take turns (14.0% and 4.2% leak, against 7.3% and 0.7%).
- It cannot recover words hidden under the other voice, so loud overlap still fails.
- Tracking and transcription together took 5 to 10% of the audio length, measured while another model was using the GPU. The full delay is not measured.

```sh
.build/release/lockbench track recordings/me_enroll.m4a recordings/both.m4a dih3 output.txt
```

The model (MIT) downloads to `models/` on first use, about 45 MB per variant.
