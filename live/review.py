"""Shows a kept session next to other guesses at what each of us said, and scores it once those are corrected.

My words come from a different method than the live one: direction C, then Parakeet. Their words come from DiCoW
told to follow everyone else. With two voices these drafts are often worse than what was typed, so they are not scored.
To score a take, save the right words as NNN-mine.txt and NNN-theirs.txt in the session folder and run this again.
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.argv = sys.argv[:1]
sys.path += [str(ROOT / x) for x in ("bench", "directions/extraction", "directions/target-speaker-asr")]
import soundfile as sf

import harness


def review(folder):
    items = [json.loads(path.read_text()) | {"path": path.with_suffix("")} for path in sorted(folder.glob("[0-9]*.json"))]
    file = lambda item, who: item["path"].with_name(f"{item['path'].name}-{who}.txt")

    known = lambda item, who: next((x for x in (file(item, who), file(item, f"{who}-draft")) if x.exists()), None)

    todo = [item for item in items if not known(item, "mine")]
    if todo:
        import wesep_bsrnn
        enroll = folder / "enroll.wav"
        voice = sf.read(enroll, dtype="float32")[0]
        for item in todo:
            audio = sf.read(item["path"].with_suffix(".wav"), dtype="float32")[0]
            text = harness.transcribe(wesep_bsrnn.extract(audio, voice), 0.5, "review", enroll)[-1]
            file(item, "mine-draft").write_text(text)
        (harness.RUNS / "review.wav").unlink()
        (harness.RUNS / "review.txt").unlink()
        del wesep_bsrnn.model

    todo = [item for item in items if not known(item, "theirs")]
    if todo:
        import dicow_v3
        for item in todo:
            swap = {"me": "other", "other": "me"}
            said = [(swap[who], start, end) for who, start, end in item["labels"]]
            file(item, "theirs-draft").write_text(dicow_v3.transcribe(item["path"].with_suffix(".wav"), said=said)[0])

    totals = [0, 0, 0, 0]
    for item in items:
        mine, theirs = (known(item, who).read_text().strip() for who in ("mine", "theirs"))
        print(f"\n{item['path'].name}  {item['spoke']:.0f} s, waited {item['wait']:.1f} s"
              f"\n  Typed:   {item['text'] or '-'}\n  Mine:    {mine or '-'}\n  Theirs:  {theirs or '-'}")
        if not file(item, "mine").exists():
            continue
        typed = folder / "typed.txt"
        typed.write_text(item["text"])
        result = harness.lockbench("score", typed, file(item, "mine"), known(item, "theirs"))
        counts = [int(x) for pair in re.findall(r"\((\d+)/(\d+)\)", result) for x in pair]
        typed.unlink()
        totals = [a + b for a, b in zip(totals, counts)]
        print(f"  Wrong:   {counts[0]} of {counts[1]}, theirs typed: {counts[2]} of {counts[3]}")
    share = lambda part, whole: f"{100 * part / whole:.1f}% ({part} of {whole})" if whole else "nothing to score"
    if not any(totals):
        return print(f"\nNot scored. Save the right words as NNN-mine.txt in {folder}")
    print(f"\nMy words wrong: {share(*totals[:2])}\nTheir words typed: {share(*totals[2:])}\n{folder}")
