# Direction A: voiceprint gate

One take of each clip, one mic, one pair of voices. Use these to compare directions, not to predict other rooms or people.

## Two real voices, 2026-12-13

`both` is the real overlap recording. Run with `./scripts/real-check.sh`.

| Clip | Own WER, no gate | Leak, no gate | Own WER, gate 0.5 | Leak, gate 0.5 |
| --- | --- | --- | --- | --- |
| Me alone | 6.7% | 0.7% | 7.3% | 0.7% |
| Other person alone | | 91.6% | | 0% |
| `both`, real overlap | 23.3% | 0% | 23.3% | 0% |

- **The gate did nothing useful on `both`.** It dropped one chunk with no words in it. Parakeet typed none of the other person's words even without the gate, but it lost 16 points of my accuracy, mostly missing phrases.
- **Voice match:** me 0.483 to 0.839 over 19 chunks, other person 0.180 to 0.363 over 17. Any threshold from 0.37 to 0.48 separates these two clips perfectly. I kept 0.5, which costs one word but leaks less in loud mixes.
- **`both` may be an easy case.** The MacBook was near me and the other person was in their own seat, farther away.

Offline mixes of `me_solo` and `other_solo`, gate at 0.5. These are a stress test, not a realistic room: the MacBook was handed to the other person for `other_solo`, so their voice is close and clear. Run with `./scripts/mix-sweep.sh`. Overlap is the share of my clip they talk over, and level is their loudness compared with mine.

| Overlap | Level | Own WER, no gate | Leak, no gate | Own WER, gate | Leak, gate |
| --- | --- | --- | --- | --- | --- |
| None, one after the other | -10 to 5 dB | 106.7 to 108.7% | 96.5 to 97.2% | 7.3% | 0.7% |
| 25% | -5 dB | 86.7% | 74.1% | 18.0% | 0.7% |
| 25% | 5 dB | 87.3% | 74.1% | 24.0% | 4.2% |
| 50% | -5 dB | 75.3% | 55.2% | 30.7% | 9.1% |
| 50% | 5 dB | 86.0% | 67.1% | 50.7% | 5.6% |
| 100% | -10 dB | 34.7% | 2.1% | 34.7% | 2.1% |
| 100% | -5 dB | 50.7% | 7.0% | 51.3% | 2.8% |
| 100% | 0 dB | 57.3% | 16.1% | 57.3% | 11.2% |
| 100% | 5 dB | 89.3% | 42.7% | 93.3% | 9.1% |

The gate solves taking turns for these two voices. It does not recover my words during overlap.

## Public voices, by enrollment length, 2026-12-14

Pairs 20 to 29 from LibriSpeech test-clean, the same as the extraction test. The other voice is in a simulated seat. Gate at 0.5.

| Clip | Parakeet only | 10 s | 30 s | 60 s |
| --- | --- | --- | --- | --- |
| Me alone | 9.9%, leak 2.2% | 9.7%, 2.2% | 9.7%, 2.2% | 9.9%, 2.2% |
| Other person alone | leak 90.7% | leak 0% | leak 0% | leak 0% |
| Overlap, -10 dB | 18.1%, 2.8% | 18.1%, 2.8% | 18.1%, 2.8% | 18.1%, 2.8% |
| Overlap, 0 dB | 50.8%, 9.7% | 55.7%, 7.9% | 51.0%, 9.7% | 51.8%, 9.5% |

10 s is enough when people take turns. At equal loudness it costs a few more words than 30 s. The gate still does not help in overlap.

## Solo baseline, 2026-12-13

Direction A on my real voice: `me_enroll` (32 s) and `me_solo` (67 s, script A). One take, one mic, nobody else talking. Run with `./scripts/real-check.sh`.

| | No gate | Gate at 0.5 |
| --- | --- | --- |
| Own WER | 6.7% (10/150) | 7.3% (11/150) |
| Chunks kept | 19 of 19 | 18 of 19 |

- **Match:** 0.673 to 0.839 for chunks of 1.48 s or longer. The one shorter chunk, 0.97 s, scored 0.483 and was dropped, which lost the word "Then".
- **Errors:** 5 of the 10 are spelling or contractions: "harbour", "theatre", "neighbour" and "I'll" for "I will", which counts twice. Of the other 5, 4 are extra words ("build", "the damaged", "light"), 3 of them next to chunk cuts, and 1 is "gulf" for "gulls".
- **Speed:** 28 to 40 ms per chunk for the voice check and 33 to 43 ms to transcribe, with the gate on. The whole clip took 1.31 s, a real-time factor of 0.020. Peak memory was 190 MB. Delay after I stop speaking is not measured yet.
- **Leak:** the scorer reports 1 of 143 words with nobody else speaking. That is a shared common word, so it is the noise floor.
- **Short chunks:** the 0.5 threshold came from synthetic voices and is too strict for chunks under about 1 s. Do not retune it until there is a second real voice.

## Enrollment check, 2026-12-13

One take, one mic. Voiceprint from the first 10 s of `me_enroll`, matched against the last 22 s. This only checks that enrollment works on my voice. There is no script for this clip, so no WER.

| Audio | Chunks | Match |
| --- | --- | --- |
| Me, chunks of 1.7 s or longer | 6 | 0.647 to 0.822 |
| Me, one 0.7 s chunk, possibly not speech | 1 | 0.323 |
| Daniel, a synthetic voice | 14 | -0.086 to 0.188 |

- The 0.5 threshold separates all but the 0.7 s chunk. A real second person will be a harder test than Daniel.
- Each chunk took 27 to 38 ms for the voice check and 33 to 45 ms to transcribe. Real-time factor was 0.023.
- The recording is quiet, at about -40 dBFS during speech.

## Synthetic check, 2026-12-13

Direction A on computer-generated voices mixed digitally: Samantha as me, Daniel as the other speaker. Apple M5, Parakeet 0.6B v3, chunks up to 5 s. This shows that the pipeline runs and where it breaks. It does not predict results with real people in a room.

The 0.5 threshold was picked from these same two voices, between Samantha's lowest solo match (0.867) and Daniel's highest (0.146).

| Clip | Own WER, no gate | Leak, no gate | Own WER, gate | Leak, gate |
| --- | --- | --- | --- | --- |
| Me alone | 6.5% | 0% | 6.5% | 0% |
| Taking turns | 106.5% | 94.2% | 21.5% | 11.6% |
| Other speaker over my last half, 5 dB quieter | 69.9% | 54.7% | 18.3% | 0% |
| Other speaker over all of me, 5 dB quieter | 50.5% | 17.4% | 45.2% | 0% |
| Other speaker over all of me, 5 dB louder | 96.8% | 69.8% | 100% | 0% |

- **Full overlap:** the gate stops the leak but does not recover my lost words. When the other voice is louder, it drops everything.
- **Taking turns:** the leak came from one chunk that held the end of my speech and the start of theirs. Chunks need to split when the speaker changes.
- **Similar voices:** Karen matched Samantha at 0.50 to 0.59, so 7 of 8 chunks passed. Moira, Tessa and Kathy were all dropped, at 0.34 or lower.
- **Speed:** each chunk took about 30 to 50 ms for the voice check and usually 35 to 75 ms to transcribe. Delay after I stop speaking is not measured yet.
- **Scoring:** some solo errors are formatting, such as "$4,000" for "four thousand dollars" and "harbour" for "harbor".
- **Enrollment:** FluidAudio's voiceprint uses at most 10 s of audio at a time, so longer enrollment clips are cut.
