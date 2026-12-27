-- Fronts experimental menu. Short labels fit the Gen 2 panel even when
-- the host has no marquee. The host fallback keeps the full schema labels.
local V=...
local X=V.require("ExperimentalSettings606")
local pages,seen={},{}
local function page(id,label,help,spec)
 local g={id="fronts_"..id,label=label,help=help,keys={},short={},frontPage=true}
 for suffix,name in spec:gmatch("(%w+) ([^\n]+)") do
  local k=suffix=="cull" and "expEarlyCloudCull" or "expS"..suffix
  assert(not seen[k] and (#name<=17) and (X.byKey[k] or suffix=="cull"),k)
  g.keys[#g.keys+1]=k
  g.short[k]=name
  seen[k]=true
 end
 pages[#pages+1]=g
end
page("region","WORLD & WEATHER","Where clouds form, which way layers travel and where storms reach the ground.",[[657 WORLD SEEDS
665 REGIONAL FORECAST
614 LOCAL WIND
591 BACKUP ADVECTION
660 STORM TRACKS
667 RAINBANDS
661 RAIN AT GROUND]])
page("shape","CLOUD SHAPES","Choose how ice cells, middle clouds, towers and low banks form and dissipate.",[[658 SEEDED STRUCTURE
668 CROWNS & LAYERS
671 SEEDED EDGES
621 CUMULUS RELIEF
584 HIGH ICE CELLS
672Layers SHEARED LAYERS
590 MID CLOUD GROWTH
640 LOW CLOUD BANKS
643 BANK VARIATION
645 MOIST CORES
608Ambient EVAPORATION
644 FAINT WISPS]])
page("light","LIGHT & SHADOW","Separate Sun and Moon paths, transmission through higher layers and smooth ray sampling.",[[629 DAY & NIGHT LIGHT
662 LIGHT PATHS
632 SUN & MOON RAYS
666 MOVING SHADOWS
642 LOW BANK LIGHT
695 HALF-RES LIGHT
696 LIGHT SAMPLING
669B SMOOTH SAMPLING
588 ALT. SUN TAPS]])
page("quality","DETAIL & SPEED","Choose source detail and loading cost. Change the view-ray count in the main cloud settings.",[[669 BACKGROUND WORK
624 FINE CUMULUS
625 FOLDED EDGES
607 TURN COVERAGE
631 SHADER MEMORY
671GPU DESKTOP SHADERS
cull EARLY CULLING]])
page("rain","RAIN CLOUD SHAPE","Position, depth and coverage of ordinary rain clouds. Some effects require the specialized cloud shader.",[[592 CLOUD CENTER
593 CLOUD FOOTPRINT
595 WORLD COLUMN
596 VERTICAL DEPTH
597 EXTINCTION
598 LIGHT TRANSPORT
600 LIGHT SCATTERING
599 LAYERED RAIN
601 RAY COVERAGE
602 TERRAIN CLIPPING]])
page("optics","RAIN CLOUD LIGHT","Light inside ordinary rain clouds on supported cloud shaders.",[[603 LIGHT RAY BOUNDS
604 INTERNAL RELIEF
605 TRANSMISSION
630 TWILIGHT LIGHT
634 OPTICAL DEPTH
635 DIFFUSE LIGHT
636 LOWER RELIEF
637 RAGGED BASE
638 OCCUPIED SAMPLES]])
page("storms","STORM DECAY","Optional tests of how the edge of a storm thins. Storm motion and rainfall are under World & Weather.",[[608Front STORM EROSION
609 LOCAL CLEARING
610 LAYER CLEARING
612 EDGE EROSION
613 EDGE MATERIAL]])
page("contact","CLOUD CONTACT","Optional tests for isolated cumulus pairs. Can require extra CPU time and texture memory.",[[615 FIND CONTACTS
617Source PACKED SOURCE
617Upload STAGE TEXTURE
618 SHARED VOLUME
619Fine FINE GRID
619Optics MATERIAL OPTICS
620 SMOOTH TRANSPORT
622 DETAIL TRANSPORT
623 LOCAL MIXING
626 INCIDENT LIGHT
627 OCCUPIED GRID
628 INDIRECT LIGHT
659 RETAIN MIXTURE]])
page("split","CLOUD BREAKUP","Optional tests for persistent low-bank splits. Use a copy of your save. Leave Early Culling off.",[[646 SPLIT DETECTION
647 STAGE FRAGMENTS
648 DRAW FRAGMENTS
649 MIXED SKY
650 MULTIPLE GROUPS
651 HANDOFF LEASE
652 COHERENT HANDOFF
653 EDGE EVAPORATION
654 BREAKUP LIGHT
655 PERSISTENT SPLIT
664 MATURE BREAKUP
656 SAVE FRAGMENTS]])
for _,key in ipairs(X.keys) do assert(seen[key],"Unlisted Fronts option "..key) end
return pages
