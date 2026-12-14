"""Records how each labelled speaker matches the enrollment, and who they really are. No transcription, so it is light.

    python bench/picking.py <name> <parquet>...     writes bench/runs/picking/<name>.json
"""
import json
import random
import re
import subprocess
import sys

import numpy as np
import soundfile as sf

paths, name = sys.argv[2:], sys.argv[1]
SECONDS = 60 if name.endswith("60") else 10  # enrollment length
sys.argv = sys.argv[:1]
import harness
from mixtures import HOP, RATE, read, speech

folder = harness.RUNS / "picking"
folder.mkdir(parents=True, exist_ok=True)
speakers = read(paths, limit=6)
order = sorted(speakers)
random.Random(0).shuffle(order)
saved = folder / f"{name}.json"
rows = json.loads(saved.read_text()) if saved.exists() else []
done = {row["pair"] for row in rows}  # continue where a stopped run left off
for number, me in enumerate(order):
    if number in done:
        continue
    them = order[(number + 1) % len(order)]
    mine, theirs = speakers[me][0].astype("float32"), speakers[them][1].astype("float32")
    enroll, clip = folder / "enroll.wav", folder / "clip.wav"
    sf.write(enroll, np.concatenate(speakers[me][1:]).astype("float32")[:SECONDS * RATE], RATE)
    seat = harness.from_seat(theirs)
    active = [speech(mine), speech(theirs)]
    for kind, audio in {"me alone": mine, "other alone": seat, "-10 dB": harness.overlay(mine, seat, -10),
                        "0 dB": harness.overlay(mine, seat, 0)}.items():
        sf.write(clip, audio, RATE)
        notes = subprocess.run([harness.LOCKBENCH, "labels", enroll, clip, "dih3"], cwd=harness.ROOT, check=True,
                               capture_output=True, text=True).stderr
        slots = []
        for line in notes.splitlines()[1:]:
            match = re.search(r"match (\S+?),? ", line)[1]
            said = np.zeros(len(audio) // HOP + 100, bool)
            for start, end in re.findall(r"([\d.]+)-([\d.]+)", line.split("speaks")[1]):
                said[int(float(start) * 100):int(float(end) * 100)] = True
            heard = {"me alone": active[:1], "other alone": [np.zeros(1, bool), active[1]]}.get(kind, active)
            shares = [float((said[:len(a)] & a).sum() / 100) for a in heard] + [0.0]
            slots.append({"match": None if match == "nan" else float(match), "linked": "linked" in line,
                          "with_me": shares[0], "with_other": shares[1], "seconds": float(said.sum() / 100)})
        rows.append({"pair": number, "me": me, "other": them, "kind": kind, "slots": slots,
                     "my_seconds": float(active[0].sum() / 100)})
    saved.write_text(json.dumps(rows, indent=1))
print(len(order), "people", len(rows), "clips")
