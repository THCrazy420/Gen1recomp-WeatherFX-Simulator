#!/usr/bin/env python3
"""Weather FX S443: analyze REAL native Gen1Recomp screenshots only.

NO image synthesis or claim of source ownership. Requires game-rendered original PNGs.
Creates derivative mobile contact sheets and simple pixel-difference receipts.
A genuine host log is required for a qualified *source-consistency* gate; pixel
statistics alone cannot attribute a rectangle to a shader, storm, or cloud.
"""
import argparse
import hashlib
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont
import numpy as np

CASES = [
    "S443_OBSERVE", "S443_NO_R16F_DRAWS", "S443_NO_PROCEDURAL_DRAWS",
    "S443_NO_ORDINARY_VOLUMES", "S443_REGIONAL_NS_NEGATIVE",
    "S443_SKY_GRADIENT", "S443_SKY_HOST", "S443_RESTORED",
]
ROI = {"crystal": (355, 230, 560, 350), "yellow": (160, 180, 600, 360)}


def sha256(path):
    h = hashlib.sha256()
    with path.open("rb") as f:
        for block in iter(lambda: f.read(1024 * 1024), b""):
            h.update(block)
    return h.hexdigest()


def metric(a, b):
    d = np.abs(a.astype(np.int16) - b.astype(np.int16))
    return {
        "mean_absolute_rgb": round(float(d.mean()), 5),
        "p95_absolute_rgb": round(float(np.percentile(d, 95)), 5),
        "maximum_absolute_rgb": int(d.max()),
        "fraction_channels_change_gt3": round(float(np.mean(d > 3)), 6),
    }


def run(native_dir, game, output, native_log=None):
    branch = "S443_MATCHED_" + game.upper()
    files = {
        label: native_dir / f"{game}_{branch}_real_native_NS_{label}.png"
        for label in CASES
    }
    missing = [str(p) for p in files.values() if not p.is_file()]
    if missing:
        raise FileNotFoundError("Missing real game-rendered original PNGs:\n" + "\n".join(missing))
    original = {}
    pixels = {}
    for label, p in files.items():
        if p.open("rb").read(8) != b"\x89PNG\r\n\x1a\n":
            raise ValueError(f"Native source must be PNG: {p}")
        with Image.open(p) as img:
            if img.size != (1024, 768):
                raise ValueError(f"Unexpected native 1024x768 screenshot dimensions: {p} {img.size}")
            pixels[label] = np.asarray(img.convert("RGB")).copy()
        original[label] = {"name": p.name, "bytes": p.stat().st_size, "sha256": sha256(p)}
    roi = ROI[game]
    def crop(x):
        return x[roi[1] : roi[3], roi[0] : roi[2]]
    a = crop(pixels[CASES[0]])
    comparison = {k: metric(a, crop(v)) for k, v in pixels.items() if k != CASES[0]}
    restoration = comparison["S443_RESTORED"]
    # A stable observation/restoration is necessary but never sufficient to
    # prove a culprit. The simulation is not frozen; assess source logs too.
    pixels_return_close = restoration["mean_absolute_rgb"] < 1.5 and restoration["p95_absolute_rgb"] <= 3
    log_complete = False
    if native_log is not None and native_log.is_file():
        raw = native_log.read_text(encoding="utf-8", errors="replace")
        log_complete = (f"WFX_S443_MATCHED_NATIVE_COMPLETE\t{game}" in raw or
                        f"WFX_S443_MATCHED_NATIVE_COMPLETE {game}" in raw)
        log_complete = log_complete and all(
            (label + "-before") in raw and (label + "-after") in raw
            for label in CASES
        )
    output.mkdir(parents=True, exist_ok=True)
    W, H = 1060, 4 * 432 + 76
    art = Image.new("RGB", (W, H), "#172636")
    draw = ImageDraw.Draw(art)
    draw.text((16, 15), f"S443 | Pokemon {game.upper()} | original native QA (derivative sheet)", fill="white")
    draw.text((16, 40), "Native log gate: " + ("present" if log_complete else "MISSING / UNQUALIFIED"), fill="#ffdb98")
    for i, label in enumerate(CASES):
        col, row = i % 2, i // 2
        x, y = 14 + col * 526, 70 + row * 432
        img = Image.fromarray(pixels[label]).resize((502, 376), Image.Resampling.LANCZOS)
        art.paste(img, (x, y + 34))
        draw.text((x, y + 6), label.replace("S443_", "").replace("_", " "), fill="white")
    sheet = output / f"S443_{game.upper()}_GENUINE_NATIVE_8_CASE_DERIVED_CONTACT.png"
    art.save(sheet)
    out = {
        "status": "NATIVE_IMAGES_PRESENT_BUT_PIXEL_ROOT_CAUSE_UNPROVEN",
        "input_dir": str(native_dir), "originals_untouched": original,
        "game": game, "case_count": len(CASES), "roi_original_1024x768": roi,
        "observable_ablation_vs_observe": comparison,
        "restoration_roi_close_to_observe": pixels_return_close,
        "matched_native_log_complete": log_complete,
        "causal_attribution_gate": "REQUIRES_MANUAL_NATIVE_PIXEL_REVIEW" if pixels_return_close and log_complete else "NO_GO_UNQUALIFIED",
        "simulation_frozen": False,
        "screenshot_source": "Original actual Gen1Recomp screenshots; derivative contact generated from originals",
        "notes": "An ablation difference is not pixel-owner proof; check rectangle vanishes ONLY in the isolated pass and returns on restoration at same world owners and camera."
    }
    receipt = output / f"S443_{game.upper()}_NATIVE_PIXEL_ROI_QA.json"
    receipt.write_text(json.dumps(out, indent=2))
    return sheet, receipt, out


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--native-dir", required=True, type=Path)
    ap.add_argument("--game", choices=("yellow", "crystal"), required=True)
    ap.add_argument("--out-dir", type=Path, required=True)
    ap.add_argument("--native-log", type=Path)
    args = ap.parse_args()
    sheet, receipt, out = run(args.native_dir, args.game, args.out_dir, args.native_log)
    print(json.dumps({"sheet": str(sheet), "receipt": str(receipt),
                      "causal_gate": out["causal_attribution_gate"]}, indent=2))
