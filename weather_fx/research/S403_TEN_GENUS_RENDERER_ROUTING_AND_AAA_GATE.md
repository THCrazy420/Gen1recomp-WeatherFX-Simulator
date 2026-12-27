# Weather FX S403 — Source/Renderer Routing Safety Audit (PRIVATE; ART NOT APPROVED)

## Why we are fixing this

S377's Cb shader trial was driven by a global experiment uniform even for unrelated storm draws. S392/S393 mistook volumetric mode 9 for the actual physical Field-8 owner's mode-2 front shield. Both can select the wrong renderer/material, no matter how good the cloud geometry is. S402 resolved the owner-specific scale; S403 prevents recurrence for ALL ten genera, not just the test storm.

## Exact supported 3D paths in this source

| Genus | Director owner | Actual 3D producer | Family shader mode | Cloud optics / required ownership |
|---|---|---|---|---|
| Stratus | ambient | resident family aggregate | 0 | low liquid sheet |
| Altostratus | ambient | resident family aggregate | 1 | mid liquid sheet |
| Nimbostratus | front-storm | actual physical StormCell/front region | 2 | low/mid precip shield; not ambient under active front3d |
| Cirrostratus | ambient | resident family aggregate | 3 | high-ice veil; front-associated descriptor retained |
| Cumulus | ambient | separate S136 source-owned Cu 3D volumes | 4 (+10 far bank) | low convective puffs; not an aggregated sheet |
| Stratocumulus | ambient | resident family aggregate | 5 | low wet cells |
| Altocumulus | ambient | resident family aggregate | 6 | mid patch cells |
| Cirrocumulus | ambient | resident family aggregate | 7 | high-ice cloudlets; front-associated descriptor retained |
| Cirrus | ambient | resident family aggregate | 8 | high-ice filament volumes; front-associated descriptor retained |
| Cumulonimbus | front-storm | storm-owned deep VDB inside nimbostratus's physical mode-2 region, or orphan deep mode-4 if shield retired; detached wisps own mode-4 fragment route | **Not generic mode 9** when fronts active | catalog-confirmed Field 8 owner, bound VDB for Field8-specific trials |

**Critical nuance:** S137 all-family 3D visual mode is an unapproved, opt-in research mode and is NOT default artwork. The S403 routing safety contract is ON inside actual front3d+front ownership, whereas the new art trials and per-frame logging remain OFF. This does not certify AAA family graphics.

## Validation gates (source QA, not artwork approval)

- Verified 257+ Lua syntax files and standalone `tests/S403_CLOUD_ROUTE_TEN_GENUS_SOURCE_QA.lua` against the CloudArchitecture published taxonomy; fails mode-family drift and illegal front/ambient attachment.
- In genuine Gen1Recomp Yellow AND Crystal, invoked the actual S137 aggregated family and S136 Cumulus producer on controlled descriptors: seven sheet/ice families + one Cumulus, + three separately front-associated high-ice volumes. Mode 2 and mode 9 are excluded from the ambient producer. This tests routing code in the game, not full rendered individual appearances of all families.
- Existing real physical Field-8/Ns+Cb storm, unrelated field=12 StormCell, and detached deep-fragment route inspected on game draw; Field-8 experimental effects are rejected for field 12.
- Each game includes original 1024×768 native comparison captures; test provenance explicitly labels forced StormCell state and synthetic audit descriptors. Some prior Crystal test ran OOM alongside Yellow and was repeated sequentially; only completed original captures count.
- All VDB, original cloud assets, project master saves, Gen1Recomp host, and public 8.5.6 untouched. S402 exact parent/rollback source retained.

## AAA comparison requirements remain OPEN

1. Complete **real visual QA on each of ten families** (day, sunset, FPV, 35-degree, near/mid/far; Yellow/Crystal). Source routing tests don't prove visual correctness.
2. Storm anatomy: now-correct Field-8 physical footprint S402 needs recognizable non-repeating tower relief, deeper cloud cavities, realistic anvils, and diffuse-shield/precip coordination. No camera-tethered geometry.
3. High-ice Cs/Cc/Ci need isotropic 3D grain/detail, no striped or lattice artifacts; Ns requires contiguous source-supported rain-shield density.
4. Verify CloudArchitecture/StormCell generated naturally, not just deterministic QA injection, across creation/split/merge/dissipation and physical precipitation contact at all distances.
5. Test 128-ray on a **physical GPU** with instrumented framerate, 15° culling and no popping. Software OpenGL screenshot tests are not performance certification.
6. Compare to Guerrilla's Nubis³ source geometry, ray acceleration, density up-rez and source-specific cloud lighting, as well as Epic's material-based raymarch/shadow/multiple-scatter approach, only as targets: no claims of attaining feature parity.

The above is an engineering checkpoint, not a production AAA-ready release or user art sign-off.
