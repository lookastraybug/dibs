# Decisions

Newest last.

## 2026-12-13

- **Native Mac app, running locally.** The result should be a Mac app that types, not a web demo.
- **Compare all eight directions (A to H).** None is preferred until it is measured on the same recordings. The final app may use one or a mix.
- **Recordings stay on this Mac.** Voice recordings, voiceprints, models, datasets and Python environments are never pushed. Code, notes and results are.
- **FluidAudio with Parakeet 0.6B v3 is the base.** It runs on the Neural Engine, and its voice detection and voiceprint models cover direction A.
- **Gate threshold stays at 0.5 for now.** Anything from 0.37 to 0.48 separates the two solo clips, but 0.5 leaks less in loud mixes and costs one word in 150.
- **Loudness stays open.** I first ruled it out because the other person's solo take was louder than mine. That was wrong: the MacBook had been handed to them for that take.
- **Downloads are approved** for whatever this experiment needs, free of charge. Licenses get recorded in the README.
- **Git history is the timeline.** The repository stays private. Commit and push each step, keep every direction in its own folder, and never rewrite history, so the losing directions can be removed later.
- **Public recordings are allowed for testing.** The other person is busy, so re-recording waits. Use openly licensed speech, keep it on this Mac, and label it as not me.

## 2026-12-14

- **Enrollment is 60 seconds at most, and ideally 30.** Asking people for a 30-minute recording is too high a barrier. Every direction has to work within that.
- **Direction F becomes passive personalization.** The app would improve from everyday dictation, using only chunks where the voiceprint match is high and nobody else is talking. That audio stays on the Mac.
- **Two clues decide who I am in E:** the diarizer's link to my enrollment, and the voiceprint match.
- **Keep the Mac cool.** One job at a time, low priority, and short runs.
- **When unsure, drop my words.** Chosen by arya. Someone else's words in a prompt are worse than a missing word I can say again, so the stricter limits stay.
- **The live version starts and stops with a key.** When someone else keeps talking there is no silence to wait for, and the Mac stays idle between dictations.
- **It learns only from dictations where nobody else is heard.** Learning from mixed ones slowly pulled the voiceprint towards the other person.
- **Stay with the terminal version for now.** Chosen by arya. A menu bar app comes after a real-world test.
- **Short scripts for checks.** The first ones take a minute to read, which is too long. The new ones are about 40 words and sound like real prompts. The long ones stay, so old results can be compared.
- **Keeping a session's audio is off by default,** because it records other people too.
- **E with F stays the direction after the first live take.** With the other person talking, it got 0% of my words wrong, typed none of theirs, and took 0.9 s. A later take in free speech probably leaked, so a longer real session, and a fix for that, come before the native app.
- **The limits for picking me stay as they are** until there is kept audio of both of us to test on.
- **Build the menu bar app now.** Chosen by arya, after the first real session and after trying voice isolation.
- **Apple's voice isolation does not replace this.** arya tried it live and it does not work well for this. Tests on recordings agree.
- **The app offers choices instead of one merged design.** What shows while dictating: icon only, pill or edge glow. A pulsing caret was dropped by arya. How it starts: ⌥ Space or the trackpad. The layouts are on the [design canvas](https://claude.ai/artifact/GydNA3XDnbyvAmw9Z2eUv3).
- **DiCoW started in Python,** as a helper process that only the app could reach. Replaced by the Swift version.
- **No "Not you" label yet.** The design shows one while someone else talks. The live guess can be wrong when my voice is split in two, so it would sometimes say that while I talk.
- **The app never guesses where to type.** If I switch apps before the text is ready, it waits in the menu.
- **No voice radar.** Dropped by arya.
- **No "Nothing" option.** Dropped by arya, along with the no interface idea.
- **Tap or hold is a setting,** for the shortcut and the trackpad. Asked for by arya.
- **The trackpad uses a long press, not a deep press.** macOS does not pass deep presses on to other apps.
- **Failures always show on screen,** whatever the display style.
- **Look:** light, quiet and rounded, with one blue. arya asked for tasteful and not over the top, so no gloss or heavy shadows. Replaced by the native look below.
- **Voice setup follows the words, not a clock.** arya did not like the timed recording.
- **Text while talking is shown, never typed.** It is rough and can hold someone else's words for a moment. Replaced by live typing below.
- **Move DiCoW from Python to Swift with MLX.** Chosen by arya. Python stays in the app until the Swift version matches it.
- **Distribute from a website, not the Mac App Store.** Chosen by arya. Sign with a Developer ID and notarize once the app is ready. The site is in `site/` and is not deployed.
- **Every phrase has to sound like me before it is typed,** not only the dictation as a whole. If that is unsure, my words are dropped.
- **The website opens with a 3D story.** Chosen by arya: a paper kitchen where both voices' words fly to the laptop. It plays by itself after the first scroll, and scrolling takes back control.
- **Free and open source, fully on-device.** Chosen by arya. Before launch the repo goes public and gets a code license that fits the model licenses.
- **The site lives on a subdomain of straybug.com.** Chosen by arya, so no new domain is needed.
- **The app now uses the Swift version of DiCoW.** It matched the Python version, which stays only for comparing.
- **The app is called Dibs.** Chosen by arya. The repository is `lookastraybug/dibs`, and this folder is `experiments/dibs`. Older results still say Speaker Lock.
- **The app uses DiCoW in 8 bits, and Settings can switch to the full-size 16 bits.** Chosen by arya. The small one is what gets downloaded. The full one is downloaded when chosen, and then both stay. 8 bits is 0.87 GB instead of 1.62, faster, and needs less memory. On 78 clips, 74 had the same text as the Python version (76 in 16 bits), own WER was 4.7% on the recordings (4.9%), and the leak was the same 0.8%. So the app does not call the full one more accurate. 4 bits was worse, with 49 the same.
- **The half-size DiCoW is on our own public Hugging Face page,** [aryabhushan/dibs-dicow-8bit](https://huggingface.co/aryabhushan/dibs-dicow-8bit). Chosen by arya, after first deciding against hosting. It cuts the first download from 4.1 to 1.4 GB. DiCoW's license, CC BY 4.0, allows it with credit. The app only accepts that exact file, and falls back to the original.
- **Parakeet stays for live text and voice setup.** Chosen by arya. DiCoW can do both, but slower. Numbers are in [native-port](results/native-port.md).
- **Capitals and punctuation come from Parakeet, words only from DiCoW.** DiCoW was trained without them. Copying only the marks costs no download and no measurable wait, and cannot let in someone else's words.
- **Every build is signed with the same certificate,** so macOS keeps the permissions after a rebuild. A Developer ID is used once there is one, and Apple Development until then. Notarizing waits until the interface settles.
- **Dibs keeps its files in Application Support,** so it never needs access to Documents. Only the test copy uses this folder.
- **The app looks like the rest of the Mac by default,** with standard windows and menus, Liquid Glass for the pill, and light and dark mode. Chosen by arya. The accent is always blue, also chosen by arya, whatever System Settings says. Aqua Gel and Sky Glass are the other themes, chosen in Settings. The menu is the system's in all of them.
- **Dibs needs macOS 26.** Chosen by arya, so there is one version of the glass and no fallback.
- **The pill takes clicks, only on itself,** and never takes the keyboard from the app in front. Chosen by arya. A click stops the dictation, and a click on a message does what it asks for.
- **The app icon is the Aqua gel,** number 10 on the icon canvas. Chosen by arya. The menu bar icon is never a microphone, since macOS shows its own right beside it.
- **Live words go into the text box,** chosen by arya, and the final text replaces them. Only phrases that match my voice, with nobody else in them, and only words that two updates agree on. On five takes with a second person talking, none of that person's words got in. Where an app does not allow it, the words show in the pill.
- **Mac text boxes are changed through Accessibility, web pages with keystrokes.** Web pages accept the first way and then ignore it. Dibs only changes its own words, and stops if I move the cursor or type.
- **Settings stay on one page,** chosen by arya, with the icon and name on top and a small moving preview of the indicator.
- **Keys:** ⌥ Space, fn, or any key or combination. Asked for by arya. Dibs only watches a key that is held alone, so it keeps its normal use. ⌥ Space also works beside fn and the trackpad.
- **A mark beside the pointer** during a trackpad press, in place of the ring, in the look of the theme: Liquid Glass with the menu bar mark in Native, the gel in Aqua Gel, frosted glass in Sky Glass. Asked for by arya.
- **Messages that ask for something stay until they are answered or closed.** Others go away after 4 seconds.
- **Setup is one decision per step.** Asked for by arya: Welcome, Download (it can go on in the background, shown in the menu bar), Shortcut, Talk mode, Listening indicator, Read aloud, then Allow typing and Try it together. Themes stay in Settings, to be found later. Read aloud is laid out like the first version. Pictures are in [onboarding](docs/ux/screens/onboarding).
- **Setup keeps one layout.** The title sits at the same height on every step but Read aloud, which keeps its first layout, and one bottom row holds Back on the left and the one blue button on the right. Welcome and the Settings header show the bare orb, with no tile behind it. What was wrong before is in the [review](docs/ux/onboarding-review.md).
- **Live words go only into the text box.** Asked for by arya. Where an app does not allow it, nothing shows while talking and the text is typed at the end.

## 2026-12-15

- **A release is built from a commit, then signed with the Developer ID and notarized.** `app/release.sh` refuses uncommitted app changes, so every download can be traced back. `--local` makes a trial disk image without notarizing.
- **The download keeps the same names in every release,** `Dibs.dmg` and `Dibs.zip`, so the site can link to the latest release once and never change it.
- **Credits for what Dibs ships with are in THIRD_PARTY_NOTICES.md,** which also goes inside the app. The licenses of parts that were only tested moved from the README to [docs/research.md](docs/research.md#licenses-and-sizes).
- **The code is under the Apache License 2.0.** Chosen by arya, over MIT and GPL-3.0. It allows any use, includes a patent grant, gives no rights to the Dibs name, and matches FluidAudio.
- **Dibs updates itself with Sparkle,** asked for by arya. It checks once a day, without asking first, at the newest GitHub release. A new version waits in the menu as "Update to Dibs …" rather than opening a window over your work, unless Dibs is already in front. Only updates signed with the Dibs update key install, and the list of versions is signed with it too. The test copy never updates.
- **The disk image window is drawn for Dibs,** asked for by arya: a light pinstriped picture with gel drops and a spoken word that turns into an arrow toward Applications, and the Dibs icon on the disk. It stays light because Finder writes the icon names in black on any picture.
- **The first public version is 1.0,** chosen by arya.
