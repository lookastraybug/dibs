"""Runs the same clips and speaker labels through the Python and the Swift version, one after the other.

    LOCKBENCH=... bench/.venv/bin/python directions/native-port/compare.py <dicow-native> [public pairs] [model folder]
"""
import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "bench"))
import harness

program, pairs = sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 20
folder = harness.RUNS / "native"
folder.mkdir(parents=True, exist_ok=True)
jobs = []  # group, clip, enrollment, my words, their words
take = harness.RECORDINGS / "sessions/2026-12-14-094117"
for name in harness.CLIPS + ["seat0", "seat-6", "seat-12"]:
    harness.load(name)
    jobs.append(("recordings", harness.RUNS / "clips" / f"{name}.wav", harness.RECORDINGS / "me_enroll.m4a", "scripts/recording-a.txt", "scripts/recording-b.txt"))
jobs += [("real takes", take / f"00{n}.wav", None, None, None) for n in range(1, 6)]
for number in range(20, 20 + pairs):  # the pairs kept with 10 s of enrollment
    base = harness.RUNS / "public" / f"{number:02}"
    for clip in ("me_alone", "overlap_0_dB", "overlap_-10_dB"):
        if Path(f"{base}-{clip}.wav").exists():
            jobs.append((f"public, {clip.replace('_', ' ')}", f"{base}-{clip}.wav", f"{base}-enroll10.wav", f"{base}-mine.txt", f"{base}-theirs.txt"))

requests = []
for _, clip, enroll, *_ in jobs:
    saved = folder / f"{Path(clip).stem}.labels.json"
    if not saved.exists():
        if enroll is None:
            labels = json.loads(Path(clip).with_suffix(".json").read_text())["labels"]
        else:
            labels = [(w, float(a), float(b)) for w, a, b in (x.split() for x in harness.lockbench("labels", enroll, clip, "dih3").splitlines())]
        saved.write_text(json.dumps(labels))
    requests.append(json.dumps({"audio": str(clip), "labels": json.loads(saved.read_text())}))


def run(command):
    done = subprocess.run(command, input="\n".join(requests) + "\n", capture_output=True, text=True, cwd=ROOT)
    answers = [json.loads(line) for line in done.stdout.splitlines()][1:]
    assert len(answers) == len(jobs), done.stderr[-2000:]
    return answers


python = folder / "python.json"
if not python.exists() or len(json.loads(python.read_text())) != len(jobs):
    python.write_text(json.dumps(run([sys.executable, "directions/native-port/python_version.py"])))
python, swift = json.loads(python.read_text()), run([program, sys.argv[3] if len(sys.argv) > 3 else "models/dicow-mlx"])

totals, same = {}, {}
for job, old, new in zip(jobs, python, swift):
    group, clip, _, mine, theirs = job
    same.setdefault(group, []).append(old["text"] == new["text"])
    if old["text"] != new["text"]:
        print(f"\n{Path(clip).stem}\n  Python: {old['text']}\n  Swift:  {new['text']}")
    if mine is None or (group == "recordings" and "other_solo" in str(clip)):
        continue
    for label, answer in (("Python", old), ("Swift", new)):
        (folder / "score.txt").write_text(answer["text"])
        row = [int(x) for pair in re.findall(r"\((\d+)/(\d+)\)", harness.lockbench("score", folder / "score.txt", mine, theirs)) for x in pair]
        total = totals.setdefault((group, label), [0] * 4)
        totals[group, label] = [a + b for a, b in zip(total, row)]
print("\n| Clips | Same text | Own WER, Python | Own WER, Swift | Leak, Python | Leak, Swift |\n| --- | --- | --- | --- | --- | --- |")
for group, equal in same.items():
    cells = ["", "", "", ""]
    if (group, "Swift") in totals:
        (a, b, c, d), (e, f, g, h) = totals[group, "Python"], totals[group, "Swift"]
        cells = [f"{a / b:.1%}", f"{e / f:.1%}", f"{c / d:.1%}", f"{g / h:.1%}"]
    print(f"| {group} | {sum(equal)} of {len(equal)} | " + " | ".join(cells) + " |")
print(f"\nSwift: {sum(x['seconds'] for x in swift):.1f} s in total, at most {max(x['memory'] for x in swift):.1f} GB of GPU memory")
