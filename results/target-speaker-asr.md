# Direction E: speech model that follows one speaker

One take of each clip, one mic, one pair of voices. Use these to compare directions, not to predict other rooms or people. `both` is the only realistic overlap recording.

## DiCoW v3.3, 2026-12-13

DiCoW is Whisper large-v3-turbo, trained to take frame-by-frame labels: silence, me, someone else, or both. The labels come from LS-EEND (direction B). The voiceprint (direction A, threshold 0.5) then decides which labelled speaker is me, so this is really A + B + E.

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

20 pairs from LibriSpeech test-clean, not me. The other voice is put in a simulated seat and talks the whole time. Totals over about 1,100 words.

| Clip | LS-EEND picks me, own WER | Leak | Voiceprint picks me, own WER | Leak |
| --- | --- | --- | --- | --- |
| Me alone | 11.7% | 0.2% | 4.0% | 0.2% |
| Overlap, -10 dB | 12.2% | 0.3% | 4.5% | 0.3% |
| Overlap, 0 dB | 13.5% | 1.4% | 18.1% | 4.8% |

- LS-EEND alone failed to recognise 2 of the 20 people, and nothing was typed for them. The voiceprint check fixes both.
- The check makes equally loud overlap worse, so how it picks the speaker still needs work.

```sh
bench/.venv/bin/python directions/target-speaker-asr/dicow_v3.py
bench/.venv/bin/python bench/public_pairs.py dicow
```

[Weights](https://huggingface.co/BUT-FIT/DiCoW_v3_3) are CC BY 4.0, 3.6 GB, downloaded with their model code into `models/dicow/`. The authors' own diarizer is non-commercial, so it is not used here.
