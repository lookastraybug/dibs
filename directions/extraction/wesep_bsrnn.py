"""Direction C with WeSep 2024's BSRNN + ECAPA checkpoint. Offline model: it sees the whole piece at once."""
import argparse
import importlib.util
import sys
import types
from pathlib import Path

import torch

ROOT = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT / "bench"), str(ROOT / "bench/vendor/wesep")]
import harness

# Skip WeSpeaker's command-line tools, which need packages the model does not.
package = types.ModuleType("wespeaker")
package.__path__ = importlib.util.find_spec("wespeaker").submodule_search_locations
sys.modules["wespeaker"] = package

from wesep.utils import checkpoint
# WeSep names tensor types as strings, which PyTorch does not support on Apple GPUs.
tensor_type = torch.Tensor.type
torch.Tensor.type = lambda self, kind=None, **k: (
    self.to(torch.float32) if kind == "torch.mps.FloatTensor" else tensor_type(self, *([kind] if kind else []), **k))
# Load weights only, so the checkpoint cannot run code.
load = torch.load
checkpoint.torch.load = lambda *a, **k: load(*a, **{**k, "weights_only": True})
from wesep.cli.extractor import Extractor

parser = argparse.ArgumentParser()
parser.add_argument("--device", default="cpu")
parser.add_argument("--hop", type=float, default=0, help="seconds of new audio per step, 0 for the whole clip at once")
parser.add_argument("--history", type=float, default=0, help="seconds of past audio shown again at each step")
parser.add_argument("--ahead", type=float, default=0, help="seconds of future audio to wait for")
parser.add_argument("--enroll", default="me_enroll")
parser.add_argument("--clips", nargs="*")
options = parser.parse_args()

model = Extractor(str(ROOT / "models/wesep"))
model.set_device(options.device)
model.set_output_norm(False)


def extract(mixture, voice=None):
    voice = torch.from_numpy(harness.load(options.enroll) if voice is None else voice)[None]
    hop, history, ahead = (int(x * harness.RATE) for x in (options.hop, options.history, options.ahead))
    hop = hop or len(mixture)
    pieces = []
    for start in range(0, len(mixture), hop):
        end = min(start + hop, len(mixture))
        begin = max(0, start - history)
        window = torch.from_numpy(mixture[begin:end + ahead])[None]
        output = model.extract_speech_from_pcm(window, harness.RATE, voice, harness.RATE)[0]
        if options.device == "mps":
            torch.mps.empty_cache()  # cached memory grows with every new window length
        pieces.append(output[start - begin:end - begin])
    return torch.cat(pieces).numpy()


if __name__ == "__main__":
    extract(harness.load("both")[:harness.RATE * 5])  # warm up
    harness.evaluate(
        f"wesep-{options.device}-{options.hop:g}-{options.history:g}-{options.ahead:g}-{options.enroll}", extract, options.clips)
