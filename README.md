<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="icon/in-app/DibsIcon-native-dark-128@2x.png">
    <img src="icon/in-app/DibsIcon-native-light-128@2x.png" width="128" height="128" alt="Dibs icon">
  </picture>
</p>

<h1 align="center">Dibs</h1>

<p align="center">Dictation for the Mac that types only your voice, even when someone talks over you.</p>

<p align="center">
  <a href="https://github.com/lookastraybug/dibs/releases/latest/download/Dibs.dmg"><b>Download for Mac</b></a> · <a href="https://dibs.straybug.com">dibs.straybug.com</a><br>
  <sub>macOS 26 or later · Apple silicon · Free and open source</sub>
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/readme/pill-dark.jpg">
    <img src="docs/readme/pill-light.jpg" width="700" alt="The Dibs pill showing Listening over a page of text">
  </picture>
</p>

Most dictation types whatever the microphone hears, so when someone near you is talking, their words end up in your text. Dibs learns your voice in about 20 seconds and types only the phrases that sound like you. When it is unsure, it drops your words rather than type theirs. Everything runs on your Mac.

## Get started

1. Download [Dibs.dmg](https://github.com/lookastraybug/dibs/releases/latest/download/Dibs.dmg), open it and drag Dibs to Applications.
2. Open Dibs. Setup asks for your shortcut, how you like to talk and how listening should look, while the speech models download (1.4 GB).
3. Read a short text out loud once, so Dibs knows your voice.
4. Allow the microphone, and Accessibility so Dibs can type. Then try it in the setup window.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/readme/voice-dark.jpg">
    <img src="docs/readme/voice-light.jpg" width="400" alt="Setup asking you to read a short text out loud">
  </picture>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/readme/try-dark.jpg">
    <img src="docs/readme/try-light.jpg" width="400" alt="Setup asking you to press Option Space and say something">
  </picture>
</p>

Dibs needs macOS 26 or later on Apple silicon, 1.4 GB of disk for the models, and about 1.2 GB of memory while it is open. So far it has been tested only on a MacBook with an M5 and macOS 27.

## Use it

Press ⌥ Space, talk, and press it again. Dibs types your words into the app in front. Everything else is in Settings, which also opens when you open Dibs again while its menu bar icon is hidden. New versions show up in the menu.

| Setting | Choices |
| --- | --- |
| Shortcut | ⌥ Space, fn, any key or combination, or a long press on the trackpad, in text fields or anywhere |
| Talk mode | Tap to toggle, or push to talk |
| Typing | As you speak, or when you finish |
| Listening indicator | Icon only, pill, or a glow around the screen |
| Theme | Native, Aqua Gel or Sky Glass |
| Model | Standard (faster), or full precision (slower, a 3.57 GB download) |

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/readme/settings-dark.jpg">
    <img src="docs/readme/settings-light.jpg" width="340" alt="Dibs Settings">
  </picture>
</p>

## How it works

```mermaid
flowchart LR
    mic([Microphone]) --> who[LS-EEND<br>who speaks when]
    who --> check{Sounds<br>like you?}
    check -- no --> drop([Dropped])
    check -- yes --> dicow[DiCoW<br>writes your words]
    mic --> parakeet[Parakeet<br>capitals and punctuation]
    dicow --> typed([Typed into the app in front])
    parakeet --> typed
```

1. Setup keeps a voiceprint from the text you read.
2. While you talk, LS-EEND labels who speaks when.
3. When you stop, each phrase labelled as you is compared with your voiceprint. Phrases that do not match are dropped.
4. DiCoW, a Whisper model that is told who speaks when, writes your words.
5. Parakeet reads the same audio, and its capitals and punctuation are copied onto DiCoW's words.

Parakeet also writes the live text and follows along while you read during setup. Words typed as you speak go through a stricter check, and the final text replaces them. DiCoW runs on the GPU with [MLX Swift](https://github.com/ml-explore/mlx-swift), and the other models come from [FluidAudio](https://github.com/FluidInference/FluidAudio). It is all Swift.

## How well it works

Own errors are the share of my words that came out wrong. Leak is the share of the other person's words that got typed.

| Test | Own errors | Leak |
| --- | --- | --- |
| Real session, 5 takes, both of us speaking freely | 12 of 151 words | 0 of 91 |
| 13 recordings and mixes of the two of us | 4.7% | 0.8% |
| 20 public pairs, me alone | 2.5% | 0.3% |
| 20 public pairs, both equally loud | 9.1% | 0.6% |
| 20 public pairs, the other 10 dB quieter | 2.9% | 0.4% |
| 12 public pairs taking turns | 9 of 300 words | 1 of 163 |

- The wait after stopping was 0.4 to 0.7 s on the five takes, and 1.6 to 1.8 s after a minute of talking.
- Dibs uses about 1.2 GB of memory while open, and up to 1.7 GB.
- The takes, mixes and public pairs ran with the 8-bit model. The last row ran with the Python version of DiCoW, before the move to Swift.

**Not tested yet:** a real conversation with us taking turns (only recordings joined together, where 0 or 1 of their words got typed), more than one pair of real voices, other rooms, other microphones, other Macs, and losing the internet halfway through the first download.

**Known gaps:** a comma or full stop can be missing or in the wrong place, and numbers stay as words.

More in [app](results/app.md) and [native-port](results/native-port.md).

## Privacy

- Audio and text stay on your Mac. Dibs goes online only to download the models and to check GitHub for a new version once a day, so there is no account and nothing is tracked.
- Dictations are not saved.
- The voice setup recording and your voiceprint stay in `~/Library/Application Support/Dibs`, with the models. The voiceprint keeps learning from dictations where nobody else is heard.

## Uninstall

1. Turn off Open at login in Settings, then quit Dibs from its menu.
2. Drag Dibs from Applications to the Trash.
3. In Finder, choose Go > Go to Folder, enter `~/Library/Application Support/Dibs`, and move that folder to the Trash. It holds the models, your voice recording and your voiceprint.

## Build from source

Needs macOS 26 or later, and Xcode 26 or later with its Metal toolchain.

```sh
app/build.sh
open app/build/Dibs.app
```

The first launch downloads DiCoW from [our 8-bit version](https://huggingface.co/aryabhushan/dibs-dicow-8bit) on Hugging Face and the other models from FluidAudio's pages. If ours is not available, Dibs gets the [original DiCoW](https://huggingface.co/BUT-FIT/DiCoW_v3_3), 4.1 GB in total, and shrinks it on the Mac.

Tests never touch the real app. They use a separate copy, with the models in `models/` here:

```sh
swift test --disable-keychain
app/check.sh enroll.m4a clip.m4a     # recordings in place of the microphone, and no typing
app/rehearse.sh enroll.m4a clip.m4a  # the same, with real key presses and typing into its own window
```

Making the signed download and the update is in [docs/release.md](docs/release.md).

## Research

Dibs came out of comparing eight ways to make dictation follow one voice, all measured on the same recordings. Choices along the way are in [DECISIONS.md](DECISIONS.md), and notes in [docs/research.md](docs/research.md).

<details>
<summary>The eight directions</summary>

<br>

Compared on the same clip of two people talking at once, one take. Parakeet alone got 23.3% of my words wrong there.

| | Direction | Own errors | Leak | Outcome |
| --- | --- | --- | --- | --- |
| A | [Voiceprint gate](results/voiceprint-gate.md) | 23.3% | 0% | Used in Dibs to check each phrase. No help when both talk at once |
| B | [Streaming diarization](results/streaming-diarization.md) | 17.3% | 0.7% | Used in Dibs to label who speaks when |
| C | [Extract my voice first](results/extraction.md), with A | 8.7% | 0.7% | Second best. Not used |
| D | [Filter the speech model's input](results/voicefilter-lite.md) | 22.7% | 0.7% | Trained once, not usable |
| E | [Speech model that follows one speaker](results/target-speaker-asr.md), DiCoW | 4.0% | 0% | Best. Used in Dibs, with A and B |
| F | [Learn from everyday dictation](results/passive-personalization.md) | | | Simulated only. Drops fewer short phrases. Used in Dibs |
| G | [Personal voice detector](results/personal-vad.md) | 21.3% | 0.7% | Trained twice, not usable |
| H | [Closer microphone](results/loudness.md) | | | Not tested |

Apple's voice isolation was also tried and did not work well for this: [apple-isolation](results/apple-isolation.md).

</details>

## Repository

| Folder | What is in it |
| --- | --- |
| `app/` | The app. `Sources/Engine` listens and types, `Sources/Interface` is only views |
| `Sources/` | Shared parts, and `lockbench`, the measuring tool |
| `directions/` | One folder per direction, and `native-port`, which runs DiCoW in Swift |
| `bench/` | Python tests and comparisons, not part of the app |
| `live/` | The older terminal version |
| `results/` | One log per test |
| `docs/` | [Research notes](docs/research.md), [test tools](docs/tools.md), the [recording plan](docs/recording.md) and [releasing](docs/release.md) |
| `site/` | The website: plain HTML, CSS and JavaScript, with no build step |
| `icon/` | The app and menu bar icons, and their generator |

To see the website, run `python3 -m http.server 8090 -d site` and open http://localhost:8090. It is live at https://dibs.straybug.com; deploy with `bash site/build.sh && npx wrangler@4 deploy` from this folder.

## Credits

Dibs is built on [FluidAudio](https://github.com/FluidInference/FluidAudio) and [MLX Swift](https://github.com/ml-explore/mlx-swift), updates itself with [Sparkle](https://sparkle-project.org), and uses speech models by BUT Speech@FIT, NVIDIA, pyannote, WeSpeaker, Silero, and Di Liang and Xiaofei Li. Their licenses and credits are in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md), and the licenses of parts that were only tested are in [docs/research.md](docs/research.md#licenses-and-sizes).

## License

Dibs is licensed under the [Apache License 2.0](LICENSE). The license does not cover the Dibs name.
