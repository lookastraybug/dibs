# Direction F: learn from everyday dictation

## Simulation, 2026-12-14

The voiceprint starts from 10 s of enrollment. It then adds a 5 s piece of speech to a running average whenever the match is high enough. There is no extra recording and no model training.

### Public voices

37 LibriSpeech people. Each hears 24 everyday pieces, half theirs and half from others, and half of those from one person they often sit with. Every person keeps one microphone colour, with a new spot in the room and new noise each time. Gate at 0.5, 12 test pieces of each kind per person.

| Learns when the match is above | I am rejected, 5 s pieces | Someone else is accepted, 5 s | I am rejected, 1.5 s | Someone else is accepted, 1.5 s | Wrong pieces learned |
| --- | --- | --- | --- | --- | --- |
| Never, enrollment only | 0.9% | 0.2% | 20.0% | 0% | |
| 0.5 | 0.2% | 0.7% | 8.1% | 0% | 2 of about 450 |
| 0.6 | 0.5% | 0.7% | 8.3% | 0% | 0 |
| 0.7 | 0.5% | 0.7% | 9.5% | 0% | 0 |

### My recordings

10 s of `me_enroll`, learning from the first half of `me_solo` and `other_solo`, tested on the second half.

| Voiceprint | My average match, 3 s | Their highest match, 3 s | I am rejected, 1.5 s |
| --- | --- | --- | --- |
| Enrollment only | 0.75 | 0.38 | 2 of 21 |
| After learning above 0.6 | 0.81 | 0.40 | 1 of 21 |

It learned 11 pieces, none from the other person. They were never accepted.

### Picking me in E

The 39 people from the picking test, with 60 s of their own clean speech instead of 10 s. This stands in for 50 s of learned speech. It is a best case, because nothing wrong was learned and LS-EEND got the longer clip too. Clips where most of me was missed / someone else was picked:

| Enrollment | Me alone | -10 dB | 0 dB | Other person alone |
| --- | --- | --- | --- | --- |
| 10 s | 1 / 0 | 4 / 2 | 2 / 0 | 0 |
| 60 s | 1 / 0 | 2 / 1 | 1 / 0 | 0 |

- **Worth adding on top of E.** It more than halves the short phrases that get dropped, with no extra effort from me. Longer pieces already worked.
- **0.6 is a good starting limit.** It learned nothing from other people here and works about as well as 0.5.
- **The gain in E is a few clips,** 7 misses down to 4 and 2 wrong picks down to 1, so it needs a larger check. Earlier, 60 s did not beat 10 s for DiCoW's word errors.
- **Not tested:** overlap pieces, a similar voice such as a sibling, or slow drift over weeks. The app should keep the original enrollment so it can reset.

```sh
bench/.venv/bin/python directions/passive-personalization/simulate.py 1.5 bench/data/train-00.parquet bench/data/train-03.parquet
bench/.venv/bin/python directions/passive-personalization/mine.py
```
