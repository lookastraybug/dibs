"""Directions A, C and E on public voices (LibriSpeech test-clean), because my recordings have only one pair."""
import io
import random
import re
import sys
from collections import defaultdict

import numpy as np
import pyarrow.parquet as pq
import soundfile as sf

import harness

METHOD = sys.argv[1]  # extraction or dicow. One per run, because both do not fit in GPU memory together.
sys.path += [str(harness.ROOT / "directions/extraction"), str(harness.ROOT / "directions/target-speaker-asr")]
sys.argv = [sys.argv[0]]
if METHOD == "dicow":
    import dicow_v3
else:
    sys.argv += ["--device", "mps", "--hop", "1", "--history", "3", "--ahead", "0.25"]
    import wesep_bsrnn

PAIRS, LEVELS = 20, [-10, 0]
folder = harness.RUNS / "public"
folder.mkdir(parents=True, exist_ok=True)

speakers = defaultdict(list)
for row in pq.read_table(harness.ROOT / "bench/data/librispeech-test-clean.parquet").to_pylist():
    audio, rate = sf.read(io.BytesIO(row["audio"]["bytes"]), dtype="float32")
    assert rate == harness.RATE
    speakers[row["speaker_id"]].append((audio, row["text"]))

pick = random.Random(0)
order = sorted(speakers)
pick.shuffle(order)
totals = defaultdict(lambda: np.zeros(4))


def add(key, text, mine, other):
    out = harness.lockbench("score", text, mine, other)
    (errors, own), (leaked, others) = [map(int, x) for x in re.findall(r"\((\d+)/(\d+)\)", out)]
    totals[key] += [errors, own, leaked, others]


for number in range(PAIRS):
    me, them = order[number], order[(number + 1) % len(order)]
    mine = sorted(speakers[me], key=lambda x: -len(x[0]))
    enroll, (my_audio, my_text) = mine[0][0], mine[1]
    their_audio, their_text = min(speakers[them], key=lambda x: abs(len(x[0]) - len(my_audio)))
    base = folder / f"{number:02}"
    sf.write(f"{base}-enroll.wav", enroll, harness.RATE)
    scripts = [f"{base}-mine.txt", f"{base}-theirs.txt"]
    for path, text in zip(scripts, (my_text, their_text)):
        open(path, "w").write(text)
    clips = {"me alone": my_audio, "other alone": harness.from_seat(their_audio)}
    clips |= {f"overlap {level} dB": harness.overlay(my_audio, harness.from_seat(their_audio), level) for level in LEVELS}
    for clip, audio in clips.items():
        if METHOD == "dicow":
            path, out = f"{base}-{clip}.wav".replace(" ", "_"), folder / f"{number:02}-{clip}-E.txt".replace(" ", "_")
            sf.write(path, audio, harness.RATE)
            out.write_text(dicow_v3.transcribe(path, f"{base}-enroll.wav")[0])
            add((clip, "E"), out, *scripts)
            continue
        versions = {"Parakeet only": (audio, -1), "A": (audio, 0.5)}
        filtered = wesep_bsrnn.extract(audio, enroll)
        versions |= {"C": (filtered, -1), "C + gate": (filtered, 0.5)}
        for label, (samples, threshold) in versions.items():
            name = f"public/{number:02}-{clip}-{label}".replace(" ", "_")
            harness.transcribe(samples, threshold, name, f"{base}-enroll.wav", scripts)
            add((clip, label), harness.RUNS / f"{name}.txt", *scripts)

print("| Clip | Method | Own WER | Leak |\n| --- | --- | --- | --- |")
for (clip, label), (errors, own, leaked, others) in totals.items():
    print(f"| {clip} | {label} | {100 * errors / own:.1f}% | {100 * leaked / others:.1f}% |")
