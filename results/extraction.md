# Direction C: extract my voice, then transcribe

One take of each clip, one mic, one pair of voices. Use these to compare directions, not to predict other rooms or people. The mixes are a stress test: `other_solo` was recorded with the MacBook close to the other person. `both` is the only realistic overlap clip.

## WeSep BSRNN + ECAPA, 2026-12-13

WeSep's 2024 English checkpoint, trained on VoxCeleb 1. It takes `me_enroll` and returns only my voice. Parakeet then transcribes it, with or without the voiceprint gate at 0.5.

### Whole clip at once

The model sees the full recording, including the future, so this is a best case and not live.

| Clip | Parakeet only, own WER | C, own WER | C, leak | C + gate, own WER | C + gate, leak |
| --- | --- | --- | --- | --- | --- |
| `me_solo` | 6.7% | 10.7% | 1.4% | 7.3% | 0.7% |
| `other_solo` | | | 83.9% | | 0% |
| `both` | 23.3% | 9.3% | 0.7% | 8.7% | 0.7% |
| Taking turns, -5 dB | 106.7% | 10.7% | 1.4% | 7.3% | 0.7% |
| 50% overlap, -5 dB | 75.3% | 10.7% | 0.7% | 8.0% | 0.7% |
| 50% overlap, 5 dB | 86.0% | 9.3% | 0.7% | 10.0% | 0.7% |
| 100% overlap, -10 dB | 34.7% | 6.7% | 0.7% | 7.3% | 0.7% |
| 100% overlap, -5 dB | 50.7% | 6.7% | 0.7% | 7.3% | 0.7% |
| 100% overlap, 0 dB | 57.3% | 7.3% | 1.4% | 8.0% | 1.4% |
| 100% overlap, 5 dB | 89.3% | 8.0% | 1.4% | 8.7% | 1.4% |

### Simulated seat

`other_solo` with simulated room echo from 1.5 m, talking over all of me. In `both`, I estimate the other person was 9 to 12 dB quieter than me at the MacBook (`bench/partner_level.py`). At that level Parakeet alone scores 20.7 to 22.0%, close to the 23.3% on the real `both`, so the simulation looks fair.

| Level | Parakeet only | A, gate | B, LS-EEND | C + gate, 1 s steps | C + gate, 2 s steps |
| --- | --- | --- | --- | --- | --- |
| -12 dB | 20.7% | 20.7% | 11.3% | 10.7% | 7.3% |
| -9 dB | 22.0% | 22.0% | 9.3% | 7.3% | 6.0% |
| -6 dB | 26.7% | 26.7% | 16.0% | 6.7% | 7.3% |
| -3 dB | 42.0% | 42.0% | 25.3% | 7.3% | 11.3% |
| 0 dB | 48.7% | 46.7% | 32.0% | 10.0% | 12.0% |

Own WER. Leak with C + gate stayed at or under 1.4%.

### In steps, the way live audio arrives

All with the gate at 0.5. "Past" is audio shown again at each step, and "ahead" is audio the filter waits for.

| Step, past, ahead | `both`, own WER | `both`, leak | Worst mix, own WER | Worst mix, leak |
| --- | --- | --- | --- | --- |
| 5 s, 0, 0 | 12.0% | 0% | 12.0% | 1.4% |
| 2 s, 0, 0 | 16.0% | 0% | 17.3% | 0.7% |
| 1 s, 0, 0 | 12.0% | 0.7% | 40.0% | 3.5% |
| 1 s, 3 s, 0 | 12.7% | 4.2% | 14.7% | 1.4% |
| 1 s, 3 s, 0.25 s | 12.0% | 2.1% | 10.7% | 0.7% |
| 0.5 s, 3.5 s, 0.25 s | 11.3% | 4.2% | 8.7% | 1.4% |
| 2 s, 4 s, 0.25 s | 9.3% | 0.7% | 11.3% | 3.5% |

- **This is the first direction that recovers my words under the other voice.** Errors on `both` drop from 23.3% to 8.7% with the whole clip, or about 11 to 13% in steps with past audio.
- **The gate is still needed.** When I am silent, the extractor lets the other person through (70 to 84% of their words in `other_solo`). The gate removes all of it.
- **Best live setting so far: 2 s steps, 4 s of past and 0.25 s ahead,** at about 0.25 to 0.3 s of GPU time per second of audio. The last step can run as soon as I stop, so longer steps need not add delay at the end. 1 s steps took about 0.4 s of GPU time per second of audio in PyTorch, with other work running. Half-second steps took 0.65 to 1.15, too slow to be live. Core ML is not tried.
- **Small differences are noise.** One word is 0.7 points.
- **The filter adds a few errors to clean speech** without the gate (10.7% against 6.7%), so running it only during overlap may be better.

### Public voices, by enrollment length

Pairs 20 to 29 from LibriSpeech test-clean, with the other voice in a simulated seat. 1 s steps, 3 s past, 0.25 s ahead, then the gate at 0.5.

| Clip | 10 s, own WER | Leak | 30 s, own WER | Leak | 60 s, own WER | Leak |
| --- | --- | --- | --- | --- | --- | --- |
| Me alone | 9.9% | 2.2% | 9.3% | 2.0% | 9.9% | 2.2% |
| Other person alone | | 0% | | 0% | | 0% |
| Overlap, -10 dB | 11.0% | 3.0% | 11.5% | 2.4% | 11.0% | 2.2% |
| Overlap, 0 dB | 14.3% | 2.0% | 16.2% | 4.4% | 15.6% | 4.0% |

10 s of enrollment does as well as 60 s. Leak with me alone is the noise floor: words both texts share.

```sh
cd bench && uv venv --python 3.12 .venv && uv pip install --python .venv/bin/python -r requirements.txt && cd ..
git clone --branch wesep_2024 --single-branch https://github.com/wenet-e2e/wesep.git bench/vendor/wesep
bench/.venv/bin/python directions/extraction/wesep_bsrnn.py --device mps --hop 1 --history 3 --ahead 0.25
```

The checkpoint (262 MB download) comes from [WeNet's ModelScope page](https://www.modelscope.cn/datasets/wenet/wesep_pretrained_models) and is listed there as Apache 2.0. Extract it into `models/wesep/`. It was trained on VoxCeleb, whose audio comes from YouTube, so check that before shipping it in an app.
