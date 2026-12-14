"""Types only what I say, live. Direction E, with F learning my voice as I go.

    live/run.sh             dictate
    live/run.sh --enroll    record my voice again
    live/run.sh --forget    drop what it learned since enrollment
    live/run.sh --check     show a short script to read, and score it. They read scripts/short-b.txt
    live/run.sh --check long    the same with recording-a.txt and recording-b.txt
    live/run.sh --keep      keep this session's audio and text in recordings/sessions, including anyone else's voice
    live/run.sh --review    score the last kept session, no script needed
    live/run.sh --play a.m4a b.m4a    use recordings instead of the microphone

Everything stays in recordings/live, which Git ignores. Only the last dictation's audio is kept,
unless --keep is on.
"""
import argparse
import json
import re
import shutil
import subprocess
import sys
import time
from datetime import datetime
from pathlib import Path

parser = argparse.ArgumentParser()
parser.add_argument("--enroll", action="store_true")
parser.add_argument("--enroll-file")
parser.add_argument("--forget", action="store_true")
parser.add_argument("--check", nargs="?", const="short", choices=["short", "long"])
parser.add_argument("--keep", action="store_true")
parser.add_argument("--review", action="store_true")
parser.add_argument("--play", nargs="+", default=[])
parser.add_argument("--folder", default="recordings/live")
options = parser.parse_args()
sys.argv = sys.argv[:1]

ROOT = Path(__file__).resolve().parents[1]
SESSIONS = ROOT / "recordings/sessions"
if options.review:
    from review import review
    kept = sorted(SESSIONS.glob("*"))
    raise SystemExit(review(kept[-1]) if kept else "No kept sessions. Use --keep first.")
session = SESSIONS / datetime.now().strftime("%Y-%m-%d-%H%M%S") if options.keep else None
sys.path += [str(ROOT / "bench"), str(ROOT / "directions/target-speaker-asr")]
print("Loading...", flush=True)
import numpy as np
import soundfile as sf

import dicow_v3
import harness

SCRIPTS = [f"scripts/{'short' if options.check == 'short' else 'recording'}-{who}.txt" for who in "ab"]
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


def from_script(text):
    """True when most of the longer typed words are in either script. Their words count too, so a leak is never hidden."""
    words = lambda x: [word for word in re.findall(r"[a-z']+", x.lower()) if len(word) > 3]
    known = {word for script in SCRIPTS for word in words((ROOT / script).read_text())}
    typed = words(text)
    return bool(typed) and sum(word in known for word in typed) >= len(typed) / 2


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
             "loudness": round(heard["loudness"], 1), "speakers": heard["speakers"], "labels": said, "text": text}
    if options.check and text and not from_script(text):
        print("Not the script, not scored")
    elif options.check:
        own, leak = harness.score_text(text, *SCRIPTS)
        entry |= {"own_wer": own, "leak": leak}
        print(f"{own}% of my words wrong, {leak}% of theirs typed")
    if session:
        session.mkdir(parents=True, exist_ok=True)
        shutil.copy(FOLDER / "enroll.wav", session)
        name = session / f"{len(list(session.glob('[0-9]*.json'))) + 1:03}"
        shutil.copy(heard["audio"], name.with_suffix(".wav"))
        name.with_suffix(".json").write_text(json.dumps(entry))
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
    if options.check and not options.play:
        print("\n" + (ROOT / SCRIPTS[0]).read_text())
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
