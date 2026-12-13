"""Transcribes only the frames the personal VAD marks as me."""
import sys
from pathlib import Path

import numpy as np
import torch

ROOT = Path(__file__).resolve().parents[2]
sys.path += [str(ROOT / "bench")]
CLIPS = sys.argv[1:] or ["me_solo", "other_solo", "both", "seat-12", "seat-9", "seat-6", "seat0", "mix0,-5", "mix1,5"]
sys.argv = sys.argv[:1]
import harness
from mixtures import HOP, enrollment
from train import OUT, PersonalVAD, features

net = PersonalVAD()
net.load_state_dict(torch.load(OUT, weights_only=True, map_location="cpu"))
net.eval()


def grow(x, size):
    """Grows active regions by half the size. A negative size shrinks them."""
    sign, size = (1, size) if size > 0 else (-1, -size)
    return sign * torch.nn.functional.max_pool1d(sign * x[None, None], size, 1, size // 2)[0, 0]


def extract(samples, voice=None):
    """Silences everything that is not me. Fills gaps under 0.6 s, then adds 0.2 s on each side."""
    with torch.no_grad():
        mine = net(features(torch.as_tensor(samples)[None]), (MINE if voice is None else voice)[None])[0].argmax(-1) == 1
    keep = np.repeat(grow(grow(grow(mine.float(), 61), -61), 41).numpy() > 0.5, HOP)
    output, count = np.zeros_like(samples), min(len(keep), len(samples))
    output[:count] = samples[:count] * keep[:count]
    return output


if __name__ == "__main__":
    MINE = enrollment(harness.load("me_enroll"))
    harness.evaluate("personal-vad", extract, CLIPS)
