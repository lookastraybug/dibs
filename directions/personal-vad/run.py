"""Transcribes only the frames the personal VAD marks as me."""
import sys
from pathlib import Path

import numpy as np
import torch

ROOT = Path(__file__).resolve().parents[2]
sys.path += [str(ROOT / "bench"), str(ROOT / "directions/extraction")]
CLIPS = sys.argv[1:] or ["me_solo", "other_solo", "both", "seat-12", "seat-9", "seat-6", "seat0", "mix0,-5", "mix1,5"]
sys.argv = sys.argv[:1]
import harness
from train import HOP, RATE, PersonalVAD, features, voices

net = PersonalVAD()
net.load_state_dict(torch.load(ROOT / "models/personal-vad.pt", weights_only=True))
enrollment = harness.load("me_enroll")
voice = torch.stack(voices({"me": [enrollment[i:i + 10 * RATE] for i in range(0, 30 * RATE, 10 * RATE)]})["me"]).mean(0)


def extract(samples):
    """Silences everything that is not me. Pads by 0.2 s and fills gaps under 0.4 s."""
    with torch.no_grad():
        mine = (net(features(samples)[None], voice[None])[0].argmax(-1) == 1).float()
    smooth = nn_pool(nn_pool(mine, 61), 21, shrink=True)
    keep = np.repeat(smooth.numpy() > 0.5, HOP)
    output = np.zeros_like(samples)
    count = min(len(keep), len(samples))
    output[:count] = samples[:count] * keep[:count]
    return output


def nn_pool(x, size, shrink=False):
    """Grows active regions by half the size, or shrinks them."""
    sign = -1 if shrink else 1
    return sign * torch.nn.functional.max_pool1d(sign * x[None, None], size, 1, size // 2)[0, 0]


harness.evaluate("personal-vad", extract, CLIPS)
