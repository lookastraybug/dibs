# DiCoW in Swift

Tested 2026-12-14 on the MacBook M5. `directions/native-port/compare.py` gives both versions the same clips and the same speaker labels.

| Clips | Same text | Own WER, Python | Own WER, Swift | Leak, Python | Leak, Swift |
| --- | --- | --- | --- | --- | --- |
| Recordings and mixes | 12 of 13 | 4.9% | 4.9% | 0.8% | 0.8% |
| Real takes | 5 of 5 | | | | |
| Public, me alone | 20 of 20 | 2.5% | 2.5% | 0.3% | 0.3% |
| Public, overlap 0 dB | 19 of 20 | 9.1% | 9.1% | 0.6% | 0.6% |
| Public, overlap -10 dB | 20 of 20 | 2.9% | 2.9% | 0.4% | 0.4% |

The two clips that differ each have one different word: "traps" became "drafts" (both wrong), and "paint" became "white".

In the app:

| | Python | Swift |
| --- | --- | --- |
| Loading | 4.7 s at best, 13 to 26 s at low priority | 4.7 s the first time, then 0.6 s |
| Memory while open | 2.9 GB | 1.9 GB, up to 2.5 GB while working |
| Wait, the 5 real takes | 0.5 to 0.9 s | 0.5 to 0.8 s |
| Wait, `both`, 62 s | 2.2 s | 2.1 s |

- Loading was not timed side by side. The slow Python times are from background tests, the Swift ones are one run each.
- The app no longer starts a second program, so the speech engine cannot stop on its own.
- Not tried on other Macs, or on macOS older than 27.

## Size

On disk, in GB:

| Part | Now | DiCoW in 8 bits | DiCoW in 4 bits |
| --- | --- | --- | --- |
| DiCoW, writes the final text | 1.62 | 0.87 | 0.47 |
| Parakeet, text while talking and in voice setup | 0.48 | 0.48 | 0.48 |
| LS-EEND, who speaks when | 0.05 | 0.05 | 0.05 |
| Voiceprint and speech detection | 0.01 | 0.01 | 0.01 |
| The app itself | 0.04 | 0.04 | 0.04 |
| **Total** | **2.2** | **1.5** | **1.1** |

Only the files the app uses, not compressed. The app does not contain the models yet, it reads them from `models/`.

The same 78 clips:

| | 16 bits (now) | 8 bits | 4 bits |
| --- | --- | --- | --- |
| Same text as Python | 76 | 74 | 49 |
| Own WER, recordings and mixes | 4.9% | 4.7% | 5.3% |
| Own WER, public alone / 0 dB / -10 dB | 2.5 / 9.1 / 2.9% | 2.5 / 9.1 / 2.9% | 2.4 / 10.1 / 3.0% |
| Leak, recordings and mixes | 0.8% | 0.8% | 0.9% |
| Leak, public alone / 0 dB / -10 dB | 0.3 / 0.6 / 0.4% | 0.3 / 0.6 / 0.4% | 0.4 / 0.8 / 0.4% |
| Real takes with the same text | 5 of 5 | 5 of 5 | 2 of 5 |
| Time for all clips | 54 s | 43 s | 38 s |
| GPU memory at most | 2.3 GB | 1.6 GB | 1.2 GB |

8 bits looks like the one to ship. The app still uses 16 bits. `dicow-native shrink 8 models/dicow-mlx models/dicow-mlx-8bit` makes the small one.
