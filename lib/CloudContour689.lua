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
local origin=[=[vec2 frontRel=wp.xz-volumeCenter.xz;
    float crossHalf=max(1.0,frontHalfExtent.x);
    float alongHalf=max(1.0,frontHalfExtent.y);
    float frontU=dot(frontRel,frontCross)/crossHalf;
    float frontV=dot(frontRel,frontDir)/alongHalf;]=]
local macro='float macroField=wxNoise2(cloudXZ*0.42+vec2(ph*0.037,-ph*0.051));'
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
    bool rain713=frontN==1. && frontConvective==0. &&
        frontS88Core.w<.5 && frontFlankEnvelope==0.;
    float frontEdgeN;
    if (rain713) {
      // In the rain field reuse the advected lobe and sheet samples.
      // Shear the leading rolls with moisture instead of paying for
      // a separate four-corner noise lookup at every incident tap.
      float roll714=13.61*frontU+4.77*frontV+ph*.145
          +3.40*(sheetMeso-.5)-1.84*(frontBreak-.5)+2.20*(frontLobe-.5);
      frontEdgeN=.5+.32*sin(roll714)+.36*(frontLobe-.5);
    } else {
      frontEdgeN=wxNoise2(vec2(frontU*2.12+frontV*.83,frontV*1.59-frontU*.65)+vec2(19.3+ph*.021,-7.7-ph*.017));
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
    // The convective shelf retains its original .46 maximum retreat.
    float drying712=moisture689-.54*(frontBreak-.5)+.08*frame689.y;
    float retreat712;
    if (rain713) {
      // Narrow feeder bands alternate with deeper dry notches. The
      // maximum inward displacement is bounded, so the core stays solid.
      float bays714=1.-smoothstep(-.80,.125,drying712+.38*(frontEdgeN-.5));
      retreat712=(.635-.065*frame689.y)*bays714;
    } else {
      float bays712=1.-smoothstep(-.59,.175,drying712);
      retreat712=(.415-.045*clamp(frame689.y,-1.,1.))*bays712;
    }
    float frontMetric=radius689*(1.0+retreat712);
    if (rain713 && frontMetric>=.995) return 0.;
    // Carry the same lobes up into the visible crown and down into the
    // ragged rain base. Also used by the integrated column profiles.
    float drop714=0.;
    if (rain713) {
      float rim714=smoothstep(.52,.89,radius689);
      frontLobe=mix(frontLobe,frontEdgeN,rim714*.73);
      frontBreak=clamp(frontBreak+rim714*(.68*(frontBreak-.5)+.40*(sheetDetail-.5)),0.,1.);
      drop714=.16*rim714*clamp(.54+.92*(.5-frontBreak)+.66*(.5-frontLobe),0.,1.);
    }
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

-- Compile once from the original byte offsets. Each replacement used to
-- intern the entire shader again. Reject ambiguous or overlapping edits.
local function patch(list,source,anchor,value)
  local a,b=source:find(anchor,1,true)
  if not a or source:find(anchor,b+1,true) then return false end
  list[#list+1]={a,b,value}
  return true
end
local function byOffset(a,b) return a[1]<b[1] end
local function apply(source,list)
  table.sort(list,byOffset)
  local parts,start={},1
  for i=1,#list do
    local e=list[i]
    if e[1]<start then return source end
    parts[#parts+1]=source:sub(start,e[1]-1)
    parts[#parts+1]=e[3]
    start=e[2]+1
  end
  parts[#parts+1]=source:sub(start)
  return table.concat(parts)
end

-- A warm palette encodes the *colour* of direct light even when its
-- intensity is zero. On the standard rain path use the measured strength,
-- with forward scattering concentrated at the lit rim. Leave ambient sky,
-- separate towers and optical diagnostics alone.
local function directLight(s,list)
  local base='vec3 outC=mix(cloudCool,cloudWarm,warmMix);'
  local rim='outC += cloudWarm*(0.018+0.035*shadeH)*(1.0-materialMeanD)*directStrength;'
  if not s or not s:find(rim,1,true) or not s:find(base,1,true) then return end
  local detached=s:find('uniform float frontNativeDetachedOnly;',1,true) and
    '\n#ifdef WX_S16_SOURCE_VOLUME\n        && frontNativeDetachedOnly<.5\n#endif\n' or ''
  local added=patch(list,s,base,[[
    float rim713=1.;
    if (frontVolume>.5 && nim>.5 && frontConvective==0. &&
        frontS88Core.w<.5 && frontS100ProbeMode<.5]]..detached..[[) {
      float mu713=clamp(dot(ray,frontS96LightDir),0.,1.);
      rim713=mu713*mu713;
      warmMix*=clamp(directStrength,0.,1.)*(.72+.28*rim713);
    }
    ]]..base)
  if added and not patch(list,s,rim,'outC += cloudWarm*(0.018+0.035*shadeH)*(1.0-materialMeanD)*directStrength*rim713;') then list[#list]=nil end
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
  local list={}
  local function edit(anchor,value) return patch(list,source,anchor,value) end
  local clip='float clipMetric=max(abs(q.x),abs(q.z));'
  local explicit='clipMetric=mix(s501Square,s501Rounded,alt);'
  if not edit(clip,clip..'\n    bool layer689=frontVolume<.5 && volumeMode<3.5;') then return source end
  -- Respect explicit experimental supports when their branch survived
  -- pruning. Generated density and member clouds have their own envelope.
  if source:find(explicit,1,true) and not edit(explicit,explicit..' layer689=false;') then return source end
  -- Reject empty corners before the macro sample and warp. Move only
  -- within the procedural fallback, after all generated volume returns.
  if not edit(origin,'') then return source end
  if not edit(edge,'') then return source end
  if not edit(macro,origin..outside..'    '..macro) then return source end
  if not edit(box,'') then return source end
  if not edit(frame,frame..'\n'..field) then return source end
  if not edit('float frontOuter=smoothstep(0.56,0.93,max(abs(frontU),abs(frontV)));',
    'float frontOuter=smoothstep(.62,.99,frontMetric);') then return source end
  -- Draw the same dry channels in elevation. The integrated shield
  -- normalizes the two profiles with these displaced endpoints. Even
  -- at .16 recession the upper fade (.53) is above full density (.50),
  -- and the lower top (.54) stays above its own fade (.52).
  if source:find('float s599UpperTop=',1,true) then
    if not edit('float s599LowerTop=.70+.13*frontLobe;',
      'float s599LowerTop=.70+.13*frontLobe-drop714;') then return source end
    if not edit('float s599UpperFade=.69+.13*frontBreak;',
      'float s599UpperFade=.69+.13*frontBreak-drop714;') then return source end
    if not edit('float s599UpperTop=.90+.09*frontLobe;',
      'float s599UpperTop=.90+.09*frontLobe-drop714;') then return source end
  else
    local top='float top=topBase+topAmp*topWave+frontN*((frontBreak-0.5)*0.24+(frontLobe-0.5)*0.14);'
    if not edit(top,top..'\n    top-=.74*drop714;') then return source end
  end
  if not edit(shelfBox,shelf) then return source end
  directLight(source,list)
  return apply(source,list)
end
return M
