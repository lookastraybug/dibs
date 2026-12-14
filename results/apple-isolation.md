# Apple's voice isolation

Does macOS Voice Isolation already make this app redundant? Tested 2026-12-14 with Apple's built-in Sound Isolation effect on existing recordings, using [isolate.swift](../directions/apple-isolation/isolate.swift). It may not behave the same as the Voice Isolation mode macOS offers for the microphone. I tried that one myself on the same day, and it does not work well for this either.

The effect has two settings, "high quality voice" and "voice". The text comes from Parakeet with no speaker lock, except in the last two rows.

| Setup | `both`, own WER | `both`, leak | `other_solo`, leak | Real session, own WER | Real session, their words |
| --- | --- | --- | --- | --- | --- |
| Parakeet alone | 24.0% | 0% | 91.6% | 51 of 151, 34% | 7 of 91 |
| Isolation, high quality voice | 22.0% | 2.1% | 95.8% | 41 of 151, 27% | 3 of 91 |
| Isolation, voice | 20.0% | 0% | 88.8% | 45 of 151, 30% | 1 of 91 |
| **Speaker lock (DiCoW)** | 4.0% | 0% | 0% | 12 of 151, 8% | 0 of 91 |
| Isolation, voice, then speaker lock | 2.7% | 0% | 0% | 41 of 151, 27% | 1 of 91 |

- **It does not know who I am.** When only the other person speaks, close to the MacBook, nearly all of their words still get typed.
- **It does quiet a voice further away.** In the real session fewer of their words got through, but many of mine were still wrong.
- **It should not go in front of the speaker lock.** It helped `both` slightly, but made the real session much worse.
- The real session is scored against my best reading of the words, and a draft of theirs. `other_solo` was recorded with the MacBook handed to them, so it is a hard case. Parakeet's scores move by a few points with small changes in how the audio is converted.
