# First launch, reviewed

Looked at all 14 setup pictures in Native, Aqua Gel and Sky Glass, light and dark, on 2026-12-15. Each point is the problem, then the fix. Most important first. Everything listed is fixed unless it says otherwise.

## Across the flow

1. **The blue button moved around.** It was in the middle on Welcome, Download, Read aloud and Allow typing, and bottom right on the other steps. On those four steps the bottom row held a lone Back.
   Fix: one bottom row on every step. Back on the left, the one blue button on the right. Welcome has no Back, so its button sits in the middle of the same row.
2. **The title jumped.** It sat at a different height on almost every step, because each step centered whatever it happened to hold.
   Fix: the title stays at one height. What belongs to the step goes in one area of a fixed size below it. Read aloud keeps its own layout, with the small title on top.
3. **Titles were too quiet.** They were the size of a list heading and got lost in a mostly empty window.
   Fix: one larger, semibold title style for every step. "Dibs" on Welcome is the largest.
4. **Back looked like a second main button.** In Native it had blue text, and in dark it had almost no shape.
   Fix: Back is a plain grey button with normal text. Only the main button is blue.
5. **Two steps had no main button.** While downloading, "Continue in Background" was grey, so Return did nothing. On "Finishing download" there was only Back, with no way to go on.
   Fix: "Continue in Background" is the blue button on both. On "Finishing download" it closes setup and the download goes on.
6. **Sky Glass and Aqua Gel overflowed on Read aloud.** The script ran to six lines. Start touched Back, and with the microphone message the title was pushed out of the window.
   Fix: a script size that fits, and a fixed place for the message.
7. **Messages pushed the layout.** The download and microphone messages appeared between other things and moved them. They were plain text and easy to miss.
   Fix: each message takes the place of something that is already there (the percentage, the bar) and has a warning sign.
8. **A download that failed in the background left setup stuck.** Read aloud showed a spinner forever and "Finishing download" showed a full bar.
   Fix: both offer the download again.
9. **Choices could not be changed from the keyboard.**
   Fix: the left and right arrow keys move the choice.

## Step by step

- **Welcome.** The mark sat on a white tile, which read as a small picture of an icon, and the name under it was small.
  Fix: the bare orb, larger, with no tile. A larger name. The same orb in the Settings header.
- **Download.** The button turned into a bar and a percentage appeared, so things moved when the download started.
  Fix: the bar is there from the start, empty. The button is in the bottom row.
- **Shortcut.** The chosen card differed only by a thin outline. With the fn key in use by macOS, a lone "Keyboard Settings…" button gave no reason.
  Fix: the chosen card is also tinted and its label is stronger. The button says why, in the same words as Settings.
- **Talk mode.** The two cards were wider than the cards on the steps around it. The empty key and line were hard to read as a key and a listening light.
  Fix: every card has the same size on every step. Each card shows the shortcut that was just chosen, held or tapped, with moving bars under it while Dibs listens.
- **Listening indicator.** Fine apart from the points above.
- **Read aloud.** Start floated under the text while Back sat alone below.
  Fix: Start is the blue button in the bottom row. The bar, "Got it" and any message share one line under the script.
- **Allow typing.** The button floated and Back was alone.
  Fix: "Allow…" is the blue button in the bottom row.
- **Try it.** The sentence sat at a different height before and after speaking, so it jumped up when the text arrived.
  Fix: the sentence stays in the title place, and what was heard shows right below it.

## Left as it is

- **Allow typing is a title and a button, nothing else.** It is clear, but bare. A small picture of the switch to flip in System Settings would help, if arya wants one.
- **Microphone refused** says where to go in System Settings but has no button that opens it.
