# Weather FX S494 / 8.5.7-dev.364 — private, OFF-by-default dual-family shader trial

## Technical research and hypothesis

S493 demonstrated real 3D cirrus volume pixels in Yellow and Crystal after specializing the massive original shader for one Director-chosen family. However, naturally mixed low/mid/high cloud skies still use the heavy generic shader. OpenGL/LÖVE shaders have **program-local uniform values**, including active-uniform optimization; switching shader programs without rebinding the common view/light inputs would cause wrong lighting, misplaced clouds and stale source samplers. Khronos, Apple, and LÖVE guidance supports bounded shader specialization, guarded uniforms and explicit shader binds. WMO's ten cloud genera and overlapping altitude layers require retaining distinct natural family identities.

S494 adds the opt-in `CinematicAtmos._S494TwoFamilyShaderTrial`, requiring S493's trial also enabled. It selects exactly two **actual existing ambient** families from the game's original cloud descriptor list. Mixed queues with three families, storm/Field8 fronts, detached wisps, invalid modes and empty skies refuse S494, keeping original S493 fallback. Both shader variants must compile before any cloud draw. The render loop switches *only* the shader program at the original owner draw location, preserves descriptor order (alpha blending), camera/world geometry/identity, and rebinds the same camera, weather and lighting uniforms on every program switch. The S493 two-program cache remains the hard limit; no new cloud entities, managers, stages or screen-space sprite replacements are added. A shader switch error does not claim a valid drawn owner.

S494 is deliberately OFF by default, NOT visually approved or released. This is a bounded first step, not an optimization for 3+ simultaneous families, regional Ns+Cb storm systems, 128-ray quality, or hardware GPU performance. Source and host tests must be labelled accurately; software OpenGL is not hardware qualification.

## Sources consulted before changes

- Khronos OpenGL Wiki, `Shader Compilation` and `GLSL: common mistakes`: compile/link cost and per-program uniforms / optimized-out uniforms.
- LÖVE Shader:hasUniform 11.x official docs: check whether active uniform actually exists.
- Apple OpenGL ES Best Practices: smaller specialized shaders vs branches, compile/link tradeoff.
- WMO International Cloud Atlas, genera and cloud levels: retain ten distinct genera, overlapping levels, Ns/Cb storm exceptions.

## Checkpoint and safety

Parent S493 complete installer 1,590 members, SHA256 `46c6b29549272c147fc3fc618880517894ba5303a31d2b370ef81a502293291a` protected. S492 immediate original ancestor and S491, S490, S476 comparator, S442 anchor remain protected. Public 8.5.6 untouched. Original host ROMs, saves and runtimes never included in distributable mod ZIP or QA archive.

## Research correction discovered in original live-game GPU queue

S494's first source-contract draft incorrectly treated two GPU **modes** as
proof of two WMO **genera**. Original `CinematicAtmos._S137Ambient...`
constructs a far cumulus aggregate with `mode=10` while ordinary cumulus has
`mode=4`. A genuine Yellow original-world test selected both modes and
completed specialized volume frames, but this was one genus, not proof of
mixed WMO cloud pixels. The final selector **requires two distinct WMO family
identities AND exactly two shader modes**; rejects mislabeled descriptors,
StormCell fronts and modes 2/9 (Ns/Cb). Queues such as modes 4/10/8 require a
future three-program / mode-coalescing design and **fallback unchanged** here.
This prevents false visual claims and unapproved shading substitutions.
