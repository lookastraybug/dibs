# Direction E: speech model that follows one speaker

One take of each clip, one mic, one pair of voices. Use these to compare directions, not to predict other rooms or people. `both` is the only realistic overlap recording.

## DiCoW v3.3, 2026-12-13

DiCoW is Whisper large-v3-turbo, trained to take frame-by-frame labels: silence, me, someone else, or both. The labels come from LS-EEND (direction B). The voiceprint (direction A) then helps decide which labelled speaker is me, so this is really A + B + E.

| Clip | Parakeet only, own WER | DiCoW, own WER | DiCoW, leak |
| --- | --- | --- | --- |
| `me_solo` | 6.7% | 3.3% | 0.7% |
| `other_solo` | | | 0% |
| `both` | 23.3% | 4.0% | 0% |
| Simulated seat, -12 dB | 20.7% | 3.3% | 0.7% |
| Simulated seat, -9 dB | 22.0% | 3.3% | 0.7% |
| Simulated seat, -6 dB | 26.7% | 3.3% | 0.7% |
| Simulated seat, -3 dB | 42.0% | 5.3% | 0.7% |
| Simulated seat, 0 dB | 48.7% | 8.0% | 0.7% |
| Close-mic mix, taking turns | 106.7% | 3.3% | 0.7% |
| Close-mic mix, 100% overlap, 5 dB | 89.3% | 8.7% | 2.1% |

- **Best result so far on every overlap clip.** Part of the gap to Parakeet is spelling: DiCoW writes "harbor" where Parakeet writes "harbour".
- **The labels do the work.** With every frame marked as me, errors on `both` rose to 302%, because the model got stuck repeating itself, and `other_solo` leaked 96.5%.
- **Speed:** 3 to 6% of the audio length on the GPU in PyTorch, not counting the labels. This ran on whole clips after they ended. Live use is not tested.
- **Output is lowercase with no punctuation,** so an app would need to add it.

### Public voices

Pairs from LibriSpeech test-clean, not me. The other voice is put in a simulated seat and talks the whole time. 20 pairs is about 1,100 words.

First 20 pairs, used to choose the rule for picking me:

| Clip | Parakeet only | C, 1 s steps | E, LS-EEND picks me | E, any match over 0.5 | E, best match over 0.4 |
| --- | --- | --- | --- | --- | --- |
| Me alone | 9.8%, leak 1.2% | 10.4%, 1.5% | 11.7%, 0.2% | 4.0%, 0.2% | 4.0%, 0.2% |
| Other person alone | leak 88.1% | leak 67.4% | 0% | 0% | 0% |
| Overlap, -10 dB | 18.9%, 1.8% | 10.6%, 2.0% | 12.2%, 0.3% | 4.5%, 0.3% | 8.1%, 0.3% |
| Overlap, 0 dB | 45.4%, 11.3% | 20.0%, 3.2% | 13.5%, 1.4% | 18.1%, 4.8% | 10.1%, 0.6% |

LS-EEND alone missed 2 of the 20 people entirely. The last rule was used for the 20 new pairs below. It has since been replaced, see "Picking me".

20 new pairs, by enrollment length:

| Clip | 10 s, own WER | Leak | 30 s, own WER | Leak | 60 s, own WER | Leak |
| --- | --- | --- | --- | --- | --- | --- |
| Me alone | 2.5% | 0.3% | 2.5% | 0.3% | 2.5% | 0.3% |
| Other person alone | | 4.9% | | 4.9% | | 4.9% |
| Overlap, -10 dB | 2.9% | 0.4% | 2.9% | 0.3% | 8.7% | 0.2% |
| Overlap, 0 dB | 4.3% | 0.6% | 6.9% | 0.7% | 6.1% | 0.6% |

- **10 s of enrollment is enough here.** Longer clips did not help. The worse longer results come from one person each: at -10 dB pair 32 lost every word with 60 s, and at 0 dB pair 36 lost a third of them with 30 or 60 s.
- **Failures are all or nothing.** The 4.9% leak is one pair out of 20 where the other person was taken for me and nearly all their words were typed. The other 19 leaked nothing. Choosing the right person is now the main risk, not the transcription.
- LibriSpeech is clean read speech, and DiCoW was trained on other parts of LibriSpeech, so real rooms will be harder.

### Picking me, 2026-12-14

Labels only, no transcription, 10 s of enrollment, 79 LibriSpeech people with 4 clips each. Each cell is clips where most of me was missed / clips where someone else was picked. `bench/picking.py` and `bench/picking_rules.py`.

| Rule | People | Me alone | -10 dB | 0 dB | Other person alone |
| --- | --- | --- | --- | --- | --- |
| Old: best match over 0.4 | First 40 | 0 / 0 | 1 / 1 | 2 / 2 | 1 |
| New: two clues | First 40 | 0 / 0 | 1 / 1 | 2 / 1 | 0 |
| Old: best match over 0.4 | Next 39 | 1 / 0 | 3 / 2 | 2 / 0 | 0 |
| New: two clues | Next 39 | 1 / 0 | 4 / 2 | 2 / 0 | 0 |

- **New rule:** the speaker LS-EEND links to my enrollment needs a match of 0.4. Anyone else must be the best match and reach 0.6. In total it picks someone else in 4 clips instead of 6, and misses me in 10 instead of 9. That is a small difference.
- **It fixes the pair that leaked 98%.** Pair 26 now leaks nothing. My own clips score as before: `me_solo` 3.3%, `both` 4.0%, `other_solo` leak 0%.
- **The limit for the linked speaker is now 0.5,** after the [live test](live.md). The table above uses 0.4.
- **0.4 was not chosen blind.** I first fixed 0.3 on the first 40 people. Then `other_solo` leaked 2.1%, because LS-EEND linked a few seconds of the other person to me at 0.36, so I raised it. The new rule still needs checking on new people.
- **LS-EEND hears no speaker in some enrollments.** It failed for at least one of the 39 people, which used to stop the app with an error. Now the voiceprint decides alone.
- Whose label is whose in an overlap is worked out from timing, so a few of these counts may be off.

### Wait after I stop talking, 2026-12-14

On the first part of `both`, MacBook M5 on battery, nothing else running, models already loaded. `directions/target-speaker-asr/latency.py`.

| I spoke for | Labels, whole clip | Voice check | DiCoW | Wait if labels are made live | Wait if not |
| --- | --- | --- | --- | --- | --- |
| 3 s | 0.43 s | 0.04 s | 0.35 s | 0.4 s | 0.8 s |
| 10 s | 0.47 s | 0.10 s | 0.47 s | 0.6 s | 1.0 s |
| 30 s | 0.65 s | 0.07 s | 1.18 s | 1.2 s | 1.9 s |
| 60 s | 0.96 s | 0.07 s | 2.03 s | 2.1 s | 3.1 s |

- **Under the 2 s target for anything up to about 30 s,** even without live labels.
- LS-EEND is a live model, so labels should be ready when I stop. The waits are added up from the parts, not measured in a running app, and leave out the time to notice that I stopped.

```sh
bench/.venv/bin/python directions/target-speaker-asr/dicow_v3.py
bench/.venv/bin/python bench/public_pairs.py dicow 20 20 10 30 60
```

[Weights](https://huggingface.co/BUT-FIT/DiCoW_v3_3) are CC BY 4.0, 3.6 GB, downloaded with their model code into `models/dicow/`. The authors' own diarizer is non-commercial, so it is not used here.
