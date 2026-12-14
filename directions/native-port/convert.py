"""Writes DiCoW's weights the way the Swift version reads them, into models/dicow-mlx. Downloads nothing.

    bench/.venv/bin/python directions/native-port/convert.py
"""
import shutil
from pathlib import Path

import torch
from safetensors import safe_open
from safetensors.torch import save_file
from transformers import AutoFeatureExtractor

ROOT = Path(__file__).resolve().parents[2]
source, target = ROOT / "models/dicow", ROOT / "models/dicow-mlx"
target.mkdir(exist_ok=True)
# Only used for a second way of reading text, which is switched off.
UNUSED = ("model.encoder.lm_head", "model.encoder.additional_self_attention_layer", "model.encoder.subsample_conv")

weights = {}
with safe_open(source / "model.safetensors", "pt") as file:
    for name in file.keys():
        if not name.startswith(UNUSED):
            value = file.get_tensor(name).to(torch.float16)
            weights[name] = (value.transpose(1, 2) if value.ndim == 3 else value).contiguous()
weights["mel_filters"] = torch.tensor(AutoFeatureExtractor.from_pretrained(source).mel_filters, dtype=torch.float32)
save_file(weights, target / "model.safetensors")
shutil.copy(source / "vocab.json", target)
print(len(weights), "arrays,", round((target / "model.safetensors").stat().st_size / 1e9, 2), "GB")
