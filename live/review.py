"""Scores a kept session without a script, by working out again what each of us said.

My words come from a different method than the live one: direction C, then Parakeet. Their words come from DiCoW
told to follow everyone else. Both make mistakes, so the scores are estimates. To score exactly, correct
NNN-mine.txt and NNN-theirs.txt in the session folder by ear, and run the review again.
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

    todo = [item for item in items if not file(item, "mine").exists()]
    if todo:
        import wesep_bsrnn
        enroll = folder / "enroll.wav"
        voice = sf.read(enroll, dtype="float32")[0]
        for item in todo:
            audio = sf.read(item["path"].with_suffix(".wav"), dtype="float32")[0]
            text = harness.transcribe(wesep_bsrnn.extract(audio, voice), 0.5, "review", enroll)[-1]
            file(item, "mine").write_text(text)
        (harness.RUNS / "review.wav").unlink()
        (harness.RUNS / "review.txt").unlink()
        del wesep_bsrnn.model

    todo = [item for item in items if not file(item, "theirs").exists()]
    if todo:
        import dicow_v3
        for item in todo:
            swap = {"me": "other", "other": "me"}
            said = [(swap[who], start, end) for who, start, end in item["labels"]]
            file(item, "theirs").write_text(dicow_v3.transcribe(item["path"].with_suffix(".wav"), said=said)[0])

    totals = [0, 0, 0, 0]
    for item in items:
        mine, theirs = (file(item, who).read_text().strip() for who in ("mine", "theirs"))
        typed = folder / "typed.txt"
        typed.write_text(item["text"])
        result = harness.lockbench("score", typed, file(item, "mine"), file(item, "theirs"))
        counts = [int(x) for pair in re.findall(r"\((\d+)/(\d+)\)", result) for x in pair]
        typed.unlink()
        totals = [a + b for a, b in zip(totals, counts)]
        print(f"\n{item['path'].name}  {item['spoke']:.0f} s, waited {item['wait']:.1f} s"
              f"\n  Typed:   {item['text'] or '-'}\n  Mine:    {mine or '-'}\n  Theirs:  {theirs or '-'}")
    share = lambda part, whole: f"{100 * part / whole:.1f}% ({part} of {whole})" if whole else "nothing to score"
    print(f"\nMy words wrong: {share(*totals[:2])}\nTheir words typed: {share(*totals[2:])}\n{folder}")
