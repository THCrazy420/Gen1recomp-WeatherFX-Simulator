# S438 — All-ten-genus source/draw truthfulness & GPU-atomic binding

Private engineering pass, OFF by default; art still NO-GO. Exact child of S437.

## Problem
The real ten-family generator exists (S413/S414/S415), but generated 3D volume handoff previously marked `_S404DensityA/B` and `'s415:<family>'` source active even when at least one of the required 3 GPU uniform sends failed. Other code could mistake this attempt as a working generated texture. S418 fallback arbitration is strict, but source evidence was overly optimistic.

## Fix
For an S415 family, send the `s415AmbientGeneratedValid=1` gate only if both true volume textures were successfully acknowledged; only after that third acknowledgement may source provenance be set to `s415:<family>`. Otherwise send `valid=0`, retain the existing procedural/legacy/cloud-card fallback, and do not claim successful source generation. This correction applies equally to *all* resident 3D ordinary genera; no graphical tuning or any default rendering experimental feature enabled.

## Diagnostic
New private `lib/CloudFamilyEvidence438.lua` plus `_S438TenGenusEvidenceTrial=false`: bounded per-frame census of original descriptors, native 3D regions, actual successful mesh draws, source/3D-ready acknowledgments, and failures. It distinguishes the Cu owner from seven ambient producers and Ns/Cb front ownership. An embedded Cb daughter does not count as independently visible Cb. Snapshot always marks `nativePixelProof=false`, `artApproved=false`: successful shader draw is NOT proof of actual optical contribution. The same package includes a negative-control source test for all 10 WMO genera.

## Requirements before art acceptance
- Genuine Yellow/Crystal screenshots in original, 35°, FPV, up/down for **each genus**; independently verify pixel differences against family-disabled matched camera/time. Native screenshots required after each work session, with untouched originals preserved.
- Instrument actual optical depth/visibility and attribution, distinguishing procedural fallback from resident generated source; no all-ten approval based merely on registration or mode.
- Confirm per-family persistence through map seams and natural weather time and 128+ hardware-ray budget; no default activation until verified.

## Safety
Public 8.5.6 unchanged; S437 protected rollback. NO ROM, golden save, Battle Art or emulator redistributed in installer. All visual experiments OFF, including S437 shape. Source instrumentation OFF. Never compare standalone 2D render to native screenbuffers as visual acceptance.
