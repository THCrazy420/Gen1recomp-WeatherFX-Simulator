# Weather FX S534 private generated cloud light scope

Private experiment, defaults OFF, ART NO-GO. Based on exact S533 / 8.5.7-dev.403 (protected rollback).

Only acknowledged S415 generated real 3D R16F clouds with the existing S533 light-source integration can enter the S534 material path. The existing S241 weather colour harmonizer computes a *second* cloudCool/cloudWarm chroma and a low-light minFill after source radiance already used incident Sun, Moon, shadow density and sky RGB. S534 selectively skips this second toning step but retains Beer optical alpha, blended vertex colour, family cap, all original weather/front owners, planetary clock, sky/fog and existing S241 OFF path. Dedicated uniform is reset for every draw; all new features disabled by default.

This does not fix source topology, cloud gaps, exposure/grading of the sky or the 4-GiB Mesa cold compilation. Native Yellow and Crystal stage-logged source A/B and probes required before even considering promotion. No calibrated physical units claimed; lunar exposure still unresolved.

References: Hillaire, 'A Scalable and Production Ready Sky and Atmosphere Rendering Technique', EGSR 2020; Epic Unreal Volumetric Clouds docs on real-time Sky Atmosphere/Sky Light and per-sample atmospheric transmittance; Frostbite Physically Based Sky, Atmosphere and Cloud Rendering (SIGGRAPH 2016).
