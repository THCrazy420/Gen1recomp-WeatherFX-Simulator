#!/usr/bin/env python3
"""Weather FX S445: analyze REAL native Gen1Recomp screenshots only.

NO image synthesis or claim of source ownership. Requires game-rendered original PNGs.
Creates derivative mobile contact sheets and simple pixel-difference receipts.
A genuine host log is required for a qualified *source-consistency* gate; pixel
statistics alone cannot attribute a rectangle to a shader, storm, or cloud.
"""
import argparse
import hashlib
import json
import re
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont
import numpy as np

CASES = [
    "S445_OBSERVE", "S445_NO_R16F_DRAWS", "S445_NO_PROCEDURAL_DRAWS",
    "S445_NO_ORDINARY_VOLUMES", "S445_REGIONAL_NS_NEGATIVE",
    "S445_SKY_GRADIENT", "S445_SKY_HOST", "S445_RESTORED",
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


def native_log_gate(raw, game):
    """Only structured native script markers; a copied log is not pixel proof."""
    lines = [line.split() for line in raw.splitlines() if line.strip()]
    labels = set(CASES)
    layers, matches, captures, effects, sources, sky_paints = set(), set(), set(), {}, {}, {}
    completed = False
    for parts in lines:
        if len(parts) >= 3 and parts[0] == "WFX_S445_LAYER" and parts[1] == game:
            label = parts[2]
            if label in labels:
                layers.add(label)
                full = " ".join(parts)
                m = re.search(r"actualSourceEvidence=\s*(\S+)", full)
                effects[label] = m.group(1) if m else "MISSING"
        elif len(parts) >= 3 and parts[0] == "WFX_S445_SKY_PAINT" and parts[1] == game:
            label = parts[2]
            attrs = {}
            for token in parts[3:]:
                if "=" in token:
                    k, v = token.split("=", 1)
                    attrs[k] = v
            if label in labels:
                if label in sky_paints:
                    attrs["duplicated"] = "true"  # not a distinct new paint
                sky_paints[label] = attrs
        elif len(parts) >= 3 and parts[0] == "WFX_S445_MATCHED_FRAME" and parts[1] == game:
            matches.add(parts[2])
        elif len(parts) >= 3 and parts[0] == "WFX_S445_SOURCE_STATE" and parts[1] == game:
            label = parts[2]
            attrs = {}
            for idx, token in enumerate(parts[3:]):
                if "=" in token:
                    key, value = token.split("=", 1)
                    attrs[key] = value
            if label in {c+suffix for c in CASES for suffix in ("-before", "-after")}:
                sources[label] = attrs
        elif len(parts) >= 4 and parts[0] == "WFX_DIAGNOSTIC_ORIGINAL_NATIVE":
            captures.add(parts[1])
        elif len(parts) >= 2 and parts[0] == "WFX_S445_MATCHED_NATIVE_COMPLETE" and parts[1] == game:
            completed = True
    expected_png = {f"{game}_S445_MATCHED_{game.upper()}_real_native_NS_{c}.png" for c in CASES}
    expected_matches = {c+suffix for c in CASES for suffix in ("-before", "-after")}
    effects_valid = labels == set(effects) and all(
        value in ("ACTUALLY_SUBMITTED_OR_ABLATED", "UNTESTABLE_PROCEDURAL_ABSENT")
        for value in effects.values())
    source_gate = set(sources) == expected_matches
    if source_gate:
        owners = {s.get("owners") for s in sources.values()}
        weather = {s.get("weather") for s in sources.values()}
        family = {s.get("source") for s in sources.values()}
        source_gate = (len(owners) == 1 and None not in owners and
                       weather == {"CLEAR"} and family == {"s415:cirrus"} and
                       all(s.get("drawFrame", "").isdigit() for s in sources.values()))
    # No inferred frame: every ablation needs one real submitted or skipped sky
    # attempt, a monotonic current receipt and exactly the expected mode.
    sky_gate = set(sky_paints) == labels
    last_attempt = 0
    for label in CASES:
        p = sky_paints.get(label, {})
        mode = "host" if label == "S445_SKY_HOST" else (
            "gradient-only" if label == "S445_SKY_GRADIENT" else (
            "regional-ns-off" if label == "S445_REGIONAL_NS_NEGATIVE" else "normal"))
        try:
            attempt = int(p.get("attempt", "-1"))
            before, after = int(p.get("drawBefore", "-1")), int(p.get("drawAfter", "-1"))
        except ValueError:
            sky_gate = False
            break
        expected_host = mode == "host"
        expected_dir = mode == "normal"
        sky_gate = sky_gate and p.get("mode") == mode and p.get("duplicated") is None \
            and p.get("nativePixelProof") == "false" and attempt > last_attempt \
            and before >= 0 and after == before + (0 if expected_host else 1) \
            and p.get("submitted") == ("false" if expected_host else "true") \
            and p.get("directionalBound") == ("false" if (expected_host or mode == "gradient-only") else "true") \
            and p.get("outcome") in (("host-skip",) if expected_host else ("mesh", "fallback"))
        last_attempt = attempt
    full_gate = completed and layers == labels and matches == expected_matches and \
        captures == expected_png and effects_valid and source_gate and sky_gate
    return {"complete": full_gate, "case_layers": len(layers),
            "provenance_source_match": source_gate,
            "fresh_sky_paint_receipts": sky_gate,
            "sky_paint_receipt_count": len(sky_paints),
            "provenance_record_count": len(sources),
            "matched_scene_tickets": len(matches), "native_original_markers": len(captures),
            "effect_acknowledgements": effects,
            "procedural_layer_testable": effects.get("S445_NO_PROCEDURAL_DRAWS") != "UNTESTABLE_PROCEDURAL_ABSENT",
            "simulation_frozen": False}


def run(native_dir, game, output, native_log=None):
    branch = "S445_MATCHED_" + game.upper()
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
    restoration = comparison["S445_RESTORED"]
    # A stable observation/restoration is necessary but never sufficient to
    # prove a culprit. The simulation is not frozen; assess source logs too.
    pixels_return_close = restoration["mean_absolute_rgb"] < 1.5 and restoration["p95_absolute_rgb"] <= 3
    log_gate = {"complete": False, "reason": "missing-original-native-source-log"}
    if native_log is not None and native_log.is_file():
        log_gate = native_log_gate(native_log.read_text(encoding="utf-8", errors="replace"), game)
    log_complete = log_gate["complete"]
    output.mkdir(parents=True, exist_ok=True)
    W, H = 1060, 4 * 432 + 76
    art = Image.new("RGB", (W, H), "#172636")
    draw = ImageDraw.Draw(art)
    draw.text((16, 15), f"S445 | Pokemon {game.upper()} | original native QA (derivative sheet)", fill="white")
    draw.text((16, 40), "Native log gate: " + ("present" if log_complete else "MISSING / UNQUALIFIED"), fill="#ffdb98")
    for i, label in enumerate(CASES):
        col, row = i % 2, i // 2
        x, y = 14 + col * 526, 70 + row * 432
        img = Image.fromarray(pixels[label]).resize((502, 376), Image.Resampling.LANCZOS)
        art.paste(img, (x, y + 34))
        draw.text((x, y + 6), label.replace("S445_", "").replace("_", " "), fill="white")
    sheet = output / f"S445_{game.upper()}_GENUINE_NATIVE_8_CASE_DERIVED_CONTACT.png"
    art.save(sheet)
    out = {
        "status": "NATIVE_IMAGES_PRESENT_BUT_PIXEL_ROOT_CAUSE_UNPROVEN",
        "input_dir": str(native_dir), "originals_untouched": original,
        "game": game, "case_count": len(CASES), "roi_original_1024x768": roi,
        "observable_ablation_vs_observe": comparison,
        "restoration_roi_close_to_observe": pixels_return_close,
        "matched_native_log_complete": log_complete,
        "native_log_structured_gate": log_gate,
        "causal_attribution_gate": "REQUIRES_MANUAL_NATIVE_PIXEL_REVIEW" if pixels_return_close and log_complete else "NO_GO_UNQUALIFIED",
        "simulation_frozen": False,
        "screenshot_source": "Original actual Gen1Recomp screenshots; derivative contact generated from originals",
        "notes": "An ablation difference is not pixel-owner proof; check rectangle vanishes ONLY in the isolated pass and returns on restoration at same world owners and camera."
    }
    receipt = output / f"S445_{game.upper()}_NATIVE_PIXEL_ROI_QA.json"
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
