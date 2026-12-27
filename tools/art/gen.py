#!/usr/bin/env python3
"""Render watercolour assets with Qwen-Image (Apache-2.0) on the Spark.

  python gen.py specs.json out_dir [--steps 30]

Each spec: {"key", "prompt", "w", "h", "seed"}, plus optional "style" (replaces
the shared style prefix) and "neg" (extra negative prompt). Existing files are skipped.
"""
import json
import sys
import time
from pathlib import Path

import torch
from diffusers import QwenImagePipeline

STYLE = ("Children's storybook watercolor illustration, loose wet-on-wet washes with "
         "delicate brown ink linework, soft muted earthy palette, visible paper grain, "
         "hand-painted and whimsical. ")
NEG = "text, letters, watermark, signature, logo, frame, border, photo, 3d render, harsh black outlines"


def main():
    specs, out = json.load(open(sys.argv[1])), Path(sys.argv[2])
    steps = int(sys.argv[sys.argv.index("--steps") + 1]) if "--steps" in sys.argv else 30
    out.mkdir(parents=True, exist_ok=True)
    todo = [s for s in specs if not (out / f"{s['key']}.png").exists()]
    if not todo:
        return
    t = time.time()
    pipe = QwenImagePipeline.from_pretrained("Qwen/Qwen-Image", torch_dtype=torch.bfloat16).to("cuda")
    print(f"loaded in {time.time() - t:.0f}s", flush=True)
    for s in todo:
        img = pipe(prompt=s.get("style", STYLE) + s["prompt"],
                   negative_prompt=NEG + s.get("neg", ""), width=s.get("w", 1024),
                   height=s.get("h", 1024), num_inference_steps=steps, true_cfg_scale=4.0,
                   generator=torch.Generator("cpu").manual_seed(s.get("seed", 7))).images[0]
        img.save(out / f"{s['key']}.png")
        print("done", s["key"], f"{time.time() - t:.0f}s", flush=True)
    print("ALL DONE", flush=True)


if __name__ == "__main__":
    main()
