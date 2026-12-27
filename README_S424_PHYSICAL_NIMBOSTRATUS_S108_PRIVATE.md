# Weather FX S424 — private source-owned S108 regional physical Ns

No promotion. Exact parent S423/dev.298; 8.5.6 public and S423 rollback protected. `CinematicAtmos._S424PhysicalRegionalNsTrial=false` by default.

The real S422 sky volume existed independent of the Ns material in the S108 physical StormCell co-ordered ray. S424 matches a live DistantWeather sourceKey and stable StormCell ID/seed to its exact fused Ns front owner (same front key), converts region center from persistent WeatherWorldSpace, and enlarges ONLY the current-frame front's conservative geometry to the actual regional source footprint; camera position is never a cloud anchor. S424 copies exactly the S422 world-XYZ density function into the S108 shader and REPLACES, rather than adds to, the old flat Ns optical-depth contribution. Same source's Cb VDB retains priority where authored voxels overlap. No new cloud manager, weather or rainfall; no extra shader pass or texture; no increased ray count. Wrong source/remote cloud/old mode/off returns original S423 path.

NOT AAA APPROVED. Separate S422 sky background still contains this regional mass; blending and view-clipping must be native-tested before claiming full physically single-pass compositing or performance. 12-ray software-GL is not 128-ray GPU hardware proof; genuine Yellow/Crystal required. Detached Cb mode4 fallback remains open.
