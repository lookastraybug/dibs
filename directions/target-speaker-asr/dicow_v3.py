"""Direction E with DiCoW v3.3: Whisper told, frame by frame, when I speak and when others do."""
import re
import sys
import time
from pathlib import Path

import soundfile as sf
import torch
from transformers import AutoFeatureExtractor, AutoTokenizer

ROOT = Path(__file__).resolve().parents[2]
sys.path += [str(ROOT / "bench"), str(ROOT / "models")]
import harness
from transformers.utils import logging
from dicow.modeling_dicow import DiCoWForConditionalGeneration  # code from models/dicow, read before use

logging.set_verbosity_error()
MODEL, DEVICE, FRAMES = str(ROOT / "models/dicow"), "mps", 50  # mask frames per second
BLIND = "--blind" in sys.argv  # mark everything as me, to see what the labels add
CLIPS = [x for x in sys.argv[1:] if not x.startswith("--")] or ["me_solo", "other_solo", "both", "seat-12", "seat-9", "seat-6", "seat0", "mix0,-5", "mix1,5"]

model = DiCoWForConditionalGeneration.from_pretrained(MODEL, dtype=torch.float16).to(DEVICE).eval()
features = AutoFeatureExtractor.from_pretrained(MODEL)
tokenizer = AutoTokenizer.from_pretrained(MODEL)
model.set_tokenizer(tokenizer)


def labels(clip, enroll):
    """When I speak and when others do, as (who, start, end) in seconds."""
    rows = (line.split() for line in harness.lockbench("labels", enroll, clip, "dih3").splitlines())
    return [(who, float(start), float(end)) for who, start, end in rows]


def mask(said, frames):
    """Silence, me only, others only, both. LS-EEND (B) says who speaks when, and the voiceprint (A) says which one is me."""
    active = {"me": torch.zeros(frames), "other": torch.zeros(frames)}
    if BLIND:
        return torch.stack([torch.zeros(frames), torch.ones(frames), torch.zeros(frames), torch.zeros(frames)])
    for who, start, end in said:
        active[who][round(start * FRAMES):round(end * FRAMES)] = 1
    me, other = active["me"], active["other"]
    return torch.stack([(1 - me) * (1 - other), me * (1 - other), (1 - me) * other, me * other])


def transcribe(clip, enroll=harness.RECORDINGS / "me_enroll.m4a", said=None):
    """`said` is the output of `labels`, when it is already known."""
    audio = sf.read(clip, dtype="float32")[0]
    padded = max(len(audio), 30 * harness.RATE)
    inputs = features(audio, sampling_rate=harness.RATE, return_tensors="pt", truncation=False,
                      padding="max_length", max_length=padded).input_features
    stno = mask(labels(clip, enroll) if said is None else said, inputs.shape[-1] // 2)
    if not stno[1].any() and not stno[3].any():
        return "", 0.0
    start = time.perf_counter()
    with torch.no_grad():
        tokens = model.generate(
            input_features=inputs.to(DEVICE, torch.float16),
            attention_mask=torch.ones(1, inputs.shape[-1], dtype=torch.bool, device=DEVICE),
            stno_mask=stno[None].to(DEVICE, torch.float16),
            language="en", task="transcribe", return_timestamps=True)
    # Segments carry no space between them, so turn each timestamp into one.
    text = tokenizer.batch_decode(tokens, skip_special_tokens=True, decode_with_timestamps=True)[0]
    text = " ".join(re.sub(r"<\|[\d.]+\|>", " ", text).split())
    return text, (time.perf_counter() - start) / (len(audio) / harness.RATE)


if __name__ == "__main__":
    path = lambda name: (harness.load(name), harness.RUNS / "clips" / f"{name}.wav")[1]
    transcribe(path("both"))  # warm up
    print("| Clip | Own WER | Leak | ASR time / audio |\n| --- | --- | --- | --- |")
    for clip in CLIPS:
        text, factor = transcribe(path(clip))
        (harness.RUNS / "dicow").mkdir(parents=True, exist_ok=True)
        (harness.RUNS / "dicow" / f"{clip}.txt").write_text(text)
        own, leak = harness.score_text(text)
        print(f"| `{clip}` | {'' if clip == 'other_solo' else f'{own}%'} | {leak}% | {factor:.3f} |", flush=True)
