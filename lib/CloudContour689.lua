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
local edge='float frontEdgeN=wxNoise2(vec2(frontU*2.25,frontV*1.72)+vec2(19.3+ph*.021,-7.7-ph*.017));'
local outside=[=[
      if (frontVolume==1. && nim==1. && frontConvective==0.) {
        vec2 q698=vec2(frontU*frontU,frontV*frontV);
        if (q698.x+q698.y-.52*min(1.,q698.x*q698.y)>=1.) return 0.;
      }
]=]
local field=[=[
    // S698. Use the sampled moisture as a placement mask for a soft
    // boundary band. All fields have already been sampled for this layer.
    // The broad field moves the front in lobes, the smaller fields break
    // up the margin. The wet center and outer faces remain independent
    // of camera direction, ray count and texture resolution.
    vec2 frame689=mix(q.xz,vec2(frontU,frontV),frontN);
    vec2 sq689=frame689*frame689;
    float radius689=sqrt(sq689.x+sq689.y-.52*min(1.0,sq689.x*sq689.y));
    // Bend the rain margin with its own fine condensation field. Below
    // .424 even the largest retreat stays inside the .62 breakup onset.
    // The shelf still needs the broad sample in convective systems.
    bool rain713=frontN==1. && frontConvective==0. &&
        frontS88Core.w<.5 && frontFlankEnvelope==0.;
    float frontEdgeN=.5;
    if (!rain713 || radius689>.424) {
      vec2 flow713=vec2(frontU*2.12+frontV*.83,frontV*1.59-frontU*.65)+vec2(19.3+ph*.021,-7.7-ph*.017);
      if (rain713) flow713+=vec2(.51*(sheetDetail-.5)-.24*(frontBreak-.5),
                                  .47*(frontBreak-.5)+.29*(sheetDetail-.5));
      frontEdgeN=wxNoise2(flow713);
    }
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
    if (rain713 && frontMetric>=.995) return 0.;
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

-- A warm palette encodes the *colour* of direct light even when its
-- intensity is zero. On the standard rain path use the measured strength,
-- with forward scattering concentrated at the lit rim. Leave ambient sky,
-- separate towers and optical diagnostics alone.
local function directLight(s)
  local base='vec3 outC=mix(cloudCool,cloudWarm,warmMix);'
  local rim='outC += cloudWarm*(0.018+0.035*shadeH)*(1.0-materialMeanD)*directStrength;'
  if not s or not s:find(rim,1,true) or not s:find(base,1,true) then return s end
  local detached=s:find('uniform float frontNativeDetachedOnly;',1,true) and
    '\n#ifdef WX_S16_SOURCE_VOLUME\n        && frontNativeDetachedOnly<.5\n#endif\n' or ''
  local a=replace(s,base,[[
    float rim713=1.;
    if (frontVolume>.5 && nim>.5 && frontConvective==0. &&
        frontS88Core.w<.5 && frontS100ProbeMode<.5]]..detached..[[) {
      float mu713=clamp(dot(ray,frontS96LightDir),0.,1.);
      rim713=mu713*mu713;
      warmMix*=clamp(directStrength,0.,1.)*(.72+.28*rim713);
    }
    ]]..base)
  return replace(a,rim,'outC += cloudWarm*(0.018+0.035*shadeH)*(1.0-materialMeanD)*directStrength*rim713;') or s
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
  s=replace(s,box,'')
  s=replace(s,frame,frame..'\n'..field)
  s=replace(s,'float frontOuter=smoothstep(0.56,0.93,max(abs(frontU),abs(frontV)));',
    'float frontOuter=smoothstep(.62,.99,frontMetric);')
  return directLight(replace(s,shelfBox,shelf)) or source
end
return M
