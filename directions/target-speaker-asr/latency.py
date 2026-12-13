"""Wait after I stop talking, on the start of `both`. Model loading is left out, because an app keeps models loaded.

Labels can be made while I talk, so the wait is the voice check plus DiCoW. Run with nothing else running.
"""
import re
import subprocess
import sys

import soundfile as sf

sys.argv = sys.argv[:1]
import dicow_v3
import harness

audio = harness.load("both")
enroll = harness.RECORDINGS / "me_enroll.m4a"
print("| I spoke for | Labels, whole clip | Voice check | DiCoW |\n| --- | --- | --- | --- |")
for seconds in (3, 10, 30, 60):
    path = harness.RUNS / f"latency-{seconds}.wav"
    sf.write(path, audio[:seconds * harness.RATE], harness.RATE)
    notes = subprocess.run([harness.LOCKBENCH, "labels", enroll, path, "dih3", "0.4"], cwd=harness.ROOT,
                           check=True, capture_output=True, text=True).stderr
    labels, check = re.search(r"labels ([\d.]+) s, voice check ([\d.]+) s", notes).groups()
    asr = sorted(dicow_v3.transcribe(path)[1] * seconds for _ in range(4))
    print(f"| {seconds} s | {labels} s | {check} s | {asr[1]:.2f} s |", flush=True)
