# Weather FX S547 · organized storms

A private 3D Fronts preview for Yellow and Crystal. Import the entire installer ZIP through the Gen1Recomp mod manager and enable Weather FX with the matching 3D world renderer.

## Seeing a storm

Choose **Weather FX → Weather Style → 3D Fronts**. Open **3D Fronts: Cloud Decks** and enable **Organized Storm Clouds**. Go outdoors. When an eligible front is active, look toward the weather from outside the precipitation footprint. You can see its lower shelf, rising towers and spreading upper canopy, then approach it. The Director decides when and where storms form. A clear route can have a storm visible in the distance.

For a larger simulated system, also enable **Regional Storm Size**. This applies at the next qualifying regional storm birth. It can produce an isolated cell, a traveling frontal line, a broad canopy or a long-lived shield. Some systems will cross the route. Others will pass to one side. The storm field determines where rain reaches the ground.

**Organized Storm Clouds** and **Regional Storm Size** each start **Off** and can be used independently. Switching the cloud setting off returns the prior rendering. Switching regional size off restores the ordinary size distribution for future births. A living storm completes its original trajectory, including across a save and reload. **Stratocumulus Banks** retains its own Off default and the S546 Sheared Folds comparison.

## Weather and light

Thunderstorms, thundersnow and naturally scheduled Dragon Storms can own these clouds. Primal Heavy Rain can use the geometry when a regional source exists. Dragon Storms have their own density fields and a second sheared upper branch. Sun and Moon positions affect which faces are illuminated. Embedded lightning follows the storm's actual strike. Flash Brightness and Lightning in the weather settings control it.

The storm and the falling precipitation share the same world owner and heading. Two density variants each for regular storms and Dragon Storms are stored under `assets/organized_storms/`. The source constructor is `research/bake_organized_storm547.py`. The renderer is `lib/OrganizedThunderstorm547.lua`. The regional size, trajectory and save behavior use `lib/StormCells.lua` and `lib/RegionalStormSystems420.lua`.

S537 is the protected rollback. The accompanying exact recovery kit supports S547 ↔ S537 and S547 ↔ S546.
