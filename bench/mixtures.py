"""Training mixes for the small models we train ourselves (directions D and G).

Two LibriSpeech voices in a simulated room, with me close to the MacBook and the other person further away.
Speed changes give each voice three versions, because the models need many different voices.
"""
import io
import random
import sys
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np
import pyarrow.parquet as pq
import soundfile as sf
import torch
from scipy.signal import fftconvolve, resample_poly

ROOT = Path(__file__).resolve().parent.parent
sys.path += [str(ROOT / "bench"), str(ROOT / "directions/extraction")]
TEST = ROOT / "bench/data/librispeech-test-clean.parquet"
RATE, HOP = 16_000, 160
SPEEDS = {"slow": (10, 9), "same": (1, 1), "fast": (9, 10)}


def read(paths, limit=24, only=None):
    """Clean clips of 6 s or more by speaker. `only` keeps a chosen set of people."""
    speakers = defaultdict(list)
    for path in paths:
        for batch in pq.ParquetFile(path).iter_batches(32, columns=["audio", "speaker_id"]):
            for row in batch.to_pylist():
                if only and row["speaker_id"] not in only:
                    continue
                clips = speakers[row["speaker_id"]]
                if len(clips) < limit:
                    clip = sf.read(io.BytesIO(row["audio"]["bytes"]), dtype="float32")[0]
                    if len(clip) >= 6 * RATE:
                        clips.append(clip.astype("float16"))
    return {who: clips for who, clips in speakers.items() if len(clips) >= 4}


def voiceprint(audio):
    """The 192-number voiceprint from the speaker model inside WeSep. Uses the first 10 s."""
    from wesep_bsrnn import model
    with torch.no_grad():
        fbank = model.compute_fbank(torch.from_numpy(np.asarray(audio[:10 * RATE], "float32"))[None], RATE)[None]
        output = model.model.spk_model(fbank.to(model.device))
    return (output[-1] if isinstance(output, tuple) else output)[0].cpu()


def enrollment(audio):
    """Average voiceprint over 10 s pieces."""
    pieces = [audio[i:i + 10 * RATE] for i in range(0, max(1, len(audio) - 5 * RATE), 10 * RATE)]
    return torch.stack([torch.nn.functional.normalize(voiceprint(p), dim=0) for p in pieces]).mean(0)


def rooms(count, seed=0):
    """Pairs of room echoes: one for me at 0.3 to 0.8 m, one for someone 1 to 2.5 m away."""
    import pyroomacoustics as pra
    rng = np.random.default_rng(seed)
    result = []
    for _ in range(count):
        size = rng.uniform([3, 3, 2.4], [6, 6, 3])
        absorption, order = pra.inverse_sabine(rng.uniform(0.25, 0.6), size)
        room = pra.ShoeBox(size, fs=RATE, materials=pra.Material(absorption), max_order=min(order, 20))
        microphone = np.array([size[0] / 2, size[1] / 2, 0.9])
        for low, high in ((0.3, 0.8), (1, 2.5)):
            angle, distance = rng.uniform(0, 2 * np.pi), rng.uniform(low, high)
            spot = microphone + [distance * np.cos(angle), distance * np.sin(angle), rng.uniform(0.1, 0.5)]
            room.add_source(np.clip(spot, 0.2, size - 0.2))
        room.add_microphone(microphone)
        room.compute_rir()
        pair = []
        for echo in room.rir[0]:
            echo = np.asarray(echo, "float32")
            start = int(np.abs(echo).argmax())
            pair.append(echo[max(0, start - 8):start + RATE // 2] / np.sqrt((echo ** 2).sum()))
        result.append(pair)
    return result


def microphone(audio, rng):
    """Random microphone and distance colour: a smooth curve of up to 10 dB, less bass, and sometimes dull highs."""
    spectrum = np.fft.rfft(audio)
    pitch = np.fft.rfftfreq(len(audio), 1 / RATE)
    points = np.array([60, 150, 300, 700, 1500, 3000, 5000, 8000])
    curve = np.interp(np.log(pitch + 1), np.log(points), rng.uniform(-10, 10, len(points)))
    curve -= 20 * np.log10(1 + (rng.uniform(20, 150) / (pitch + 1)) ** 2)
    if rng.random() < 0.5:
        curve -= 20 * np.log10(1 + (pitch / rng.uniform(3500, 8000)) ** 4)
    return np.fft.irfft(spectrum * 10 ** (curve / 20), len(audio)).astype("float32")


def room_noise(size, rng):
    """Steady noise that is louder in the bass, like a fan or a room, with slow changes in level."""
    spectrum = np.fft.rfft(rng.normal(size=size))
    spectrum /= (np.fft.rfftfreq(size, 1 / RATE) + 30) ** rng.uniform(0, 1.2)
    noise = np.fft.irfft(spectrum, size)
    drift = np.interp(np.arange(size), np.linspace(0, size, 8), 10 ** (rng.uniform(-4, 4, 8) / 20))
    return (noise * drift / noise.std()).astype("float32")


def speech(audio):
    """Frames within 35 dB of the clip's loud parts count as speech. Only valid on clean recordings."""
    frames = audio[:len(audio) // HOP * HOP].reshape(-1, HOP)
    level = 10 * np.log10((frames ** 2).mean(1) + 1e-10)
    level = np.convolve(level, np.ones(5) / 5, "same")
    return level > np.percentile(level, 95) - 35


class Mixtures:
    def __init__(self, paths, limit=24, room_count=60, seed=0, seconds=10, only=None, realistic=False):
        self.speakers = read(paths, limit, only)
        self.rooms = rooms(room_count, seed)
        self.size = seconds * RATE
        self.realistic = realistic
        random_numbers = np.random.default_rng(seed)

        def recorded(clip):
            """An enrollment clip, as another microphone in another room would hear it."""
            if not realistic:
                return clip
            echo = self.rooms[random_numbers.integers(len(self.rooms))][0]
            clip = microphone(fftconvolve(clip, echo)[:len(clip)].astype("float32"), random_numbers)
            return clip + clip.std() * 10 ** (-random_numbers.uniform(12, 35) / 20) * room_noise(len(clip), random_numbers)

        # Two clips per voice and speed are kept for enrollment and never used in a mix.
        self.prints = {(who, speed): [voiceprint(recorded(resample_poly(c.astype("float32"), *ratio))) for c in clips[:2]]
                       for who, clips in self.speakers.items() for speed, ratio in SPEEDS.items()}

    def example(self, rng):
        """Mix, my voice alone, per-frame label (0 silence, 1 me, 2 other), my voiceprint.
        Then the label, voiceprint and voice alone for the same mix with the other person as the target."""
        me, other = rng.sample(sorted(self.speakers), 2)
        room, size = rng.choice(self.rooms), self.size
        speeds = [rng.choice(list(SPEEDS)) for _ in range(2)]
        tracks, active = np.zeros((2, size), "float32"), np.zeros((2, size // HOP), bool)
        silent = rng.random()  # 15% of the time I say nothing, 15% the other person does
        for i, who in enumerate((me, other)):
            if silent < 0.15 and i == 0 or silent > 0.85 and i == 1:
                continue
            clip = resample_poly(rng.choice(self.speakers[who][2:]).astype("float32"), *SPEEDS[speeds[i]])
            gain = 0 if i == 0 else rng.uniform(-18, 5)
            clip *= 0.05 * 10 ** (gain / 20) / (np.sqrt((clip ** 2).mean()) + 1e-6)
            offset = rng.randrange(0, max(1, len(clip) - 3 * RATE))
            start = rng.randrange(0, size // 2) // HOP * HOP if rng.random() < 0.6 else 0
            piece = clip[offset:offset + size - start]
            frames = speech(piece)
            active[i, start // HOP:start // HOP + len(frames)] = frames
            tracks[i, start:start + len(piece)] = fftconvolve(piece, room[i])[:len(piece)]
        random_numbers = np.random.default_rng(rng.randrange(1 << 30))
        if self.realistic:
            # One microphone hears both voices, so both get the same colour.
            state = random_numbers.bit_generator.state
            for i in range(2):
                random_numbers.bit_generator.state = state
                tracks[i] = microphone(tracks[i], random_numbers)
            level = max(tracks[0].std(), tracks[1].std(), 1e-3)
            noise = level * 10 ** (-random_numbers.uniform(10, 35) / 20) * room_noise(size, random_numbers)
            gain = 10 ** rng.uniform(-1.5, 0.5)
        else:
            noise = random_numbers.normal(0, 10 ** rng.uniform(-4.5, -2.9), size)
            gain = 10 ** rng.uniform(-0.8, 0.5)
        label, swapped = (torch.from_numpy(np.where(a, 1, np.where(b, 2, 0))) for a, b in (active, active[::-1]))
        mix = (tracks.sum(0) + noise).astype("float32") * gain
        return (torch.from_numpy(mix), torch.from_numpy(tracks[0] * np.float32(gain)), label,
                rng.choice(self.prints[me, speeds[0]]), swapped, rng.choice(self.prints[other, speeds[1]]),
                torch.from_numpy(tracks[1] * np.float32(gain)))

    def batch(self, seed, size=32):
        return [torch.stack(x) for x in zip(*(self.example(random.Random(seed * 1000 + i)) for i in range(size)))]

    def batches(self, first=1, workers=3, size=16):
        """Endless batches, prepared in the background."""
        with ThreadPoolExecutor(workers) as pool:
            waiting = [pool.submit(self.batch, first + i, size) for i in range(workers * 2)]
            seed = first + len(waiting)
            while True:
                yield waiting.pop(0).result()
                waiting.append(pool.submit(self.batch, seed, size))
                seed += 1


def train(net, loss_of, check, out, minutes, data, rate=2e-3, device="mps"):
    """Trains until time runs out, and keeps the version with the best score on unseen voices."""
    import time
    optimizer = torch.optim.AdamW(net.parameters(), rate, weight_decay=0.01)
    start, best = time.time(), -1e9
    for step, batch in enumerate(data.batches(), 1):
        elapsed = (time.time() - start) / 60
        for group in optimizer.param_groups:
            group["lr"] = rate * (1 - 0.95 * min(1, elapsed / minutes))
        loss = loss_of(net, [x.to(device) for x in batch])
        optimizer.zero_grad()
        loss.backward()
        torch.nn.utils.clip_grad_norm_(net.parameters(), 1)
        optimizer.step()
        if step % 200 == 0 or elapsed >= minutes:
            net.eval()
            with torch.no_grad():
                score, note = check(net)
            net.train()
            print(f"{elapsed:.1f} min, step {step}, loss {loss.item():.3f}, {note}", flush=True)
            if score > best:
                best = score
                torch.save(net.state_dict(), out)
        if elapsed >= minutes:
            return
