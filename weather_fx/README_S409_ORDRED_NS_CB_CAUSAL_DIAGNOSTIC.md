# Weather FX S409 - private 3-media attribution on actual S108 ordered march

Exact-parent S408 dev.283; NOT an art-approved or public change.
This research adds developer-only `_S409ChannelIsolationMode = 0` on startup.
Only a successfully bound S405b Field-8 VDB in physical mode 2 and source
recovery mode 2 may activate values 1=3D authored Cb alone or 2=ordered Ns
shield alone. Value zero is bit-identical S408 code path and must remain the
only public/default behavior. Channel switches apply immediately before
actual final S108 per-step `nsTau+coreTau`, not to unused `densityAt` alone.
The detached procedural fallback Cb path is unchanged and reported separately;
no claim that its visual material is isolated by this diagnostic. No source
VDB/light asset or protected original is modified.
Original native Yellow/Crystal required; software-GL at 12 rays is not AAA/GPU acceptance.
