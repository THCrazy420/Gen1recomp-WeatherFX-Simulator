# Weather FX S541 regional Stratocumulus research build

Private `8.5.7-dev.411-s541-regional-stratocumulus-private`. Visual status ART NO-GO. S538 is the private comparison checkpoint and S537 is the protected rollback.

S541 registers the persistent generated Stratocumulus tiles on one atmospheric layer, with one wind direction per formation epoch. Each owner packs its share of the same 3D material where neighboring tiles overlap. Wave-like creases and moisture variations continue across tile coordinates. The source remains in two R16F age volumes per resident owner. This is a procedural cloud model. The game supplies its layer band and advection. The density distribution encodes a regional weather pattern rather than integrating water-vapor and heat equations.

## Private comparison

Install in a separate Gen1Recomp content-mod profile using the same method as S538. The full ZIP contains `manifest.json` and `main.lua` at its root. Normal installation leaves the research switches OFF. The existing experimental generated-volume path must be rendering Stratocumulus for the following session settings to have an effect.

```lua
local Gen = G.mods.exports.weather_fx.lib.require('CloudVolumeGenerator414')
Gen._S531AllGenusSourceAnatomyTrial = true
Gen._S538ShearedStratocumulusDeckTrial = true
Gen._S540StratocumulusFoldTrial = true
Gen._S541RegionalStratocumulusTrial = true
```

Use the companion external native driver for the tested scene, actual 24 view samples, camera poses, eligibility settings, and omissions. To select the previous S540 research source, set the last flag to false. For the S538 research source, additionally set the S540 switch to false. The uploader progressively builds a new revision while retaining the previous ready pair. Restart without the driver for the shipped settings.

[Verified S538 parent](https://chatgpt.com/library?file_id=libfile_1a1a7e7dda9c819181434ba39a11230e&account_id=personal) · [Protected rollback recovery](https://chatgpt.com/library?file_id=libfile_ebe89f40aaa4819191f88c0cc1f9169e&account_id=personal) · [S540 source and native evidence](https://chatgpt.com/library?file_id=libfile_0ac3c63b35a881918cdbb2df9950bd42&account_id=personal)
