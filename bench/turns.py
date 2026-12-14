"""People taking turns instead of talking at once, through one or more builds of the app.

    LOCKBENCH=... bench/.venv/bin/python bench/turns.py <folder for text> <app> [<app> ...]
"""
import io
import random
import re
import subprocess
import sys
from collections import defaultdict
from pathlib import Path

import numpy as np
import pyarrow.parquet as pq
import soundfile as sf

import harness

RATE, OUT = harness.RATE, Path(sys.argv[1])
folder = harness.RUNS / "turns"
folder.mkdir(parents=True, exist_ok=True)
quiet = lambda seconds: np.zeros(int(seconds * RATE), dtype="float32")
level = lambda audio, like, db: audio * (np.sqrt(np.mean(like ** 2)) / np.sqrt(np.mean(audio ** 2)) * 10 ** (db / 20))


def run(app, enroll, clips):
    done = subprocess.run([f"{app}/Contents/MacOS/SpeakerLock", "-folder", "recordings/app-check", "-enroll", enroll, "-check",
                           ",".join(map(str, clips)), "-keepsAudio", "NO"], cwd=harness.ROOT, capture_output=True, text=True)
    subprocess.run(["rm", "-rf", harness.ROOT / "recordings/app-check"])
    rows = [line.split("\t") for line in done.stdout.splitlines() if line.count("\t") == 2]
    assert len(rows) == len(clips), done.stdout + done.stderr[-500:]
    return [text for _, _, text in rows]


# Mine: the real takes, and pieces of both solo readings in turn.
me, them = harness.load("me_solo"), harness.load("other_solo")
cut = lambda audio, start, end: audio[int(start * RATE):int(end * RATE)]
real = harness.RECORDINGS / "sessions/2026-12-14-094117"
mine = [real / f"00{n}.wav" for n in range(1, 6)] + [harness.RUNS / "clips" / f"{x}.wav" for x in ("both", "other_solo")]
take = sf.read(real / "005.wav", dtype="float32")[0]
joined = np.concatenate([cut(take, 0, 8), quiet(1), cut(them, 0, 6), quiet(1), cut(take, 8, 14)])
sf.write(folder / "joined.wav", joined, RATE)
mine.append(folder / "joined.wav")
for name, order, gap in (("turns-slow", [(me, 0, 8), (them, 0, 6), (me, 8, 16), (them, 6, 12)], 1),
                         ("turns-quick", [(me, 20, 25), (them, 20, 23), (me, 25, 30), (them, 23, 26), (me, 30, 35)], 0.2),
                         ("turns-they-start", [(them, 40, 46), (me, 40, 48), (them, 46, 50)], 0.5)):
    sf.write(folder / f"{name}.wav", np.concatenate([x for audio, a, b in order for x in (cut(audio, a, b), quiet(gap))]), RATE)
    mine.append(folder / f"{name}.wav")

# Public voices: me, them, me again, with known words.
people = defaultdict(list)
for row in pq.read_table(harness.ROOT / "bench/data/librispeech-test-clean.parquet").to_pylist():
    audio, _ = sf.read(io.BytesIO(row["audio"]["bytes"]), dtype="float32")
    people[row["speaker_id"]].append((audio, row["text"]))
order, pick = sorted(people), random.Random(1)
pick.shuffle(order)
public = []
for number in range(12):
    who, other = people[order[number]], people[order[number + 1]]
    short = [x for x in who if 3 * RATE < len(x[0]) < 8 * RATE][:2]
    theirs = min(other, key=lambda x: abs(len(x[0]) - 5 * RATE))
    voice = np.concatenate([a for a, _ in sorted((x for x in who if not any(x is y for y in short)), key=lambda x: -len(x[0]))])
    if len(short) < 2:
        continue
    base = folder / f"public-{number:02}"
    sf.write(f"{base}-enroll.wav", voice[:12 * RATE], RATE)
    voice_like = short[0][0]
    parts = [short[0][0], quiet(0.5), level(harness.from_seat(theirs[0]), voice_like, [-5, 0][number % 2]), quiet(0.5), short[1][0]]
    sf.write(f"{base}.wav", np.concatenate(parts), RATE)
    Path(f"{base}-mine.txt").write_text(short[0][1] + " " + short[1][1])
    Path(f"{base}-theirs.txt").write_text(theirs[1])
    public.append(base)

for app in sys.argv[2:]:
    label = Path(app).stem.replace(" ", "-")
    (OUT / label).mkdir(parents=True, exist_ok=True)
    print(f"\n## {label}", flush=True)
    for path, text in zip(mine, run(app, real.parent.parent / "live/enroll.wav", mine)):
        (OUT / label / f"{path.stem}.txt").write_text(text)
        print(f"{path.stem}: {text}", flush=True)
    total = np.zeros(4, int)
    for base in public:
        [text] = run(app, f"{base}-enroll.wav", [f"{base}.wav"])
        out = OUT / label / f"{base.name}.txt"
        out.write_text(text)
        found = re.findall(r"\((\d+)/(\d+)\)", harness.lockbench("score", out, f"{base}-mine.txt", f"{base}-theirs.txt"))
        row = [int(x) for pair in found for x in pair]
        total += row
        print(base.name, "own errors %d/%d, leaked %d/%d" % tuple(row), flush=True)
    print("public: own errors %d/%d, leaked %d/%d" % tuple(total), flush=True)
