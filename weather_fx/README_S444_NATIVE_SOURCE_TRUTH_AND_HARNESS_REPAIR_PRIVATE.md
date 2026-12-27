# Weather FX S444 / 8.5.7-dev.319 — source-truth native evidence repair

**PRIVATE SOURCE-ONLY. NO S444 YELLOW/CRYSTAL NATIVE QA WAS RUN. ALL TEN WMO CLOUD GENERA REMAIN VISUALLY UNAPPROVED. Public 8.5.6 is unchanged.** This child of S443 changes *only* diagnostic and native test-support files plus manifest identity; the cloud shader, world-space owners, existing biome/storm/sky rendering and actual player-facing settings are byte-identical to S443. S443 is the protected immediate rollback.

## Concrete source bug fixed

S443's two supposedly runnable native A/B drivers called `opt('fronts', 'off')` and `opt('clouds','off')` *before* they defined the `local function opt(...)` later in the same lexical scope. In Lua those earlier calls resolve to a non-existent global and abort the test driver before the cloud-layer tests. Both inherited S443 drivers have been repaired in S444 for compatibility, and new S444 drivers use the corrected order. A source mock-host startup test executes the actual prelude in BOTH branches, checks the real settings staging and fails on the former nil-global error. **That mock test does not render an image or simulate Gen1Recomp output.**

## Actual provenance safety

`lib/NativeSourcePreflight444.lua` is a pure read-only checker. It verifies **four real ready resident generated cirrus entries**, each with both GPU R16F volume references, matching owner and family, distinct world-owner identity, matching `stats` count, and current `WeatherState.id='CLEAR'`. It confirms that the current S442 per-frame cloud ledger is internally consistent and that its mode equals the requested ablation, rather than trusting a hard-coded source label or stale frame. The drivers now print all actual persistent owner keys and source weather for each of the 16 before/after checks, with a strictly increasing draw-frame sample before each case. `hide-generated` cannot claim success unless real generated draw submissions were skipped. `hide-procedural` reports `UNTESTABLE_PROCEDURAL_ABSENT` when there was **no procedural cloud draw to remove**, without silently treating the negative result as a pixel-owner finding. Ns/Cb storm and detached volumes remain excluded from ordinary ablation.

Native drivers: `research/native_s444_yellow_source_truth_pixel_gate.lua` and `research/native_s444_crystal_source_truth_pixel_gate.lua`. Eight A/B cases in each real game: observe; no generated R16F; no procedural; neither ordinary type; regional Ns negative control; SmoothSky gradient-only; host-only; restored. They must be run with original Gen1Recomp 0.3.20 + original Battle Art + Advanced/GBA palette + disposable protected saves. Require genuine 1024x768 original screenbuffers for ALL eight cases per game. The scripts record but DO NOT freeze the simulation; `NativeCloudMatch443` aborts if source, camera, map or time drift exceeds tolerance. Do NOT compare fake, offscreen synthesized, reconstructed or previous-generation screenshots as S444.

`research/analyze_s444_native_pixel_qa.py` will only analyze actual captured screenshots, and its stringent structured log gate demands eight layer-acknowledgment markers, 16 matched-frame stamps, 16 identical actual source-owner lists, and eight original capture markers per game. It will still require manual inspection of rectangle disappearance/reappearance, no standalone pixel metric is causal proof. Original native screenshot bytes are never modified; derived contact sheets are for inline mobile viewing only.

## What is and is not proven

- Pure Lua contract tests + mock host startup: source-only PASS when QA receipt says so.
- `research/test_s444_native_log_gate.py` tests the Python **log parser only**, with mock strings, never creates synthetic screenshots or impersonates native proof.
- Original S443 and S442 rendered cloud code unchanged. No generated cloud artwork upgraded. Rectangular sky patch ROOT CAUSE UNKNOWN; S441 remains last genuine native visual reference.
- Real native both-game 8-case test, hardware 128+ samples, animated front travel, and user art approval are **PENDING / NO-GO**.

## Rollback and storage

Retain S444 complete original no-ROM ZIP (development download), plus exact S443→S444 reversible source patch (persistent Library). S443 complete editable no-ROM ZIP (SHA-256 `5bd5c8fb5ddc1c85b92688019cc3966c570463161951127318536a0275e32002`) remains the immediate protected rollback available in originating development conversation. S443 is also recoverable in Library from S442 full in three parts + exact S442→S443 source patch, both independently Library-verified. S441 and S440 complete full backups, protected S432/S426 source lineage, native originals, public 8.5.6, ROM/golden saves, licensed assets, and unrelated mods must remain intact. Do not delete unrelated or unverified historical packages just to free quota.
