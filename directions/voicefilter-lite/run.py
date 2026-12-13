"""Filters the clips, then transcribes them."""
import sys
from pathlib import Path

import torch

ROOT = Path(__file__).resolve().parents[2]
sys.path += [str(ROOT / "bench")]
CLIPS = sys.argv[1:] or ["me_solo", "other_solo", "both", "seat-12", "seat-9", "seat-6", "seat0", "mix0,-5", "mix1,5"]
sys.argv = sys.argv[:1]
import harness
from mixtures import enrollment
from train import OUT, VoiceFilterLite, sound, spectrum

net = VoiceFilterLite()
net.load_state_dict(torch.load(OUT, weights_only=True, map_location="cpu"))
net.eval()


def extract(samples, voice=None):
    with torch.no_grad():
        mix = spectrum(torch.as_tensor(samples)[None])
        keep = net(mix.abs(), (MINE if voice is None else voice)[None])
        return sound(mix * keep, len(samples))[0].numpy()


if __name__ == "__main__":
    MINE = enrollment(harness.load("me_enroll"))
    harness.evaluate("voicefilter-lite", extract, CLIPS)
