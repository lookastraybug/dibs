"""Direction D: a small live filter that keeps my voice, in the style of Google's VoiceFilter-Lite.

It turns down the parts of the sound that are not me, 10 ms at a time, without looking ahead.
Google filters the recognizer's own features. This filters the sound, so any recognizer can follow it.
"""
import random
import sys
from pathlib import Path

import pyarrow.parquet as pq
import torch
from torch import nn

ROOT = Path(__file__).resolve().parents[2]
sys.path += [str(ROOT / "bench")]
from mixtures import HOP, TEST, Mixtures, train

DEVICE, SIZE = "mps", 512
OUT = ROOT / "models/voicefilter-lite.pt"


def spectrum(audio):
    return torch.stft(audio, SIZE, HOP, window=torch.hann_window(SIZE, device=audio.device), return_complex=True)


def sound(values, length):
    return torch.istft(values, SIZE, HOP, window=torch.hann_window(SIZE, device=values.device), length=length)


class VoiceFilterLite(nn.Module):
    def __init__(self, voice=192, hidden=320):
        super().__init__()
        self.sound = nn.LSTM(SIZE // 2 + 1, hidden, batch_first=True)
        self.voice = nn.Linear(voice, 2 * hidden)
        self.compare = nn.LSTM(hidden, hidden, 2, batch_first=True)
        self.out = nn.Linear(hidden, SIZE // 2 + 1)

    def forward(self, size, voice):
        """Share of each frequency to keep. `size` is the spectrum's magnitude, [batch, frequency, time]."""
        x = size.transpose(1, 2) ** 0.3
        count = torch.arange(1, x.shape[1] + 1, device=x.device)[:, None]
        x = x / (torch.cumsum(x.mean(2, keepdim=True), 1) / count + 1e-4)
        heard = self.sound(x)[0]
        scale, shift = self.voice(nn.functional.normalize(voice, dim=-1) * 14)[:, None].chunk(2, -1)
        return torch.sigmoid(self.out(self.compare(heard * (1 + scale) + shift)[0])).transpose(1, 2)


def difference(net, mix, mine, voice):
    """Removing too much of me costs three times as much as leaving the other person in."""
    size = spectrum(mix).abs()
    level = (size ** 0.3).mean((1, 2), keepdim=True) + 1e-4
    gap = (spectrum(mine).abs() ** 0.3 - (size * net(size, voice) + 1e-8) ** 0.3) / level
    return (torch.where(gap > 0, 3.0, 1.0) * gap ** 2).mean()


def keep_all(size, voice):
    """Does nothing, for comparison."""
    return torch.ones_like(size)


if __name__ == "__main__":
    # Add --resume to continue from the saved version, at a lower learning rate.
    resume = "--resume" in sys.argv
    minutes, *paths = [x for x in sys.argv[1:] if x != "--resume"]
    sys.argv = sys.argv[:1]
    torch.set_num_threads(2)
    data = Mixtures(paths, limit=16, realistic=True, seed=100 if resume else 0)
    # The first 20 people of public_pairs.py pick the best version. The rest stay unseen for the final test.
    people = sorted(set(pq.read_table(TEST, columns=["speaker_id"])["speaker_id"].to_pylist()))
    random.Random(0).shuffle(people)
    unseen = Mixtures([TEST], limit=12, room_count=10, seed=1, only=set(people[:20]), realistic=True)
    print(len(data.speakers), "training voices,", len(unseen.speakers), "validation voices", flush=True)
    validation = [unseen.batch(10_000 + i, 16) for i in range(10)]
    net = VoiceFilterLite().to(DEVICE)
    if resume:
        net.load_state_dict(torch.load(OUT, weights_only=True))
    print(sum(p.numel() for p in net.parameters()), "parameters", flush=True)

    def loss_of(net, batch):
        # Every mix is learned twice, once with each person as me, so the voiceprint cannot be ignored.
        mix, mine, _, voice, _, other, theirs = batch
        return difference(net, mix.repeat(2, 1), torch.cat([mine, theirs]), torch.cat([voice, other]))

    def check(net):
        loss = sum(difference(net, mix.to(DEVICE), mine.to(DEVICE), voice.to(DEVICE)).item()
                   for mix, mine, _, voice, *_ in validation) / len(validation)
        return -loss, f"error on unseen voices {100 * loss / untouched:.1f}% of doing nothing"

    untouched = sum(difference(keep_all, mix, mine, voice).item() for mix, mine, _, voice, *_ in validation) / len(validation)
    train(net, loss_of, check, OUT, float(minutes), data, rate=3e-4 if resume else 1e-3)
