"""Compares rules for deciding which labelled speaker is me, on the scores saved by picking.py.

    python bench/picking_rules.py tune unseen
"""
import json
import sys
from itertools import product
from pathlib import Path

FOLDER = Path(__file__).resolve().parent / "runs" / "picking"
KINDS = ["me alone", "-10 dB", "0 dB", "other alone"]


def best(slots):
    return max((s for s in slots if s["match"] is not None), key=lambda s: s["match"], default=None)


def one_clue(slots):
    """Best match over 0.4, plus the linked speaker when there is too little audio to check."""
    top = best(slots)
    return [s for s in slots if s["linked"] and s["match"] is None or s is top and s["match"] >= 0.4]


def two_clues(linked, alone):
    """The linked speaker needs a match of `linked`. Anyone else must be the best match and reach `alone`."""
    def rule(slots):
        top = best(slots)
        return [s for s in slots if s["linked"] and (s["match"] is None or s["match"] >= linked)
                or s is top and s["match"] >= alone]
    return rule


RULES = {"LS-EEND's link only": lambda slots: [s for s in slots if s["linked"]],
         "best match 0.4": one_clue,
         **{f"two clues {a}/{b}": two_clues(a, b) for a in (0.2, 0.3, 0.4) for b in (0.5, 0.6, 0.7)}}


def who_is_who(slots, mine, theirs):
    """Marks the labels that belong to the other person, choosing the split that fits both people's timing best."""
    def fit(slot, shared, spoken):
        return slot[shared] / max(slot["seconds"] + spoken - slot[shared], 0.1)
    splits = [s for s in product([False, True], repeat=len(slots)) if len(slots) < 2 or len(set(s)) == 2]
    chosen = max(splits, key=lambda split: sum(
        fit(s, "with_other", theirs) if other else fit(s, "with_me", mine) for s, other in zip(slots, split)))
    for slot, other in zip(slots, chosen):
        slot["wrong"] = other


for name in sys.argv[1:]:
    rows = json.loads((FOLDER / f"{name}.json").read_text())
    # How long the other person speaks, as labelled when they are alone.
    theirs = {r["pair"]: sum(s["with_other"] for s in r["slots"]) for r in rows if r["kind"] == "other alone"}
    for row in rows:
        if "alone" in row["kind"]:
            for slot in row["slots"]:
                slot["wrong"] = row["kind"] == "other alone"
        else:
            who_is_who(row["slots"], row["my_seconds"], theirs[row["pair"]])
    print(f"\n{name}: {len(rows) // 4} people. Clips where most of me was missed / someone else was picked")
    print("| Rule | " + " | ".join(KINDS) + " |\n|" + " --- |" * 5)
    for label, rule in RULES.items():
        cells = []
        for kind in KINDS:
            clips = [r for r in rows if r["kind"] == kind]
            missed = sum(sum(s["with_me"] for s in rule(r["slots"]) if not s["wrong"]) < r["my_seconds"] / 2 for r in clips)
            cells.append(("" if kind == "other alone" else f"{missed} / ") + str(sum(any(s["wrong"] for s in rule(r["slots"])) for r in clips)))
        print(f"| {label} | " + " | ".join(cells) + " |")
