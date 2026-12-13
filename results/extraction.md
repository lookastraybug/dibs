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

- **This is the first direction that recovers my words under the other voice.** Errors on `both` drop from 23.3% to 8.7% with the whole clip, or about 11 to 13% in steps with past audio.
- **The gate is still needed.** When I am silent, the extractor lets the other person through (70 to 84% of their words in `other_solo`). The gate removes all of it.
- **Best live setting so far: 1 s steps, 3 s of past and 0.25 s ahead.** It took about 0.4 s of GPU time per second of audio in PyTorch, with other work running. Half-second steps took 0.65 to 1.15, too slow to be live. Core ML is not tried.
- **Small differences are noise.** One word is 0.7 points.
- **The filter adds a few errors to clean speech** without the gate (10.7% against 6.7%), so running it only during overlap may be better.

```sh
cd bench && uv venv --python 3.12 .venv && uv pip install --python .venv/bin/python -r requirements.txt && cd ..
git clone --branch wesep_2024 --single-branch https://github.com/wenet-e2e/wesep.git bench/vendor/wesep
bench/.venv/bin/python directions/extraction/wesep_bsrnn.py --device mps --hop 1 --history 3 --ahead 0.25
```

The checkpoint (262 MB download) comes from [WeNet's ModelScope page](https://www.modelscope.cn/datasets/wenet/wesep_pretrained_models) and is listed there as Apache 2.0. Extract it into `models/wesep/`. It was trained on VoxCeleb, whose audio comes from YouTube, so check that before shipping it in an app.
