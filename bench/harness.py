"""Runs an audio filter over the shared clips, then transcribes and scores the result with lockbench."""
import os
import re
import subprocess
import time
from pathlib import Path

import numpy as np
import soundfile as sf

ROOT = Path(__file__).resolve().parent.parent
RECORDINGS = ROOT / "recordings"
RUNS = ROOT / "bench" / "runs"
LOCKBENCH = Path(os.environ.get("LOCKBENCH", ROOT / ".build" / "release" / "lockbench"))
RATE = 16_000
CLIPS = ["me_solo", "other_solo", "both", "mix0,-5", "mix0.5,-5", "mix0.5,5",
         "mix1,-10", "mix1,-5", "mix1,0", "mix1,5"]


def lockbench(*arguments):
    return subprocess.run([LOCKBENCH, *map(str, arguments)], cwd=ROOT, check=True, capture_output=True, text=True).stdout


def from_seat(samples, distance=1.5):
    """Simulates the voice arriving from a seat, with echo from a small furnished room. Not a measured room."""
    import pyroomacoustics as pra
    size, microphone = [4.0, 3.5, 2.7], [1.2, 1.5, 0.9]
    absorption, order = pra.inverse_sabine(0.4, size)
    room = pra.ShoeBox(size, fs=RATE, materials=pra.Material(absorption), max_order=order)
    room.add_source([microphone[0] + distance, microphone[1] + 0.3, 1.2], signal=samples)
    room.add_microphone(microphone)
    room.simulate()
    return room.mic_array.signals[0][:len(samples)].astype("float32")


def overlay(me, other, level):
    """Both voices from the start, with the other at `level` dB compared with mine."""
    rms = lambda x: np.sqrt(np.mean(x ** 2))
    mixed = np.zeros(max(len(me), len(other)), dtype="float32")
    mixed[:len(me)] += me
    mixed[:len(other)] += other * (rms(me) / rms(other) * 10 ** (level / 20))
    peak = np.abs(mixed).max()
    return mixed * (0.99 / peak) if peak > 0.99 else mixed


def load(name):
    """16 kHz mono samples. `mix<overlap>,<level>` is me_solo with other_solo on top.
    `seat<level>` does the same at full overlap, with other_solo moved to a simulated seat."""
    path = RUNS / "clips" / f"{name}.wav"
    if not path.exists():
        path.parent.mkdir(parents=True, exist_ok=True)
        if name.startswith("seat"):
            sf.write(path, overlay(load("me_solo"), from_seat(load("other_solo")), float(name[4:])), RATE)
        elif name.startswith("mix"):
            overlap, level = name[3:].split(",")
            lockbench("mix", RECORDINGS / "me_solo.m4a", RECORDINGS / "other_solo.m4a", overlap, level, path)
        else:
            subprocess.run(["afconvert", "-f", "WAVE", "-d", "LEI16@16000", "-c", "1",
                            RECORDINGS / f"{name}.m4a", path], check=True)
    return sf.read(path, dtype="float32")[0]


def score_text(text, mine="scripts/recording-a.txt", other="scripts/recording-b.txt"):
    out = RUNS / "score.txt"
    out.write_text(text)
    result = lockbench("score", out, mine, other)
    return [float(x) for x in re.findall(r"([\d.]+)%", result)]


def transcribe(audio, threshold, name="clip", enroll=RECORDINGS / "me_enroll.m4a", scripts=()):
    """Own WER, leak, text. A threshold of -1 turns the voiceprint gate off."""
    wav, text = RUNS / f"{name}.wav", RUNS / f"{name}.txt"
    text.unlink(missing_ok=True)
    peak = np.abs(audio).max()
    sf.write(wav, audio / peak * 0.5 if peak > 0 else audio, RATE)
    lockbench("run", enroll, wav, threshold, text)
    result = text.read_text()
    return (*score_text(result, *scripts), result)


def evaluate(label, extract, clips=None, thresholds=(-1, 0.5)):
    """`extract(samples)` returns samples holding only my voice."""
    folder = RUNS / label
    folder.mkdir(parents=True, exist_ok=True)
    print(f"| Clip | Own WER | Leak | Own WER, then gate | Leak, then gate | Filter time / audio |\n|{' --- |' * 6}")
    for clip in clips or CLIPS:
        mixture = load(clip)
        start = time.perf_counter()
        output = extract(mixture)
        factor = (time.perf_counter() - start) / (len(mixture) / RATE)
        cells = []
        for threshold in thresholds:
            own, leak, _ = transcribe(output, threshold, f"{label}/{clip}@{threshold}")
            cells += ["" if clip == "other_solo" else f"{own}%", f"{leak}%"]
        print(f"| `{clip}` | {' | '.join(cells)} | {factor:.3f} |", flush=True)
