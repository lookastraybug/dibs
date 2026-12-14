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

Only the files the app uses, not compressed. The app itself is 0.04 GB and downloads the models on first launch.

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

The app uses 8 bits by default, and Settings can switch to 16. The app makes the small one itself. `dicow-native shrink 8 models/dicow-mlx models/dicow-mlx-8bit` does the same by hand.

## First launch

With nothing there, the test copy downloaded everything from the public pages and was ready after 7.5 minutes on this connection. That is 4.1 GB: 3.57 for DiCoW and about 0.54 for the rest. Converting DiCoW took about 2 s after that. The result is the same, number for number, as the one made with Python. Cancelling and starting again worked. Losing the connection halfway was not tried.

DiCoW is published in 32 bits only, so the download is larger than what stays on disk. A smaller download needs our own converted files online: 1.62 GB in 16 bits or 0.87 GB in 8 bits. 8 bits without our own files is possible too, by shrinking on the Mac after the same 3.57 GB download.

## DiCoW alone, without Parakeet

Would save 0.48 GB of the download. `-onlyDiCoW YES` switches to it, and it is off. Live text was compared with arya's new voice setup. On its own it made up text when two people talked, so it now also gets a rough guess of who is speaking.

| | Parakeet (now) | DiCoW |
| --- | --- | --- |
| Working out one update of the live text, middle value | 0.11 s | 0.33 to 0.43 s |
| Longest | 0.31 s | 2.3 s |
| Live text on `both`, own words wrong | 32.0% | 28.7% |
| Live text on `both`, their words shown | 0 of 143 | 3 of 143 |
| Wait for the final text, 5 real takes | 0.4 to 0.8 s | 0.4 to 1.1 s |
| Voice setup, 5 recordings | 5 of 5 done | 5 of 5 done |
| Memory while working | 2.0 GB | 2.3 GB |

- Live text reads better with DiCoW on takes 2 and 5, and worse on take 4, where it made up a sentence. The final text was the same with both on all 5 takes.
- The speed and memory are from one run each. Memory was measured before DiCoW got the speaker guess.
- The voice setup recordings are arya's own setup, three computer voices with the text, and one with other words.
- It keeps the GPU busy while I talk, which Parakeet does not. Battery use was not measured.

## 8 bits, made on the Mac

After the same download, on the MacBook M5 while charging. Three runs each, with files that were not in memory yet.

| Step | Time |
| --- | --- |
| Turning the 3.57 GB download into 1.62 GB | 0.9 to 1.1 s |
| Making the 0.87 GB version from that | 0.3 s |

| | 16 bits | 8 bits |
| --- | --- | --- |
| Loading DiCoW, first time | 0.64 to 0.66 s | 0.44 to 0.46 s |
| Loading DiCoW again | 0.38 to 0.41 s | 0.34 to 0.38 s |
| Memory of the whole app, while open | 1.9 GB | 1.2 GB |
| At most | 2.4 GB | 1.7 GB |
| Wait on takes 1, 2 and 5 | 0.61, 0.79, 0.72 s | 0.54, 0.73, 0.62 s |

Loading all the models in the app took 0.8 s with both. Memory and waits are one run each. After `both`, 62 s long, the wait with 8 bits was 1.6 to 1.8 s in three runs.

## First launch with our own 8-bit file

In the test copy, from an empty folder, without a Hugging Face login. One run each, on the same day and connection.

| DiCoW from | Download | Time to ready |
| --- | --- | --- |
| [Our 8-bit page](https://huggingface.co/aryabhushan/dibs-dicow-8bit) | 1.4 GB | 4 min 52 s |
| The original, when ours does not answer | 4.1 GB | 7 min 17 s |

The time depends mostly on the connection, which was much slower at the start of the first run. The file that arrived is the same, byte for byte, as the one tested above. The second run was done while our page was still private, so it answered "not allowed". Losing the connection halfway is still not tested.
Choosing Full precision in an app that only had the small one downloaded the original and switched to it, about 8 minutes in all. Switching back worked too.
