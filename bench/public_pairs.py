"""Directions A, C, D, E and G on public voices (LibriSpeech test-clean), because my recordings have only one pair."""
import io
import random
import re
import sys
from collections import defaultdict

import numpy as np
import pyarrow.parquet as pq
import soundfile as sf

import harness

METHOD, FIRST, COUNT = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
SECONDS = [int(x) for x in sys.argv[4:]] or [10, 30, 60]  # enrollment lengths
# METHOD is gate, extraction, dicow, vad or filter. One per run, because both do not fit in GPU memory together.
sys.path += [str(harness.ROOT / "directions" / x) for x in ("extraction", "target-speaker-asr")]
sys.argv = [sys.argv[0]]
if METHOD == "dicow":
    import dicow_v3
elif METHOD == "extraction":
    sys.argv += ["--device", "mps", "--hop", "1", "--history", "3", "--ahead", "0.25"]
    import wesep_bsrnn
elif METHOD in ("vad", "filter"):
    sys.path.insert(0, str(harness.ROOT / "directions" / {"vad": "personal-vad", "filter": "voicefilter-lite"}[METHOD]))
    import run as ours
    from mixtures import enrollment as voice_of

LEVELS = [-10, 0]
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


for number in range(FIRST, FIRST + COUNT):
    me, them = order[number], order[(number + 1) % len(order)]
    # The second longest utterance is the test. Enrollment uses the others, longest first.
    mine = sorted(speakers[me], key=lambda x: -len(x[0]))
    my_audio, my_text = mine.pop(1)
    enrollment = np.concatenate([audio for audio, _ in mine])
    their_audio, their_text = min(speakers[them], key=lambda x: abs(len(x[0]) - len(my_audio)))
    base = folder / f"{number:02}"
    scripts = [f"{base}-mine.txt", f"{base}-theirs.txt"]
    for path, text in zip(scripts, (my_text, their_text)):
        open(path, "w").write(text)
    clips = {"me alone": my_audio, "other alone": harness.from_seat(their_audio)}
    clips |= {f"overlap {level} dB": harness.overlay(my_audio, harness.from_seat(their_audio), level) for level in LEVELS}
    for seconds in SECONDS:
        enroll = enrollment[:seconds * harness.RATE]
        enroll_path = f"{base}-enroll{seconds}.wav"
        sf.write(enroll_path, enroll, harness.RATE)
        for clip, audio in clips.items():
            name = f"public/{number:02}-{clip}-{METHOD}{seconds}".replace(" ", "_")
            if METHOD == "dicow":
                path, out = f"{base}-{clip}.wav".replace(" ", "_"), harness.RUNS / f"{name}.txt"
                sf.write(path, audio, harness.RATE)
                out.write_text(dicow_v3.transcribe(path, enroll_path)[0])
                add((clip, "E", seconds), out, *scripts)
                continue
            if METHOD in ("vad", "filter"):
                filtered = ours.extract(audio, voice_of(enroll))
                letter = {"vad": "G", "filter": "D"}[METHOD]
                for label, threshold in {letter: -1, f"{letter} + gate": 0.5}.items():
                    harness.transcribe(filtered, threshold, name, enroll_path, scripts)
                    add((clip, label, seconds), harness.RUNS / f"{name}.txt", *scripts)
                continue
            versions = {"A": audio} if METHOD == "gate" else {"C + gate": wesep_bsrnn.extract(audio, enroll)}
            if METHOD == "gate" and seconds == SECONDS[0]:
                harness.transcribe(audio, -1, name + "-none", enroll_path, scripts)
                add((clip, "Parakeet only", ""), harness.RUNS / f"{name}-none.txt", *scripts)
            for label, samples in versions.items():
                harness.transcribe(samples, 0.5, name, enroll_path, scripts)
                add((clip, label, seconds), harness.RUNS / f"{name}.txt", *scripts)

print("| Clip | Method | Enrollment | Own WER | Leak |\n| --- | --- | --- | --- | --- |")
for (clip, label, seconds), (errors, own, leaked, others) in sorted(totals.items(), key=lambda x: (x[0][0], x[0][1], x[0][2] or 0)):
    length = f"{seconds} s" if seconds else ""
    print(f"| {clip} | {label} | {length} | {100 * errors / own:.1f}% | {100 * leaked / others:.1f}% |")
