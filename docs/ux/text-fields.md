# Does "Only in text fields" work?

A trackpad press starts dictation only over a place to type when the switch is on. This checks how often Dibs gets that right, in the apps on arya's Mac on 15 December 2026.

How: `-textFields YES` in the test copy. For each open app it finds up to six text fields and six things that are not text (buttons, labels, pictures, links), and asks at the middle of each the same question a press asks. It reads only: no clicks, no typing, nothing brought forward. Chrome showed a test page with an input, a text area and an editable box. TextEdit had an empty document. Slack and VS Code are not installed.

| App | Text fields found | Not text, wrongly accepted |
| --- | --- | --- |
| TextEdit | 1 of 1 | 0 of 1 |
| Notes | 2 of 2 | 0 of 6 |
| Mail | 1 of 1 | 0 of 6 |
| Messages | 6 of 6 | 0 of 6 |
| Google Chrome (input, text area, editable box, address bar) | 4 of 4 | 0 of 6 |
| Claude | 2 of 2 | 0 of 6 |
| Finder (search and rename fields) | 6 of 6 | 0 of 6 |
| Safari, first run (address bar only) | 0 of 1 | 1 of 6 |
| Safari, with a test page (input, text area, editable box, address bar) | 4 of 4 | 0 of 6 |

In Safari's first run the address bar sat inside the active tab. The "wrong" answer was a tab whose middle is the address field itself, so a press there starting dictation is right; the field that was "missed" was covered by the tab's title at that spot. With a test page in front, every field in the page and the address bar counted, and nothing else did.

The first run found every element in Chrome counted as a text field, since Chrome says any of them can be changed. Dibs no longer goes by that, only by the kind of element and by editable web content.

Result: main text fields work in all 8 apps tried, with no wrong starts. The switch stays, on by default.
