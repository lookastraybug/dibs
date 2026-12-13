"""Runs an audio filter over the shared clips, then transcribes and scores the result with lockbench."""
import re
import subprocess
import time
from pathlib import Path

import numpy as np
import soundfile as sf

ROOT = Path(__file__).resolve().parent.parent
RECORDINGS = ROOT / "recordings"
RUNS = ROOT / "bench" / "runs"
LOCKBENCH = ROOT / ".build" / "release" / "lockbench"
RATE = 16_000
CLIPS = ["me_solo", "other_solo", "both", "mix0,-5", "mix0.5,-5", "mix0.5,5",
         "mix1,-10", "mix1,-5", "mix1,0", "mix1,5"]


def lockbench(*arguments):
    return subprocess.run([LOCKBENCH, *map(str, arguments)], cwd=ROOT, check=True, capture_output=True, text=True).stdout


def load(name):
    """16 kHz mono samples. `mix<overlap>,<level>` is me_solo with other_solo on top."""
    path = RUNS / "clips" / f"{name}.wav"
    if not path.exists():
        path.parent.mkdir(parents=True, exist_ok=True)
        if name.startswith("mix"):
            overlap, level = name[3:].split(",")
            lockbench("mix", RECORDINGS / "me_solo.m4a", RECORDINGS / "other_solo.m4a", overlap, level, path)
        else:
            subprocess.run(["afconvert", "-f", "WAVE", "-d", "LEI16@16000", "-c", "1",
                            RECORDINGS / f"{name}.m4a", path], check=True)
    return sf.read(path, dtype="float32")[0]


def score_text(text):
    out = RUNS / "score.txt"
    out.write_text(text)
    result = lockbench("score", out, "scripts/recording-a.txt", "scripts/recording-b.txt")
    return [float(x) for x in re.findall(r"([\d.]+)%", result)]


def transcribe(audio, threshold, name="clip"):
    """Own WER, leak, text. A threshold of -1 turns the voiceprint gate off."""
    wav, text = RUNS / f"{name}.wav", RUNS / f"{name}.txt"
    text.unlink(missing_ok=True)
    peak = np.abs(audio).max()
    sf.write(wav, audio / peak * 0.5 if peak > 0 else audio, RATE)
    lockbench("run", RECORDINGS / "me_enroll.m4a", wav, threshold, text)
    result = text.read_text()
    return (*score_text(result), result)


def evaluate(label, extract, clips=CLIPS, thresholds=(-1, 0.5)):
    """`extract(samples)` returns samples holding only my voice."""
    folder = RUNS / label
    folder.mkdir(parents=True, exist_ok=True)
    print(f"| Clip | Own WER | Leak | Own WER, then gate | Leak, then gate | Filter time / audio |\n|{' --- |' * 6}")
    for clip in clips:
        mixture = load(clip)
        start = time.perf_counter()
        output = extract(mixture)
        factor = (time.perf_counter() - start) / (len(mixture) / RATE)
        cells = []
        for threshold in thresholds:
            own, leak, _ = transcribe(output, threshold, f"{label}/{clip}@{threshold}")
            cells += ["" if clip == "other_solo" else f"{own}%", f"{leak}%"]
        print(f"| `{clip}` | {' | '.join(cells)} | {factor:.3f} |", flush=True)
