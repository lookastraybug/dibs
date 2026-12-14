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

**The first live take with the other person talking was perfect.** I read `short-a` for 19 s while they talked. 0% of my words were wrong, none of theirs were typed, and the text came 0.9 s after I stopped. The typed text was exactly the 43 words of the script with nothing added, so this holds whatever they were saying. One take in one room, so it is early.

I enrolled alone. The other person was talking during all three takes. I read the script in take 1, and we both spoke freely in takes 2 and 3.

| Take | Length | Own WER | Leak | Wait | Match, linked speaker | Match, other labelled speakers |
| --- | --- | --- | --- | --- | --- | --- |
| 1, `short-a`, other person talking | 19 s | 0% | 0% | 0.9 s | 0.81, typed | 0.52 and one too short to check, not typed |
| 2, free speech, other person talking | 10 s | Not scored | Not scored | 0.7 s | 0.68, typed | 0.67, not typed |
| 3, free speech, other person talking | 9 s | Not scored | Not scored | 0.8 s | 0.62, typed | 0.72, typed, and one too short to check, not typed |

Takes 2 and 3 did not follow the script, so their scores meant nothing. `--check` no longer scores takes like that.

- **Take 1 labelled two speakers besides me and left both out.** The log does not show which was the other person. The 0.52 match is close to the limits (0.5 if linked, 0.6 if not). Their old solo recording matches this new enrollment at only 0.18, so that label may hold some of my voice too. The audio was not kept, so this cannot be checked.
- **Take 3 was clean.** I confirmed the words were mine. It typed one whole sentence, almost word for word from a message I had just been sent, and nothing else. Both typed speakers (0.62 and 0.72) cover that same sentence, so my voice was split in two and still typed. The speaker left out seems to be the other person: told to follow them, DiCoW hears faint words like "we are just preparing the". On public voices a single person was split in 1 of 158 clips.
- **Take 2 probably leaked.** I think some of their words came through, but do not remember which. The typed speaker matched me at 0.68 and the one left out at 0.67, so the labels may have mixed our voices. Its audio was not kept, so the cause is unknown.
- **So far with both of us talking:** 2 clean takes, 1 probable leak. The leak was in free speech.
- **Nothing was learned,** because learning waits for a dictation with only one labelled speaker.
- **On hold: accepting every speaker that matches 0.6 or more.** It would help when my voice is split, and changes nothing on the 79 public people. But a match of 0.52 with someone else talking leaves little room. It needs kept audio from a session with both of us first.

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
