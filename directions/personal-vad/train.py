"""Direction G: a small personal VAD. For each 10 ms it says silence, me, or someone else.

Validation uses voices it never trains on.
Overlap counts as me, because dropping my words is worse than keeping theirs.
"""
import random
import sys
from pathlib import Path

import pyarrow.parquet as pq
import torch
import torchaudio
from torch import nn

ROOT = Path(__file__).resolve().parents[2]
sys.path += [str(ROOT / "bench")]
from mixtures import HOP, RATE, TEST, Mixtures, train

DEVICE, CLASSES = "mps", 3
OUT = ROOT / "models/personal-vad.pt"
mel = torchaudio.transforms.MelSpectrogram(RATE, n_fft=512, win_length=400, hop_length=HOP, n_mels=40)


def features(audio):
    """Log-mel with a running mean removed, so recording level does not matter. Causal. [batch, samples]"""
    x = torch.log(mel(audio)[..., :-1].transpose(1, 2) + 1e-6)
    mean = torch.cumsum(x, 1) / torch.arange(1, x.shape[1] + 1, device=x.device)[:, None]
    return x - mean


class PersonalVAD(nn.Module):
    def __init__(self, voice=192, hidden=128):
        super().__init__()
        self.sound = nn.LSTM(40, hidden, batch_first=True)
        # The voiceprint scales and shifts what the first layer heard, so it cannot be ignored easily.
        self.voice = nn.Linear(voice, 2 * hidden)
        self.compare = nn.LSTM(hidden, hidden, batch_first=True)
        self.out = nn.Linear(hidden, CLASSES)

    def forward(self, x, voice):
        heard = self.sound(x)[0]
        scale, shift = self.voice(nn.functional.normalize(voice, dim=-1) * 14)[:, None].chunk(2, -1)
        return self.out(self.compare(heard * (1 + scale) + shift)[0])


if __name__ == "__main__":
    minutes, paths = float(sys.argv[1]), sys.argv[2:]
    sys.argv = sys.argv[:1]
    torch.set_num_threads(2)
    data = Mixtures(paths)
    # The first 20 people of public_pairs.py pick the best version. The rest stay unseen for the final test.
    people = sorted(set(pq.read_table(TEST, columns=["speaker_id"])["speaker_id"].to_pylist()))
    random.Random(0).shuffle(people)
    unseen = Mixtures([TEST], limit=12, room_count=10, seed=1, only=set(people[:20]))
    print(len(data.speakers), "training voices,", len(unseen.speakers), "validation voices", flush=True)
    validation = [unseen.batch(10_000 + i) for i in range(10)]
    net = PersonalVAD().to(DEVICE)
    mel.to(DEVICE)
    print(sum(p.numel() for p in net.parameters()), "parameters", flush=True)

    def loss_of(net, batch):
        # Every mix is learned twice, once with each person as me, so the voiceprint cannot be ignored.
        mix, _, label, voice, swapped, other, _ = batch
        x = features(mix).repeat(2, 1, 1)
        guess = net(x, torch.cat([voice, other])).flatten(0, 1)
        return nn.functional.cross_entropy(guess, torch.cat([label, swapped]).flatten())

    def check(net):
        hits = torch.zeros(3, 3)
        for mix, _, label, voice, *_ in validation:
            guess = net(features(mix.to(DEVICE)), voice.to(DEVICE)).argmax(-1).cpu()
            hits += torch.bincount((label * 3 + guess).flatten(), minlength=9).reshape(3, 3)
        right = 100 * hits.diag() / hits.sum(1)
        return right[1:].mean().item(), "right for silence, me, other: " + " ".join(f"{r:.1f}%" for r in right)

    train(net, loss_of, check, OUT, minutes, data)
