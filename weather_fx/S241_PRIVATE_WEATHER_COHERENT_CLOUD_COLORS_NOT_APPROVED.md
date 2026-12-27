# Weather FX S241 / 8.5.7-dev.139 — weather-linked cloud colour candidate (PRIVATE)

This source extends S240 without replacing its cloud anatomy, original VDB frames,
S190 cirrus research artwork or public release. Shader alpha, ray budgets, cloud
geometry, source density, front lifecycles and protected releases are untouched.

Preview `WEATHER-LINKED CLOUD COLORS (PRIVATE)` is OFF by default. Its on setting
reads smoothly updated `frame.weather` (cover, rain, snow, cloudShade) and the
existing authoritative WeatherLightingState (incident sun, sky ambient, front
penumbra, cloud illumination). Its shared palette + soft color envelope applies
across ALL real 3D cloud families including ordered storm rendering, not just
S240 cumulus. It does not force all clouds uniformly gray: physically thick
storm undersides, higher sunlit towers, thin ice, sunsets and moons still vary.

Experimental/colorimetric only, not approved AAA artwork, not a claim of all-
weather visual qualification. For exact S240 look switch preview OFF. Compare
identical static native Yellow/Crystal front/upward/FPV cameras in CLEAR,
RAIN_HEAVY, STORM, SNOW_LIGHT, dusk and storm clearing. Monitor GPU costs.

S241 native first palette diagnostic **rejected**: overcast clips billow light/shadow, storm compressed native cloud luminance standard deviation 24.5 to 4.0. Corrected shader uses mostly multiplicative shared-light exposure and soft nonclipping shoulder; both variants preserved in private QA, actual native Yellow/Crystal reassessment pending.
