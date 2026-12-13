"""Wait after I stop talking: finish the labels, check the voiceprint, then run DiCoW on what I said."""
import subprocess
import sys
import time

import soundfile as sf

sys.argv = sys.argv[:1]
import dicow_v3
import harness

audio = harness.load("both")
print("| I spoke for | Labels and voiceprint, whole clip | DiCoW | Text starts |\n| --- | --- | --- | --- |")
for seconds in (3, 5, 10, 20, 30, 60):
    path = harness.RUNS / f"latency-{seconds}.wav"
    sf.write(path, audio[:seconds * harness.RATE], harness.RATE)
    dicow_v3.transcribe(path)
    results = [dicow_v3.transcribe(path) for _ in range(5)]
    asr = sorted(factor * seconds for _, factor in results)[2]
    start = time.perf_counter()
    harness.lockbench("labels", harness.RECORDINGS / "me_enroll.m4a", path, "dih3", "0.4")
    print(f"| {seconds} s | {time.perf_counter() - start:.2f} s with model loading | {asr:.2f} s | {results[0][0][:40]} |", flush=True)
