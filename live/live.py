"""Types only what I say, live. Direction E, with F learning my voice as I go.

    live/run.sh             dictate
    live/run.sh --enroll    record my voice again
    live/run.sh --forget    drop what it learned since enrollment
    live/run.sh --check     also score against scripts/recording-a.txt (me) and recording-b.txt (them)
    live/run.sh --play a.m4a b.m4a    use recordings instead of the microphone

Everything stays in recordings/live, which Git ignores. Only the last dictation's audio is kept.
"""
import argparse
import json
import subprocess
import sys
import time
from datetime import datetime
from pathlib import Path

parser = argparse.ArgumentParser()
parser.add_argument("--enroll", action="store_true")
parser.add_argument("--enroll-file")
parser.add_argument("--forget", action="store_true")
parser.add_argument("--check", action="store_true")
parser.add_argument("--play", nargs="+", default=[])
parser.add_argument("--folder", default="recordings/live")
options = parser.parse_args()
sys.argv = sys.argv[:1]

ROOT = Path(__file__).resolve().parents[1]
sys.path += [str(ROOT / "bench"), str(ROOT / "directions/target-speaker-asr")]
print("Loading...", flush=True)
import numpy as np
import soundfile as sf

import dicow_v3
import harness

FOLDER = ROOT / options.folder
FOLDER.mkdir(parents=True, exist_ok=True)
listener = subprocess.Popen([ROOT / ".build/release/locklive", FOLDER], cwd=ROOT, text=True, bufsize=1,
                            stdin=subprocess.PIPE, stdout=subprocess.PIPE)


def hear(*wanted):
    """The next answer from locklive. Problems are raised with its own words."""
    for line in listener.stdout:
        message = json.loads(line)
        if message["event"] == "error":
            raise RuntimeError(message["message"])
        if message["event"] in wanted:
            return message
    raise SystemExit("The listener stopped. Run swift build -c release --disable-keychain, then try again.")


def ask(command, *wanted):
    listener.stdin.write(command + "\n")
    return hear(*wanted)


def enroll():
    while True:
        input("\nPress Enter, then read anything out loud for 10 seconds, with nobody else talking. ")
        try:
            ask("enroll 10", "recording")
            print("Recording...", flush=True)
            return hear("ready")
        except RuntimeError as problem:
            print(problem)


def dictation(heard, stopped):
    """Turns one dictation into text, then prints and logs it."""
    start = time.perf_counter()
    said = [tuple(label) for label in heard["labels"]]
    text = dicow_v3.transcribe(heard["audio"], said=said)[0] if any(who == "me" for who, *_ in said) else ""
    done = time.perf_counter()
    print(f"\n{text or 'Nothing typed.'}\n{done - stopped:.1f} s")
    entry = {"at": datetime.now().isoformat(timespec="seconds"), "spoke": round(heard["seconds"], 2),
             "wait": round(done - stopped, 3), "dicow": round(done - start, 3),
             **{name: round(value, 3) for name, value in heard["timings"].items()},
             "loudness": round(heard["loudness"], 1), "speakers": heard["speakers"], "text": text}
    if options.check:
        own, leak = harness.score_text(text)
        entry |= {"own_wer": own, "leak": leak}
        print(f"{own}% of my words wrong, {leak}% of theirs typed")
    with open(FOLDER / "log.jsonl", "a") as log:
        log.write(json.dumps(entry) + "\n")


# The first run is slow, so do it before it matters.
warm = FOLDER / "warm-up.wav"
sf.write(warm, np.random.default_rng(0).normal(0, 0.01, 3 * harness.RATE), harness.RATE)
dicow_v3.transcribe(warm, said=[("me", 0.5, 2.5)])
warm.unlink()
state = hear("ready")

try:
    if options.enroll_file:
        state = ask(f"enroll-file {options.enroll_file}", "ready")
    elif options.enroll or not state["enrolled"]:
        state = enroll()
    if options.forget:
        state = ask("forget", "ready")
        print("Back to the original enrollment.")
    for clip in options.play:
        print(f"\nPlaying {clip}", flush=True)
        # locklive answers as soon as the clip ends and the labels are done, so add those steps back.
        heard = ask(f"play {clip}", "heard")
        dictation(heard, time.perf_counter() - sum(heard["timings"][x] for x in ("labels_finish", "voice_check", "save")))
        hear("ready")
    while not options.play:
        if input("\nEnter to talk, q to quit. ").strip().lower() == "q":
            break
        try:
            ask("start", "recording")
            input("Listening. Enter to stop. ")
            stopped = time.perf_counter()
            dictation(ask("stop", "heard"), stopped)
            hear("ready")
        except RuntimeError as problem:
            print(problem)
except (KeyboardInterrupt, EOFError):
    print()
finally:
    listener.stdin.close()
    listener.wait(5)
