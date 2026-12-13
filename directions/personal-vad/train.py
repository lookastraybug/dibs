"""Direction G: a small personal VAD. For each 10 ms it says silence, me, or someone else.

Trained on LibriSpeech mixes made on the fly. Validation uses speakers it never trains on.
Overlap counts as me, because dropping my words is worse than keeping theirs.
"""
import io
import random
import sys
import time
from collections import defaultdict
from pathlib import Path

import numpy as np
import pyarrow.parquet as pq
import soundfile as sf
import torch
import torchaudio
from torch import nn

ROOT = Path(__file__).resolve().parents[2]
sys.path += [str(ROOT / "bench"), str(ROOT / "directions/extraction")]
RATE, HOP, CLASSES = 16_000, 160, 3
DEVICE = "mps"
OUT = ROOT / "models/personal-vad.pt"

mel = torchaudio.transforms.MelSpectrogram(RATE, n_fft=512, win_length=400, hop_length=HOP, n_mels=40)


def features(audio):
    """Log-mel with a running mean removed, so recording level does not matter. Causal."""
    x = torch.log(mel(torch.as_tensor(audio))[:, :-1].T + 1e-6)
    mean = torch.cumsum(x, 0) / torch.arange(1, len(x) + 1)[:, None]
    return x - mean


def speech(audio):
    """Frames within 35 dB of the clip's loud parts count as speech. Only valid on clean recordings."""
    frames = audio[:len(audio) // HOP * HOP].reshape(-1, HOP)
    level = 10 * np.log10((frames ** 2).mean(1) + 1e-10)
    level = np.convolve(level, np.ones(5) / 5, "same")
    return level > np.percentile(level, 95) - 35


class PersonalVAD(nn.Module):
    def __init__(self, voice=192, hidden=64):
        super().__init__()
        self.voice = nn.Linear(voice, 64)
        self.lstm = nn.LSTM(40 + 64, hidden, 2, batch_first=True)
        self.out = nn.Linear(hidden, CLASSES)

    def forward(self, x, voice):
        v = torch.tanh(self.voice(nn.functional.normalize(voice, dim=-1)))
        return self.out(self.lstm(torch.cat([x, v[:, None].expand(-1, x.shape[1], -1)], -1))[0])


def read(paths, limit=None):
    speakers = defaultdict(list)
    for path in paths:
        for batch in pq.ParquetFile(path).iter_batches(64, columns=["audio", "speaker_id"]):
            for row in batch.to_pylist():
                if limit is None or len(speakers[row["speaker_id"]]) < limit:
                    speakers[row["speaker_id"]].append(sf.read(io.BytesIO(row["audio"]["bytes"]), dtype="float32")[0])
    return speakers


def voices(speakers):
    """One voiceprint per utterance, from the speaker model inside WeSep."""
    from wesep_bsrnn import model
    encoder = model.model.spk_model
    result = {}
    with torch.no_grad():
        for who, clips in speakers.items():
            result[who] = []
            for clip in clips:
                fbank = model.compute_fbank(torch.from_numpy(clip[:10 * RATE])[None], RATE)[None].to(model.device)
                output = encoder(fbank)
                output = output[-1] if isinstance(output, tuple) else output
                result[who].append(output[0].cpu())
    return result


def example(speakers, prints, rng, seconds=10):
    me, other = rng.sample(sorted(speakers), 2)
    size = seconds * RATE
    audio, mine, theirs = np.zeros(size, "float32"), np.zeros(size // HOP, bool), np.zeros(size // HOP, bool)
    for who, active, gain in ((me, mine, 0), (other, theirs, rng.uniform(-15, 5))):
        if rng.random() < 0.15:
            continue  # one of us stays silent
        clip = rng.choice(speakers[who])
        clip = clip / (np.sqrt((clip ** 2).mean()) + 1e-6) * 0.05 * 10 ** (gain / 20)
        start = rng.randrange(0, size // 2) // HOP * HOP
        piece = clip[:size - start]
        audio[start:start + len(piece)] += piece
        frames = speech(piece)
        active[start // HOP:start // HOP + len(frames)] = frames
    audio += np.random.default_rng(rng.randrange(1 << 30)).normal(0, 10 ** rng.uniform(-4.5, -2.7), size).astype("float32")
    label = np.where(mine, 1, np.where(theirs, 2, 0))
    return features(audio * 10 ** rng.uniform(-1, 0.5)), rng.choice(prints[me]), torch.from_numpy(label)


def batch(*arguments, size=32):
    return [torch.stack(x) for x in zip(*(example(*arguments) for _ in range(size)))]


if __name__ == "__main__":
    minutes = float(sys.argv[1])
    paths = sys.argv[2:]
    sys.argv = sys.argv[:1]
    train = read(paths)
    prints = voices(train)
    test = read([ROOT / "bench/data/librispeech-test-clean.parquet"], limit=20)
    test_prints = voices(test)
    print(len(train), "training speakers,", len(test), "validation speakers", flush=True)
    rng = random.Random(0)
    validation = [batch(test, test_prints, random.Random(i)) for i in range(10)]
    net = PersonalVAD().to(DEVICE)
    print(sum(p.numel() for p in net.parameters()), "parameters")
    optimizer = torch.optim.AdamW(net.parameters(), 2e-3)
    start, step = time.time(), 0
    while (elapsed := (time.time() - start) / 60) < minutes:
        for group in optimizer.param_groups:
            group["lr"] = 2e-3 * (1 - 0.95 * elapsed / minutes)
        x, voice, label = (t.to(DEVICE) for t in batch(train, prints, rng))
        loss = nn.functional.cross_entropy(net(x, voice).flatten(0, 1), label.flatten())
        optimizer.zero_grad()
        loss.backward()
        nn.utils.clip_grad_norm_(net.parameters(), 1)
        optimizer.step()
        step += 1
        if step % 200 == 0:
            with torch.no_grad():
                hits = torch.zeros(3, 3)
                for x, voice, label in validation:
                    guess = net(x.to(DEVICE), voice.to(DEVICE)).argmax(-1).cpu()
                    hits += torch.bincount((label * 3 + guess).flatten(), minlength=9).reshape(3, 3)
            recall = hits.diag() / hits.sum(1)
            print(f"{elapsed:.1f} min, step {step}, loss {loss.item():.3f}, right for silence, me, other: "
                  + " ".join(f"{100 * r:.1f}%" for r in recall), flush=True)
            torch.save(net.state_dict(), OUT)
