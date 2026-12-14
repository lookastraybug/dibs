"""How well can one short phrase be told apart by voiceprint? Own and other matches, by phrase length.

    bench/.venv/bin/python bench/phrases.py       (needs lockbench)
"""
import io
import random
from collections import defaultdict

import numpy as np
import pyarrow.parquet as pq
import soundfile as sf

import harness

RATE, LENGTHS = harness.RATE, [1, 1.5, 2, 3, 4]
folder = harness.RUNS / "phrases"
folder.mkdir(parents=True, exist_ok=True)
names, pick = [], random.Random(0)


def save(name, audio):
    sf.write(folder / f"{name}.wav", audio, RATE)
    names.append(name)


def loudest(audio, seconds):
    """A random piece that is mostly speech."""
    size, pieces = int(seconds * RATE), []
    for _ in range(6):
        start = pick.randrange(0, max(1, len(audio) - size))
        pieces.append(audio[start:start + size])
    return max(pieces, key=lambda x: np.sqrt(np.mean(x ** 2)))


people = defaultdict(list)
for source in ("librispeech-test-clean", "validation.clean"):
    for row in pq.read_table(harness.ROOT / f"bench/data/{source}.parquet").to_pylist():
        people[str(row["speaker_id"])].append(row["audio"]["bytes"])
sound = lambda data: sf.read(io.BytesIO(data), dtype="float32")[0]
for who, clips in people.items():
    clips = sorted(clips, key=len, reverse=True)[:8]
    save(f"{who}-enroll", np.concatenate([sound(x) for x in clips[:2]])[:20 * RATE])
    rest = [sound(x) for x in clips[2:]]
    for length in LENGTHS:
        for number in range(3):
            save(f"{who}-{length}-{number}", loudest(rest[number], length))

solo = {"arya": harness.load("me_solo"), "partner": harness.load("other_solo")}
save("arya-enroll", sf.read(harness.RECORDINGS / "live/enroll.wav", dtype="float32")[0])
save("arya-old", harness.load("me_enroll")[:20 * RATE])
for who, audio in solo.items():
    for length in LENGTHS:
        for number in range(12):
            save(f"{who}-{length}-{number}", loudest(audio[int(number * 5 * RATE):int((number * 5 + 6) * RATE)], length))

(folder / "list.txt").write_text("\n".join(str(folder / f"{x}.wav") for x in names))
rows = harness.lockbench("voiceprints", folder / "list.txt").splitlines()
prints = np.array([[float(x) for x in row.split()] for row in rows])
prints /= np.linalg.norm(prints, axis=1, keepdims=True)
np.savez(folder / "prints.npz", names=names, prints=prints)

at = {name: prints[i] for i, name in enumerate(names)}
everyone = list(people)
print("| Phrase | Own, lowest 1% / 5% | Other, highest 5% / 1% | " + " | ".join(f"{t}: own lost, other kept" for t in (0.2, 0.25, 0.3, 0.35, 0.4)) + " |")
for length in LENGTHS:
    own = np.array([at[f"{w}-enroll"] @ at[f"{w}-{length}-{n}"] for w in everyone for n in range(3)])
    other = np.array([at[f"{w}-enroll"] @ at[f"{v}-{length}-{n}"] for w in everyone for v in everyone if v != w for n in range(3)])
    cells = [f"{np.mean(own < t):.1%}, {np.mean(other >= t):.1%}" for t in (0.2, 0.25, 0.3, 0.35, 0.4)]
    print(f"| {length} s | {np.percentile(own, 1):.2f} / {np.percentile(own, 5):.2f} | {np.percentile(other, 95):.2f} / {np.percentile(other, 99):.2f} | " + " | ".join(cells) + " |")
for enroll in ("arya-enroll", "arya-old"):
    for length in LENGTHS:
        own = sorted(at[enroll] @ at[f"arya-{length}-{n}"] for n in range(12))
        other = sorted((at[enroll] @ at[f"partner-{length}-{n}"] for n in range(12)), reverse=True)
        print(enroll, length, "own lowest", np.round(own[:4], 2), "partner highest", np.round(other[:4], 2))
