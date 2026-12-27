# Weather FX S662 • seeded 3D Fronts

Private engineering build 8.5.7-dev.531. ART NO-GO. Keep your working version and a complete matching save backup. Use a disposable profile. Unpack into one clean Weather FX mod folder, with manifest.json and main.lua at its root. Keep the existing compatible voxel companion. Load only one copy of weather_fx. This archive contains no game, ROM, host, companion or user profile.

## First flight

1. Select **Weather Style → 3D Fronts**. Leave clouds on. Open **Experimental Settings**.
2. Enable **World-seeded cloud births (S657)** and **Seeded cloud structure (S658)**. For stratocumulus, enable **Persistent stratocumulus material (S640)** too. The existing Fronts baseline supplies procedural cloud variety. Existing clouds keep their identities. A saved forecast retains its original world salt.
3. Enable **Regional storm tracks (S660)** for mapped storm systems, then **Front precipitation contact (S661)** to test surface impacts. Let systems approach normally. A regional forecast by itself need not rain on the observer.
4. For directional layer shading, enable **Cloud dawn / night light (S629)** and **Cloud layer light paths (S662)**. If testing long time steps, **Accurate cloud advection (S591)** improves integration. Leave **Early cloud culling** off.
5. To test retention of mixed cumulus, enable S614, S615, S617 Source, S619 Fine, S622 and **Retain mixed cumulus (S659)**. S617 Upload and S618 are also needed for shared drawing. The ordinary storm and cloud experiments work without this contact test.

All six additions default OFF. The menu displays unmet dependencies. S657, S660 and S661 can run with cloud drawing disabled. Turning S657 off affects future supply. Turning S658 off restores the previous generator when a source is requested. Mature mixed contact remains session-local. Existing durable S656 fragment saves can be resumed under their own settings. The S631 compact shader receiver is limited to verified software renderers. Do not assume all experimental paths will execute on a particular GPU.

## Scope and rollback

S657 keeps a bounded history of the moving regional air mass and uses a checked optional ambientCohorts657 record. S660 extends the existing forecast and storm rows. Neither requires modification of a cartridge. Time and camera controls remain independent of the host clock. The accelerated-clock continuity fix may shift celestial positions in existing saves. Switching out of Fronts pauses tracked storms. A world change clears transient state.

High-detail cold generation and contact can stall. Mapped geography, surveyed connections and the six-cell storm budget limit physical tracks. Layer shadows approximate neighbouring clouds. The new source deformation covers ordinary cumulus, stratocumulus and altocumulus. It does not replace the separate organized storm generator. Native game rendering, hardware performance and art approval are pending.

To roll back, close the host. Restore the original S656 folder and matching pre-test profile together. If the original ZIP is missing, the separate S662 recovery kit can reconstruct it from the unmodified S662 full ZIP. Never extract one version over another. Public 8.5.6 remains unchanged.
