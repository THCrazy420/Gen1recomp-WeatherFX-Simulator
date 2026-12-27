# Weather FX S418 — current-frame source-bound 3D/cloudlet presentation arbitration

PRIVATE, OFF-by-default, art NOT approved. Parent is exact editable S417 `8.5.7-dev.292`. Public Weather FX 8.5.6 and native-tested S416 unchanged.

## Native-derived root cause (from S417 Yellow originals)

The new S415/S416/S417 ordinary family volumes had successful native R16F source-bound draws, but the primary card presenter still ran because its suppressor only recognized `_S137AllCloudVolumesTrial`. Thus stratocumulus, cirrocumulus, altocumulus, cumulus, and cirrus could produce both a fully submitted generated 3D field and unchanged 2.5D cloudlet cards on top. S417 0.12/0.55/0.95 lifecycle changes consequently looked very subtle. This is a specific renderer ownership/visibility issue, not a failure of the S417 3D density generator.

## S418 engineering behavior

- `_S418GeneratedVolumePresentationTrial=false` at rest. Required developer ON and `_S415AmbientGeneratedVdbTrial==true` to function; natural gameplay unchanged.
- An original cloud descriptor becomes eligible for card suppression *only after actual submitted GPU draw* of **that same** source-owned generated `s415:<genus>` 3D density pair, with both texture sends and valid uniform send returning success. No family-global blanket hiding, no hiding before generated resident pair, no false owner claim from a stormfront or detached Cb, no camera-position ownership.
- Maps are cleared before each volume draw queue. The same descriptor identity is used by the primary cloud pass; unrelated clouds and fallback cases remain rendered normally. All eight ambient genera qualified; physical Ns/Cb completely excluded.
- No changes to 3D density, lifecycle clocks/animation, sun and sky light, shader rays, generator budget, world-space object positions, StormCell Fields, or original S405b trial. The S416/S417 draw/age checks and existing source guard stay intact.

## Visual status

S417 genuine native Yellow generated-source screenshots (controls and lifecycle) revealed obvious residual fused cloudlet duplication and slight visual age differences. S418 explicitly targets that duplicate; source regression PASS does **not** establish S418 Yellow/Crystal visual success. Need same-camera S417 vs S418 A/B genuine original 1024×768 screenbuffers to confirm no missing clouds, no pop at first pair readiness, and natural evolution/sunlight quality. Software GL 12 rays remains limited; 128+ hardware untested.

Never promote until user reviews appearance. Persist exact parent + delta, native originals, and rollback; do not delete S417/S416 parents or user-owned QA assets.
