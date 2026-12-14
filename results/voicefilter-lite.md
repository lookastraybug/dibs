# Direction D: small live filter

## First try, 2026-12-14

A 2.6 million parameter filter that turns down whatever is not me, 10 ms at a time, without looking ahead. Trained for 25 minutes on 182 LibriSpeech voices at three speeds. The training audio had simulated rooms, random microphone colour, bass-heavy noise and level changes. Every mix was learned twice, once with each person as me. Parakeet transcribes the filtered sound. Google's version filters the recognizer's own features instead.

| Clip | Parakeet only, own WER | D, own WER | D, leak |
| --- | --- | --- | --- |
| `me_solo` | 6.7% | 11.3% | 1.4% |
| `other_solo` | | | 95.8% |
| `both` | 23.3% | 22.7% | 0.7% |
| Simulated seat, -9 dB | 22.0% | 21.3% | 1.4% |
| Simulated seat, 0 dB | 48.7% | 49.3% | 11.2% |

Public pairs 30 to 39, 10 s of enrollment. These people were not used in training or to pick the best version.

| Clip | Parakeet only, own WER | Leak | D, own WER | Leak |
| --- | --- | --- | --- | --- |
| Me alone | 8.4% | 1.7% | 8.0% | 2.1% |
| Other person alone | | 89.2% | | 89.8% |
| Overlap, -10 dB | 18.4% | 1.7% | 17.5% | 2.3% |
| Overlap, 0 dB | 43.2% | 10.8% | 47.3% | 11.2% |

- **Not usable.** It changes almost nothing that matters, on my recordings or on public voices.
- **It does not choose a person.** It turns the sound down by 4 to 7 dB whichever voiceprint it gets, so it acts as a mild noise reducer.
- **The room effects helped with the mic problem.** My solo speech survives, where G lost almost all of it.
- **More time is unlikely to help this version.** Its error on new voices was lowest, 53% of doing nothing, after about 9 minutes, then stayed flat while the training error kept falling. I stopped after one run.
- This shows that our small version failed, not that the idea cannot work. C does the same job with a ready model.
