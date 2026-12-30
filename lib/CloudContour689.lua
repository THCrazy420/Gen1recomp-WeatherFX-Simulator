-- Post-pruning repair for the procedural rain shield and legacy layer
-- fallback. The generated volumes return before this part of the field.
-- Keep the original SHA-checked master and its binding ABI unchanged.
local M={}
local box=[=[float frontMetric=max(abs(frontU)/(0.91+0.10*(frontEdgeN-0.5)),abs(frontV)/(0.86+0.14*(frontEdgeN-0.5)));
    float frontSupport=1.0-smoothstep(0.76,0.99,frontMetric);
    support=mix(support,frontSupport,frontVolume*nim);]=]
local frame='float frontN=frontVolume*nim;'
-- Outside this rounded support even a saturated lobe has zero density.
-- Keep the separate convective material and its shelf fully reachable.
local edge='float frontEdgeN=wxNoise2'
local outside=[=[
      if (frontVolume==1. && nim==1. && frontConvective==0.) {
        vec2 q698=vec2(frontU*frontU,frontV*frontV);
        if (q698.x+q698.y-.52*min(1.,q698.x*q698.y)>=1.) return 0.;
      }
      float frontEdgeN=wxNoise2]=]
local field=[=[
    // S698. Use the sampled moisture as a placement mask for a soft
    // boundary band. All fields have already been sampled for this layer.
    // The broad field moves the front in lobes, the smaller fields break
    // up the margin. The wet center and outer faces remain independent
    // of camera direction, ray count and texture resolution.
    vec2 frame689=mix(q.xz,vec2(frontU,frontV),frontN);
    vec2 sq689=frame689*frame689;
    float radius689=sqrt(sq689.x+sq689.y-.52*min(1.0,sq689.x*sq689.y));
    float broad698=mix(.36*clipEdgeWave,1.04*(frontEdgeN-.5),frontN);
    float moisture689=.88*(sheetMeso-.5)+.59*(sheetDetail-.5)
        +.57*(macroField-.5)+broad698+.52*(frontLobe-.5);
    // The broad shoulders receive a lighter taper. Dry inlets erode
    // farther into the deck, without cutting holes through the center.
    float recess689=1.-smoothstep(-.53,.24,moisture689);
    // S712. On the advancing side, moist lobes hold together. In the
    // wake, entrainment opens deeper, irregular bays along the very same
    // breaks that thin the sheet. Only the front uses this asymmetry.
    // With a maximum retreat coefficient of .46 the inner .55 stays
    // saturated. No displacement can bring back a rejected column.
    float drying712=moisture689-.54*(frontBreak-.5)+.08*frame689.y;
    float bays712=1.-smoothstep(-.59,.175,drying712);
    float retreat712=(.415-.045*clamp(frame689.y,-1.,1.))*bays712;
    float frontMetric=radius689*(1.0+retreat712);
    float frontSupport=1.0-smoothstep(.843,.995,frontMetric);
    if (layer689) {
      clipMetric=radius689*(1.0+.225*recess689);
      support=1.0-smoothstep(.895,.995,clipMetric);
    }
    support=mix(support,frontSupport,frontN);]=]
local shelfBox=[=[float arcusCenterV=0.80+0.05*(frontEdgeN-0.5);
    float arcusAlong=abs(frontV-arcusCenterV)/(0.24+0.04*frontEdgeN);
    float arcusCross=abs(frontU)/(0.90+0.06*(frontEdgeN-0.5));
    float arcusPlan=(1.0-smoothstep(0.76,1.03,max(arcusAlong,arcusCross)))
      *frontN*frontConvective;]=]
local shelf=[=[float arcusCenterV=.80-.37*retreat712+.05*(frontEdgeN-.5);
    float arcusAlong=abs(frontV-arcusCenterV)/(.24+.04*frontEdgeN);
    float arcusPlan=(1.0-smoothstep(.69,1.03,arcusAlong))
      *(1.0-smoothstep(.86,1.0,frontMetric))*frontN*frontConvective;]=]

local function replace(s,a,b)
  if not s then return end
  local i,j=s:find(a,1,true)
  if not i or s:find(a,j+1,true) then return end
  return s:sub(1,i-1)..b..s:sub(j+1)
end

function M.compile(source)
  local catalog=source:find('#define WX_S16_SOURCE_VOLUME 1',1,true)
  local fallback=source:find('const float s507ScUnderfaceReliefTrial=0.0;',1,true)
  if not (catalog or fallback)
      or source:find('frame689',1,true)
      or not source:find('float sheetDetail=wxNoise2(',1,true)
      or not source:find('float frontBreak=wxNoise2(',1,true)
      or not source:find('float support=1.0-smoothstep(0.78,clipOuter,clipMetric);',1,true)
      or not source:find(box,1,true) then return source end
  local clip='float clipMetric=max(abs(q.x),abs(q.z));'
  local explicit='clipMetric=mix(s501Square,s501Rounded,alt);'
  local s=replace(source,clip,clip..'\n    bool layer689=frontVolume<.5 && volumeMode<3.5;')
  -- Respect explicit experimental supports when their branch survived
  -- pruning. Generated density and member clouds have their own envelope.
  if source:find(explicit,1,true) then s=replace(s,explicit,explicit..' layer689=false;') end
  s=replace(s,edge,outside)
  -- Turn the coarse lattice away from the frontal axes. The same
  -- broad sample feeds the rain margin and the arcus beneath it.
  s=replace(s,'vec2(frontU*2.25,frontV*1.72)',
    'vec2(frontU*2.12+frontV*.83,frontV*1.59-frontU*.65)')
  s=replace(s,box,'')
  s=replace(s,frame,frame..'\n'..field)
  s=replace(s,'float frontOuter=smoothstep(0.56,0.93,max(abs(frontU),abs(frontV)));',
    'float frontOuter=smoothstep(.62,.99,frontMetric);')
  return replace(s,shelfBox,shelf) or source
end
return M
