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

## First microphone session, 2026-12-14

Three takes with `--check` and the MacBook's own setup. Only the first followed the script. The other two were free speech, so their scores meant nothing, and `--check` no longer scores takes like that.

| Take | Length | Own WER | Leak | Wait | Match, linked speaker | Match, other labelled speakers |
| --- | --- | --- | --- | --- | --- | --- |
| 1, `short-a` | 19 s | 0% | 0% | 0.9 s | 0.81, typed | 0.52 and one too short to check, not typed |
| 2, free speech | 10 s | Not scored | Not scored | 0.7 s | 0.68, typed | 0.67, not typed |
| 3, free speech | 9 s | Not scored | Not scored | 0.8 s | 0.62, typed | 0.72, typed, and one too short to check, not typed |

- **The labeller probably split my voice into several speakers.** Take 3 is the only one with audio left. It matches my voice all the way through (0.55 to 0.75 in 2 s windows), and Parakeet hears only my sentence in it. On public voices this happened in 1 of 158 clips with one person.
- **Take 2 probably lost some of my words.** Its second speaker matched 0.67, which is far above the other person's highest so far (0.41), but only the best unlinked match is accepted. The text also reads garbled. Its audio was not kept, so this is not confirmed.
- **Nothing was learned,** because learning waits for a dictation with only one labelled speaker.
- **Possible fix, not applied:** accept every speaker that matches 0.6 or more. On the 79 public people it changes neither misses nor wrong picks.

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
