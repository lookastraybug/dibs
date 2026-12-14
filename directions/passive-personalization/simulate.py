"""Direction F: the voiceprint starts from 10 s of enrollment and learns from everyday speech it is sure about.

Everyday speech is 24 pieces of about 5 s, half mine and half from other people, in shuffled order.
Then fixed test pieces show how often I am rejected and someone else is accepted.

    simulate.py <test seconds> <parquet>...
"""
import json
import random
import sys

from pathlib import Path

import numpy as np
import soundfile as sf
from scipy.signal import fftconvolve

ROOT = Path(__file__).resolve().parents[2]
sys.path += [str(ROOT / "bench")]
import harness
from mixtures import RATE, microphone, read, room_noise, rooms

FOLDER = harness.RUNS / "passive"
GATE = 0.5  # direction A's threshold
SURE = (0.5, 0.6, 0.7)  # match needed before the voiceprint learns from a piece


def voiceprints(clips, name):
    """Unit-length voiceprints from the app's own model."""
    paths = []
    for i, clip in enumerate(clips):
        paths.append(FOLDER / f"{name}-{i}.wav")
        sf.write(paths[-1], clip, RATE)
    listing = FOLDER / "list.txt"
    listing.write_text("\n".join(map(str, paths)))
    rows = [np.array(line.split(), float) for line in harness.lockbench("voiceprints", listing).splitlines()]
    for path in paths:
        path.unlink()
    return np.array([row / np.linalg.norm(row) for row in rows])


def learn(start, pieces, mine, sure):
    """Running average. The enrollment keeps the weight of 4 pieces, so it is never drowned out quickly."""
    total, used, wrong = start * 4, 0, 0
    for piece, is_me in zip(pieces, mine):
        if piece @ (total / np.linalg.norm(total)) >= sure:
            total, used, wrong = total + piece, used + 1, wrong + (not is_me)
    return total / np.linalg.norm(total), used, wrong


def recorded(clip, seed, echoes, rng):
    """Every piece from one person's laptop has the same microphone colour, and a new spot in the room."""
    clip = fftconvolve(clip, rng.choice(echoes)[0])[:len(clip)].astype("float32")
    clip = microphone(clip, np.random.default_rng(seed))
    numbers = np.random.default_rng(rng.randrange(1 << 30))
    clip = clip + clip.std() * 10 ** (-rng.uniform(15, 30) / 20) * room_noise(len(clip), numbers)
    return (clip * 0.3 / np.abs(clip).max()).astype("float32")


if __name__ == "__main__":
    SHORT = float(sys.argv[1])
    FOLDER.mkdir(parents=True, exist_ok=True)
    rng, echoes = random.Random(0), rooms(20, seed=5)
    people = read(sys.argv[2:], limit=26)
    people = {who: clips for who, clips in people.items() if len(clips) == 26}
    names = sorted(people)
    clips, about = [], []
    for seed, who in enumerate(names):
        cut = lambda clip, seconds: clip[RATE:RATE + int(seconds * RATE)].astype("float32")
        others = [x for x in names if x != who]
        one = rng.choice(others)  # someone I often sit with, so half of the other pieces are theirs
        kinds = [("enroll", who, i) for i in (0, 1)]
        kinds += [("mine", who, i) for i in range(2, 14)]
        kinds += [("theirs", one if i % 2 else rng.choice(others), i) for i in range(2, 14)]
        kinds += [("test me", who, i) for i in range(14, 26)]
        kinds += [("test other", one if i % 2 else rng.choice(others), i) for i in range(14, 26)]
        for kind, speaker, i in kinds:
            clips.append(recorded(cut(people[speaker][i], SHORT if "test" in kind else 5), seed, echoes, rng))
            about.append((who, kind))
    prints = voiceprints(clips, "piece")
    np.savez(FOLDER / "prints.npz", prints=prints, about=np.array(about))
    print(len(names), "people,", len(clips), "pieces")
    print("| Voiceprint | I am rejected | Someone else is accepted | Pieces learned per person | Of those, someone else's |\n|" + " --- |" * 5)
    for label, sure in [("10 s enrollment only", None)] + [(f"Learns above {s}", s) for s in SURE]:
        missed = accepted = used = wrong = 0
        for who in names:
            group = lambda kind: prints[[i for i, a in enumerate(about) if a == (who, kind)]]
            mean = group("enroll").sum(0)
            mean /= np.linalg.norm(mean)
            if sure is not None:
                pieces = [(p, True) for p in group("mine")] + [(p, False) for p in group("theirs")]
                random.Random(who).shuffle(pieces)
                mean, count, bad = learn(mean, *zip(*pieces), sure)
                used, wrong = used + count, wrong + bad
            missed += (group("test me") @ mean < GATE).sum()
            accepted += (group("test other") @ mean >= GATE).sum()
        tests = 12 * len(names)
        print(f"| {label} | {100 * missed / tests:.1f}% | {100 * accepted / tests:.1f}% | "
              + ("" if sure is None else f"{used / len(names):.1f} of 24") + f" | {'' if sure is None else wrong} |")
