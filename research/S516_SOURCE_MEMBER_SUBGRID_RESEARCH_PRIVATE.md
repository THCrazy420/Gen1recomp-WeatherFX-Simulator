# Weather FX S516 — PRIVATE source-member Stratocumulus subgrid

NO PUBLIC RELEASE. Selector `_S516ScSourceAtlasTrial=0` OFF by default. A 33x33
per-region original-world-member lower-height atlas replaces S515's 5x5
approximation when explicitly enabled for research; shared world knots prevent
seam cracks. No added clouds/camera cards/stages, no ROMs, no changes to other
nine WMO families or weather fronts. Requires S512 region+S513/514/515 real
source ownership; failure must fall back to prior renderer.

Source-only tests use fake LÖVE image allocation and are **not** game screenshot
proof. New model samples every valid source member (~75-225 world-unit width)
at 45 world units (not 360), gaining detail but adding per-population CPU atlas
work, texture uploads and one 2D sampler during cloud raymarching. Initial
source CPU regression RMS approximation: 5x5 = 4.945, 33x33 = 0.516; 27,283
source assertions; evaluate shader memory and real Yellow+Crystal original
native screenshots before any ART decision. Preserve S506 preferred comparator,
protected full S509 and downstream exact recovery kits, all original QA.
