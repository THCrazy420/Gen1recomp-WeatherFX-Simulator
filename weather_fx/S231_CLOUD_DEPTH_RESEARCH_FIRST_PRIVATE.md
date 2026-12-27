# S231 true depth + silhouette / research hypothesis

Source baseline: 8.5.7-dev.128/S230. Public 8.5.6, accepted S204 and protected original S216 volume unchanged. S230 retains the source; S231 is separate and OFF-by-default experimental mode.

Primary official sources:
- Guerrilla, Nubis³ (2023): compressed distance fields, up-rezzed voxel-based modeled detail, sunward/inner light, cloud depth. https://www.guerrilla-games.com/read/nubis-cubed
- Guerrilla, Nubis 2017: weather-authored macro field + Perlin/Worley detail and physical cloud lifecycle. https://www.guerrilla-games.com/read/nubis-authoring-real-time-volumetric-cloudscapes-with-the-decima-engine
- Unreal Engine 5 volumetric cloud: multiple scattering, sun/shadow and skylight ambient occlusion as separate contributions. https://dev.epicgames.com/documentation/en-us/unreal-engine/volumetric-cloud-component-in-unreal-engine
- Unity HDRP: erosion occlusion + powder effect controls. https://docs.unity.cn/Packages/com.unity.render-pipelines.high-definition%4012.1/manual/Override-Volumetric-Clouds.html

S230 failure: only 0.85 to 1.66/255 native ROI appearance shift compared with S216; S230 lower root is too broad and secondary billows are mostly embedded, not visible in silhouette. Existing erosion shrinks brightness instead of visibly pulling material apart.

Falsifiable S231 hypothesis:
1. Raise uneven connected tower heights and express front/rear secondary billows at distinct physically-real 3D coordinates, preserving continuous root material but carving meso valleys.
2. Keep 24 view rays; reuse existing sunward samples to express depth/convexity; bound skylight fill to avoid S229 charcoal failure.
3. Use same time-varying material deformation under manual tear to preserve IDs and verify volume shape changes, not dissolve.
4. Demand real matched Yellow/Crystal Advanced palette FPV native images, close/far/side views, optical A/B, and performance before artwork promotion.

VETO: no dark-charcoal masses, rectilinear clipping, repeating tiered scallops, floating unconnected puffs, or disappearance of cloud bodies due to low-alpha blending; preserve cloud species and source VDB, golden saves. Experimental candidate remains OFF by default pending native review.
