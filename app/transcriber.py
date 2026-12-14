"""Turns dictations into text for the app. It reads one JSON line per dictation on stdin and answers with one on stdout.

    {"audio": "clip.wav", "labels": [["me", 0.5, 2.1], ["other", 1.0, 3.0]]}  ->  {"text": "..."}

It opens no network port, and stops when the app closes the pipe.
"""
import json
import os
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path += [str(ROOT / "bench"), str(ROOT / "directions/target-speaker-asr")]
os.environ["HF_HUB_OFFLINE"] = "1"

# Only answers may reach stdout, whatever the libraries print.
answers = os.fdopen(os.dup(1), "w", buffering=1)
os.dup2(2, 1)

import numpy as np
import soundfile as sf

import dicow_v3

# The first run is slow, so do it before it matters.
with tempfile.TemporaryDirectory() as folder:
    warm = Path(folder) / "warm-up.wav"
    sf.write(warm, np.random.default_rng(0).normal(0, 0.01, 48_000), 16_000)
    dicow_v3.transcribe(warm, said=[("me", 0.5, 2.5)])
print(json.dumps({"ready": True}), file=answers)

for line in sys.stdin:
    try:
        request = json.loads(line)
        answer = {"text": dicow_v3.transcribe(request["audio"], said=[tuple(x) for x in request["labels"]])[0]}
    except Exception as problem:
        answer = {"error": f"{type(problem).__name__}: {problem}"}
    print(json.dumps(answer), file=answers)
