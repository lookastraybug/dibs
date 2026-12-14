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
- The model is 1.6 GB on disk. A smaller version (8 or 4 bits) is not tried.
- Not tried on other Macs, or on macOS older than 27.
