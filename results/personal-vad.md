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
- **Likely cause: too few training voices.** The new version trains on more voices at three speeds, with simulated rooms, and makes the voiceprint harder to ignore. See the second try.

## Second try, 2026-12-14

57 LibriSpeech voices at three speeds, simulated rooms, and every mix learned twice, once with each person as me. 25 minutes of training. 269,000 parameters, and it takes about 0.1% of the audio length to run.

| Clip | Parakeet only, own WER | G, own WER | G, leak |
| --- | --- | --- | --- |
| `me_solo` | 6.7% | 96.7% | 0% |
| `other_solo` | | | 2.1% |
| `both` | 23.3% | 21.3% | 0.7% |
| Simulated seat, 0 dB | 48.7% | 48.7% | 12.6% |

Public pairs 30 to 39, 10 s of enrollment. These people were not used in training or to pick the best version. Parakeet alone was not run on exactly these pairs.

| Clip | G, own WER | G, leak |
| --- | --- | --- |
| Me alone | 46.7% | 0.8% |
| Other person alone | | 31.0% |
| Overlap, -10 dB | 28.9% | 1.2% |
| Overlap, 0 dB | 52.7% | 7.7% |

- **Still not usable.** It loses nearly all my words when I am alone, and nearly half of them on clean public voices. The score on `both` is close to Parakeet alone because it marks 92% of that clip as me.
- **It now uses the voiceprint, on audio like its training audio.** In one public clip it marked 77% as the right person, and 4% when given my voiceprint instead.
- **It does not carry over to my MacBook recordings.** It marks 94 to 98% of `me_solo` as someone else. Volume, added noise and cutting low rumble did not fix that. Likely cause: training used only clean audiobook speech and clean enrollment.
- **On voices it has not heard,** it gets 75% of my frames and 68% of the other person's right. Both levelled off about 15 minutes into training, so longer training on the same voices is unlikely to fix it.
- **If tried again:** many more voices, and training audio and enrollment with real microphone colour, room echo and noise. E already does this job with ready models, so G is only worth it as a cheap trigger.
