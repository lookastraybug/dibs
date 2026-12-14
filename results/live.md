# Live version: E with F

## Recordings played at real speed, 2026-12-14

`live/live.py` with 10 s of enrollment. The clips go through the same steps as the microphone, but the microphone itself is not tested yet. "Wait" runs from the end of the clip to finished text, with models loaded.

| Clip | Length | Own WER | Leak | Wait |
| --- | --- | --- | --- | --- |
| `me_solo` | 67 s | 3.3% | 0.7% | 2.3 s |
| `both` | 62 s | 4.0% | 0% | 2.1 s |
| `other_solo` | 66 s | | 0% | 0.1 s, nothing typed |
| Start of `both` | 10 s | Not scored | Not scored | 0.6 s |
| Simulated seat, -9 dB | 67 s | 3.3% | 0.7% | 2.2 s |

- **The wait matches the earlier estimate.** DiCoW is almost all of it. Finishing the labels takes 0.03 s and the voice check under 0.1 s.
- **Labelling while I talk keeps up easily,** using about 5% of the time.
- A microphone stop adds 0.12 s, to catch the last word.

## Two problems it exposed

- **It first typed 97.2% of `other_solo`.** With 10 s of enrollment, LS-EEND linked the other person to me and they matched at 0.41, over the 0.4 limit. The linked speaker now needs 0.5. On the 79 public people that misses me in 2 more clips (12 of 237) and picks the same 4 wrong ones.
- **Learning from `both` made the other person match better,** 0.38 to 0.41. A quiet second voice can hide in pieces labelled as mine alone. It now learns only from dictations where nobody else is heard. After learning 10 pieces of `me_solo`, their match is 0.40, so there is still a gap to 0.5 but not a large one.

The 0.5 limit was set on these clips, so it needs real use to confirm it.

## Scoring a session without a script

`--review` works out what each of us said with other methods, then compares. On `both`, it estimated 7.9% of my words wrong and 0.6% leak. The true figures are 4.0% and 0%, so it reads too high and is only a guide.

## Towards an app

- The listening side is already native: `Sources/locklive` uses the microphone, LS-EEND and the voiceprint through Core ML.
- DiCoW is the only Python part. It is Whisper large-v3-turbo with small extra layers for the speaker labels, so the next step is converting it to MLX or Core ML and checking that the text matches.
- Still missing: punctuation and capitals, typing into other apps, and a shortcut key.
