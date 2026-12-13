# Direction G: personal VAD

## First try, 2026-12-14

A small model that marks each 10 ms as silence, me, or someone else. Trained for 20 minutes on 19 LibriSpeech voices (code at commit `e27b87b`). Parakeet transcribes only the parts marked as me.

| Clip | Parakeet only, own WER | G, own WER | G, leak |
| --- | --- | --- | --- |
| `me_solo` | 6.7% | 60.0% | 0.7% |
| `other_solo` | | | 62.2% |
| `both` | 23.3% | 20.7% | 0.7% |
| Simulated seat, 0 dB | 48.7% | 46.0% | 11.9% |

- **Not usable.** It drops most of my words when I am alone and lets most of the other person through.
- **It mostly ignores the voiceprint.** On `me_enroll` it marked about 1% of the speech as me. The voiceprint itself separates us well: 0.83 for me, 0.34 for the other person.
- **Likely cause: too few training voices.** The new version trains on more voices at three speeds, with simulated rooms, and makes the voiceprint harder to ignore. It is not trained yet.
