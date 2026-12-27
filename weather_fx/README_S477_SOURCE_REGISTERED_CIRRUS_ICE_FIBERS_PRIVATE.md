# S477: original-member 3D cirrus ice-filament trial — PRIVATE / UNAPPROVED

This is an opt-in experimental geometry source branch, **OFF BY DEFAULT**.
S476 was preferred visually by the user; keep S476 as the closest private
art comparator and S464 as the protected complete rollback. Public 8.5.6
is unchanged. No ROM, host, Battle Art, game save or test driver is bundled.

Activate ONLY in disposable native QA:
CinematicAtmos._S415AmbientGeneratedVdbTrial = true
CinematicAtmos._S464CiPixelProofHandoffTrial = true
CinematicAtmos._S475AllMembersTrial = 1
CinematicAtmos._S476UnderfaceTrial = 1 -- preferred S476 visual comparator
CinematicAtmos._S477MemberIceFibersTrial = 1 -- 1 moderate, 2 stronger

The new shader-only construction uses the existing immutable source member
centres, 3D dimensions and lifecycle weights for 3..9-member Cirrus volume
owners. It adds crosswind curvature and attached 3D ice fallstreaks. Density
is sampled through the SAME eye/light source; no camera-following cards,
new owners, new opacity/fog overlays or other 9 genus changes.

CAUTION: This design still requires real A/B/A native view and sunlight QA in
Yellow and Crystal, original 24 rays, live Advanced/GBA redpp before every
1024x768 original capture, target draw proof, mass/shadow/shape and 128+ real
GPU QA. This is NOT a release nor visually approved until verified.
