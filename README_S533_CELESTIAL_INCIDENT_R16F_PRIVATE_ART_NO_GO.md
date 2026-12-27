# Weather FX S533 — world-celestial incident light and source-ordered cloud transport (PRIVATE)

Version 8.5.7-dev.403. Source-parent: exact private S532 SHA `7e92ba7abea9f9ef5cee32275037206b914a9f9506c950aa4d3b5cf2a65d1a9c`.

**ALL NEW FLAGS OFF BY DEFAULT. ART NO-GO. NOT RELEASE QUALITY.** Public Weather FX 8.5.6 and ancestors untouched.

## Optical change under explicit QA opt-in

- `CinematicAtmos._S533IncidentTransportTrial=false` only for real, acknowledged `S415` generated R16F clouds. Other cloud owners, historical art paths, front Ns/Cb and non-cloud systems stay unchanged.
- `lib/CloudIllumination533.lua` maps the existing physical-sky `WeatherLightingState` into incident direct (world Sun **or** Moon, matching `_cloudDirectionalLight()` and its shared celestial position) and diffuse sky RGB. The spectrum/tint arrives from the existing atmosphere and celestial computation, not an invented cloud material palette.
- Three existing sunward true-density queries approximate self-shadowing. Anisotropic Henyey–Greenstein-like phase responds to camera-vs-world-light direction. Source RGB is accumulated in the same front-to-back transmittance order as material opacity.
- A source-ordered alpha is recovered from that **same** Beer–Lambert integration, not from the old source-density average. No new card, ray to camera, geometry or opacity constant. Preserve family opacity caps and world IDs.
- One slow optional diagnostic `CinematicAtmos._S533OpticalProbe`: `0` normal, `1` same pixel (R=ordered Beer alpha, G=actual output alpha, B=legacy alpha pre-cap), `2` incident direct RGB, `3` sky ambient RGB. These probes return **opaque false-colour diagnostic pixels**, never beauty screenshots.
- Missing specialized shader uniform fails closed; no partial enable. New flags remain OFF in distributed source. The S532 atomic R16F revision handoff remains independent.

## Scientific interpretation / limits

The S533 sun or moon direct RGB is the *already normalized visual-light intensity and color* computed by the game's celestial system. It is NOT a calibrated absolute W/m^2 spectral radiance model, high-order physically exact path tracer, or proof of all ten WMO cloud types. Lunar direct irradiance, phase and night exposure are still tied to the prior engine's normalized moon light. S533 does not model simultaneous angularly separated sunlight and moonlight at twilight: it uses the higher-priority active celestial source. Indirect sky occlusion uses a bounded low-cost approximation. No height-resolved ground-horizon mask for sunlit cloud tops after sunset. Do not claim AAA realism until those limitations and scene screenshots are tested.

The diffuse sky and direct incident sunlight are already integrated/attenuated upstream, so S533 does NOT multiply the primary cloud's total coverage into its own incident light again; local cloud self-shadowing happens in its own R16F density march. The shader does not amplify/paint source density.

## Research grounding (citations in code report)

- NOAA JetStream, *The Color of Clouds* — near-white Mie scattering of droplets; warm sunset color results from prior atmosphere transmission; thick clouds darken from lost sunlight; sky can provide blue fill.
- E. Bruneton, *Precomputed Atmospheric Scattering* (2017) — separate directional solar radiance, sky ambient irradiance, atmosphere transmittance.
- S. Hillaire, *A Scalable and Production Ready Sky and Atmosphere Rendering Technique*, CGF (2020) — coherent sky lighting, atmospheric path and approximated multiple scattering.
- NVIDIA, *An Approximate Mie Scattering Function for Fog and Cloud Rendering* (SIGGRAPH 2023) — cloud droplets have directional scattering; simple HG is an approximation rather than a complete Mie solver.
- Academic papers on moonlight ground illuminance indicate full Moon direct irradiance is orders of magnitude below noon sunlight; the normalized engine output is not an absolute photometric ratio and requires night exposure calibration before shipping.

## Verification requirements

Original Gen1Recomp 0.3.20 Yellow / Crystal with Battle Art 1.11.0 / 2.1.2, identical Advanced/GBA `redpp` palettes; compare identical weather/camera/time and stabilized source owner. Capture legacy OFF and S533 ON at day/low Sun/night and audit mode 1. Distinguish software GL tests from physical hardware; do not assert unforced fronts, ten-family beauty or Android performance.
