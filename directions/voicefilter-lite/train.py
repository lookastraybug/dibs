"""Direction D: a small live filter that keeps my voice, in the style of Google's VoiceFilter-Lite.

It turns down the parts of the sound that are not me, 10 ms at a time, without looking ahead.
Google filters the recognizer's own features. This filters the sound, so any recognizer can follow it.
"""
import sys
from pathlib import Path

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


if __name__ == "__main__":
    minutes, paths = float(sys.argv[1]), sys.argv[2:]
    sys.argv = sys.argv[:1]
    data = Mixtures(paths)
    unseen = Mixtures([TEST], limit=12, room_count=10, seed=1)
    print(len(data.speakers), "training voices,", len(unseen.speakers), "validation voices", flush=True)
    validation = [unseen.batch(10_000 + i, 16) for i in range(10)]
    net = VoiceFilterLite().to(DEVICE)
    print(sum(p.numel() for p in net.parameters()), "parameters", flush=True)

    def loss_of(net, batch):
        mix, mine, _, voice, *_ = batch
        return difference(net, mix, mine, voice)

    def check(net):
        loss = sum(difference(net, mix.to(DEVICE), mine.to(DEVICE), voice.to(DEVICE)).item()
                   for mix, mine, _, voice, *_ in validation) / len(validation)
        return -loss, f"unseen voices {loss:.4f}"

    train(net, loss_of, check, OUT, minutes, data, rate=1e-3)
