"""Direction F on my recordings: 10 s of me_enroll, learning from the first half of the solo clips, tested on the second half."""
import numpy as np

import simulate
from simulate import GATE, RATE, SURE, harness, learn, voiceprints

simulate.FOLDER.mkdir(parents=True, exist_ok=True)


def pieces(name, seconds):
    audio = harness.load(name)
    size = int(seconds * RATE)
    cuts = [audio[i:i + size] for i in range(0, len(audio) - size + 1, size)]
    return voiceprints([c for c in cuts if c.std() > 0.3 * audio.std()], name)


start = voiceprints([harness.load("me_enroll")[:10 * RATE]], "start")[0]
long = {name: pieces(name, 3) for name in ("me_solo", "other_solo")}
half = {name: len(p) // 2 for name, p in long.items()}
print("| Voiceprint | Test piece | My match, lowest and average | Their match, average and highest | I am rejected | They are accepted |\n|" + " --- |" * 6)
for label, sure in [("10 s enrollment only", None)] + [(f"Learns above {s}", s) for s in SURE]:
    mean, note = start, ""
    if sure is not None:
        mixed = [x for pair in zip(long["me_solo"][:half["me_solo"]], long["other_solo"][:half["other_solo"]]) for x in pair]
        mean, used, wrong = learn(start, mixed, [i % 2 == 0 for i in range(len(mixed))], sure)
        note = f", {used} learned, {wrong} theirs"
    for seconds in (3, 1.5):
        me, them = (pieces(n, seconds) for n in ("me_solo", "other_solo"))
        me, them = me[len(me) // 2:] @ mean, them[len(them) // 2:] @ mean
        print(f"| {label}{note} | {seconds} s | {me.min():.2f}, {me.mean():.2f} | {them.mean():.2f}, {them.max():.2f} "
              f"| {(me < GATE).sum()} of {len(me)} | {(them >= GATE).sum()} of {len(them)} |")
