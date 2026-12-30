-- Weather FX 8.1.35 professional connected + persistent whitewater presentation bridge.
--
-- One coherent mesh is built per connected cartridge water body. The original
-- shoreline/terrain stays host-owned, while liquid bodies continue through the
-- host's mature reflective water pass. Load-bearing bodies leave that liquid
-- pass and draw as continuous ice, and rain impacts are one bounded ripple
-- batch. Failure at any point is fail-open: VoxelScene receives its original
-- water draws unchanged.
local V=...
local C={meshes={},lastSector=nil,lastWaveBucket=nil,_origDynamics=nil,currentWaveHeight=0,
  _iceDraws={},_outerIceDraws={},_skinDraws={},_iceMeltDraws={},_liquidDraws={},_outerDraws={},_voidDraws={},_shoreDraws={},_pondDraws={},_pondBedDraws={},_rippleRows={},_textureSlots={},
  _surfaceEntries={},_foamRows={},_mistRows={},_fishRows={},_bobValue=0,_bobLast=nil,_enabled=true,_usingPhysicalSurface=false,
  _whitecapQuads=0,_curlQuads=0,_rapidQuads=0,_shoreFoamQuads=0,_shoreMistQuads=0,_waveKernel=nil,_outerEntry=nil,
  _pondFishCount=0,_pondBodyCount=0,_pondFishVisible=0}
local floor,max,min,sqrt,cos,sin,pi,abs,exp=math.floor,math.max,math.min,math.sqrt,math.cos,math.sin,math.pi,math.abs,math.exp
local TAU=pi*2
local ICE_MOTION_EPS=1e-6
local function motionFactorForBody(b)
  if not b then return 0 end
  if (tonumber(b.openWaterFraction) or 0)>0 then
    local t=max(.16,min(1,tonumber(b.openWaterFraction) or 0));return t*t*(3-2*t)
  end
  if (tonumber(b.ice) or 0)>ICE_MOTION_EPS then return 0 end
  local q=tonumber(b.waveResume);if q==nil then q=1 end
  q=max(0,min(1,q));return q*q*(3-2*q)
end
local function effectiveTide(b)
  return motionFactorForBody(b)>0 and (tonumber(b and b.tide) or 0) or 0
end
local waveSampleAtT,physicalWaveHeightForBody,localWaveHeightForBody
local function req(n) local ok,m=pcall(V.require,n);return ok and m or nil end
local function settingScalar(name,default)
  local S=req("Settings")
  local fn=S and S[name]
  if type(fn)=="function" then
    local ok,v=pcall(fn)
    if ok and tonumber(v) then return tonumber(v) end
  end
  return tonumber(default) or 1
end
-- Centralize optional host/GPU fault containment for this renderer. A failed
-- capability remains fail-open, but the most recent error is retained instead
-- of being silently swallowed at dozens of independent call sites.
local function hostTry(fn,...)
  local ok,a,b,c,d,e,f=pcall(fn,...)
  if not ok then C._lastHostError=tostring(a) end
  return ok,a,b,c,d,e,f
end
local function atan2(y,x)
  if math.atan2 then return math.atan2(y,x) end
  if x>0 then return math.atan(y/x) elseif x<0 and y>=0 then return math.atan(y/x)+pi elseif x<0 then return math.atan(y/x)-pi elseif y>0 then return pi*.5 elseif y<0 then return -pi*.5 end
  return 0
end
local function hash(x,y)
  local n=(x*374761393+y*668265263)%2147483647
  n=(n*48271)%2147483647
  return n/2147483647
end

local function lerp(a,b,t) return a+(b-a)*t end
local function smooth01(t) t=max(0,min(1,t));return t*t*(3-2*t) end
local function valueNoise(x,y,period)
  local x0=floor(x);local y0=floor(y);local tx=smooth01(x-x0);local ty=smooth01(y-y0)
  -- Share wrapped lattice coordinates. Creating a closure for every
  -- octave of every texel made material refreshes generate garbage.
  local ix,iy=x0%period,y0%period
  local jx,jy=(x0+1)%period,(y0+1)%period
  local a=lerp(hash(ix,iy),hash(jx,iy),tx)
  local b=lerp(hash(ix,jy),hash(jx,jy),tx)
  return lerp(a,b,ty)
end
local function iceNoise(x,y,size)
  -- Periodic multi-scale value noise. All octave periods divide the image so
  -- the generated texture wraps without a visible seam across large bodies.
  local n=0
  n=n+valueNoise(x/16,y/16,size/16)*0.52
  n=n+valueNoise(x/8,y/8,size/8)*0.28
  n=n+valueNoise(x/4,y/4,size/4)*0.14
  local fine=valueNoise(x/2,y/2,size/2)
  return n+fine*0.06,fine
end
local function icePixel(x,y,size,coverage,detail,partialRim)
  detail=max(0,min(1,tonumber(detail) or .75))
  local n=iceNoise(x,y,size)
  local n2=iceNoise((x+37)%size,(y+71)%size,size)
  local ax=x/size*TAU;local ay=y/size*TAU
  -- Primary fractures are long, bowed, interrupted fault lines rather than
  -- the old two families of perfectly straight modular stripes. Secondary
  -- branches are finer and only appear in colder/opaquer patches.
  local warp=(n-0.5)*2.6+(n2-0.5)*1.3
  local c1=abs(sin(ax+2*ay+warp))
  local c2=abs(sin(3*ax-ay+0.72*warp+1.7))
  local c3=abs(sin(2*ax+5*ay-0.48*warp+0.4))
  local gate=iceNoise((x+83)%size,(y+19)%size,size)
  local primary=detail>0.12 and ((c1<0.030 and gate>0.34) or (c2<0.018 and gate>0.50))
  local branch=detail>0.52 and (c3<0.012 and gate>0.67 and (c1<0.22 or c2<0.18))
  local nearCrack=detail>0.05 and (c1<(0.036+0.034*detail) or c2<(0.025+0.023*detail))

  -- Cloudy inclusions and tiny trapped-air flecks break the uniform floor look.
  -- ICE SURFACE DETAIL scales presentation only; collision/load-bearing remains
  -- entirely owned by ConnectedWater's authoritative per-cell ice fraction.
  local frost=smooth01((n-(0.50-0.07*detail))/(0.50-0.08*detail)) * (.35+.65*detail)
  local fleck=detail>0.35 and hash((x*13+7)%size,(y*17+11)%size)>(0.995-0.010*detail)
  -- Clear black-ice pockets stay close to the actual deep-water hue. Frost
  -- scatters daylight into restrained slate blue, not an opaque turquoise card.
  -- The whole material uses the same world-stable noise as the liquid bed.
  local r=0.35+0.23*frost+0.045*n2
  local g=0.45+0.24*frost+0.042*n2
  local b=0.52+0.25*frost+0.042*n2
  local a=0.73+0.22*frost
  if nearCrack then r,g,b,a=r*0.90,g*0.94,min(1,b*1.02),min(0.98,a+0.025) end
  if primary or branch then r,g,b,a=r*0.52,g*0.64,b*0.73,0.98 end
  if fleck and not (primary or branch) then r,g,b,a=min(1,r+0.18),min(1,g+0.18),min(1,b+0.16),0.97 end

  if coverage then
    -- Progressive freeze/thaw skin: world-stable islands appear and join as
    -- the body freezes. During thaw the same authority runs backward, exposing
    -- broad LIQUID-WATER openings rather than uniformly fading the entire ice
    -- sheet. ConnectedWater still owns collision/load-bearing state; these are
    -- presentation-only melt pools over the already-rendered water beneath.
    local cov=max(0,min(1,coverage))
    local mask=0.70*n+0.30*n2
    local threshold=1-cov
    local edge=smooth01((mask-threshold+0.07)/0.14)
    -- Winter partial-thaw authority opens whole gameplay cells so collision and
    -- Surf topology remain exact, but a square 16x16 liquid cutout looks like a
    -- missing tile. Its VISUAL skin therefore keeps a world-stable ragged ice
    -- rim over the perimeter of that already-open cell. The centre still shows
    -- real reflective water and the rim owns no collision. This is only used by
    -- the winter-partial thaw skin, never by normal freeze growth/full thaw.
    local onPartialRim=false
    if partialRim then
      local denom=max(1,size-1)
      local edgeDist=min(x,y,size-1-x,size-1-y)/denom
      local rimWidth=.050+.072*(.55*n+.45*n2)
      if edgeDist<rimWidth then
        onPartialRim=true
        local rim=1-smooth01(edgeDist/max(.001,rimWidth))
        edge=max(edge,.56+.40*rim)
      end
    end
    if edge<=0 then return r,g,b,0 end
    local melt=max(0,1-cov)
    if melt>.06 then
      local broad=0.62*n2+0.38*valueNoise((x+11)/8,(y+29)/8,size/8)
      local pool=smooth01((broad-(.84-.48*melt))/.13)
      -- Fully open centres reveal the dynamic liquid material; feathered rims
      -- leave a wet translucent edge so pools grow/shrink smoothly across the
      -- 32 freeze-skin stages instead of popping as circular decals. The
      -- partial-winter rim remains as broken visual ice around that liquid.
      if pool>.88 and not onPartialRim then return r,g,b,0 end
      a=a*(1-pool*(onPartialRim and .28 or .86))
    end
    a=a*(0.32+0.58*edge)
  end
  return r,g,b,a
end
C._icePixel=icePixel

local function textureScaleNow(kind)
  local scale=1
  local Q=req("Quality")
  if Q and type(Q.textureScale)=="function" then
    local ok,v=hostTry(Q.textureScale)
    if ok and tonumber(v) then scale=max(.25,min(1,tonumber(v))) end
    -- AUTO can climb High -> Max shortly after first presentation. Keep the
    -- small repeat samplers on their final 64/32 px grids across that change.
    -- Every explicit texture choice and manual tier keeps its exact size.
    if scale==.75 and (kind=="water" or kind=="foam" or kind=="fish" or kind=="pondBed")
        and Q.autoEnabled and Q.tier then
      local S=req("Settings")
      if S and S.get and S.get("textureDetail")=="quality" and Q.autoEnabled() and Q.tier()=="high" then
        scale=1
      end
    end
  end
  return scale
end

local ICE_SKIN_STAGES=32
local ICE_MELT_STAGES=16

-- Surface melt belongs to the same connected-water ice authority as freeze/thaw.
-- It is presentation-only while a cell is still load-bearing; true holes are
-- never faked here. The existing per-cell thaw state opens the real reflective
-- water only after that exact cell loses load-bearing authority.
local function iceMeltSunlight()
  local WL=req("WeatherLightingState")
  if WL and type(WL.peek)=="function" then
    local ok,q=hostTry(WL.peek)
    if ok and q then
      if q.receiverSunIntensity~=nil then return max(0,min(1,tonumber(q.receiverSunIntensity) or 0)) end
      return max(0,min(1,(tonumber(q.sunIntensity) or 0)*(tonumber(q.directSunTransmittance) or 1)))
    end
  end
  local CE=req("CelestialEngine")
  if CE and type(CE.state)=="function" then
    local ok,q=hostTry(CE.state)
    if ok and q then return max(0,min(1,tonumber(q.sunLight) or tonumber(q.directLight) or 0)) end
  end
  return 0
end
local function iceSurfaceMeltFactor(b,sun,detail)
  if not b then return 0 end
  detail=max(0,min(1,tonumber(detail) or .75))
  if detail<=0 then return 0 end
  local ice=max(0,min(1,tonumber(b.ice) or 0))
  if ice<=ICE_MOTION_EPS then return 0 end
  local temp=tonumber(b.temp) or 0
  local warm=temp>0 and smooth01(min(1,temp/7.5)) or 0
  local breakup=smooth01(min(1,max(0,(1-ice)/.68)))
  -- Warm sun can make shallow meltwater puddles on otherwise solid ice before
  -- structural breakup begins. As authoritative ice fraction falls, puddles
  -- become larger/more numerous until genuine open-water cells take over.
  -- Once above-freezing warmth is meaningful, the top film should become
  -- visibly wet before structural authority opens a cell. Keep weak shoulder
  -- temperatures subtle, but a genuinely warm still-load-bearing sheet gets
  -- enough coverage to read as liquid puddles in normal 35-degree/third views.
  local surface=warm*(.40+.45*max(0,min(1,tonumber(sun) or 0)))
  -- Calm winter daylight can melt the top skin while the deeper sheet remains
  -- mechanically load-bearing. Preserve visible puddles even if the body's
  -- bulk temperature is still catching up from deep cold; real holes continue
  -- to come only from ConnectedWater's per-cell collision authority.
  if tostring(b.winterThawMode or '')=='partial' then
    surface=max(surface,.22+.28*max(0,min(1,tonumber(sun) or tonumber(b.winterSolar) or 0)))
  end
  return max(0,min(1,max(surface,breakup*.78)*detail))
end
C._iceSurfaceMeltFactor=iceSurfaceMeltFactor

-- Rain rings already use real annular geometry. Keep the material 1-D across
-- that annulus so each segment joins into a clean circle instead of stamping a
-- tiny circular image twelve times and creating star/cross artifacts in FPV.
local function rippleMaterialAlpha(u,detail)
  u=max(0,min(1,tonumber(u) or 0));detail=max(0,min(1,tonumber(detail) or .75))
  local primary=exp(-((u-0.64)*(u-0.64))/0.0105)
  local echo=exp(-((u-0.24)*(u-0.24))/0.0075)
  local edgeFade=max(0,min(1,u/.10))*max(0,min(1,(1-u)/.10))
  return min(.80,(0.68*primary+0.24*echo)*edgeFade*detail)
end
C._rippleMaterialAlpha=rippleMaterialAlpha

-- Quantised large-scale atmosphere tint for the water material. True reflected
-- scene content remains host-owned; this base reacts to cloud cover, storm and
-- time-of-day so reflected water never sits on one fixed blue substrate.
local function waterAtmosphereTone()
  -- Reflected scene content remains host-owned, but the fallback/base substrate
  -- now samples the same sky/cloud/light state as clouds and fog. This keeps a
  -- blue opening, storm-dark horizon, moonlit night or warm low-sun atmosphere
  -- coherent even on the cheap reflection rung without inventing a second sun.
  local WL=req("WeatherLightingState")
  if WL and type(WL.peek)=="function" then
    local ok,st=hostTry(WL.peek)
    if ok and st then
      local sky=st.skyAmbientColor or st.horizonColor or {.24,.48,.86}
      local hor=st.horizonColor or sky
      local sr=(tonumber(sky[1]) or .24)*.42+(tonumber(hor[1]) or .66)*.58
      local sg=(tonumber(sky[2]) or .48)*.42+(tonumber(hor[2]) or .73)*.58
      local sb=(tonumber(sky[3]) or .86)*.42+(tonumber(hor[3]) or .82)*.58
      local storm=max(0,min(1,tonumber(st.stormDarkness) or 0))
      local cloud=max(0,min(1,tonumber(st.cloudShadowFactor) or tonumber(st.cloudAttenuation) or 0))
      local front=max(0,min(1,tonumber(st.frontPenumbra) or 0))
      local over=max(storm,cloud*.82,front*.82)
      local detail=max(.25,min(1,settingScalar("waterWeatherDetailScale",.80)))
      local dark=1-over*.30*detail
      local r=max(.025,min(.18,(.024+.105*sr)*dark))
      local g=max(.10,min(.36,(.075+.155*sg)*dark))
      local b=max(.20,min(.58,(.130+.315*sb)*dark))
      local sun=max(0,min(1,st.receiverSunIntensity~=nil and (tonumber(st.receiverSunIntensity) or 0) or ((tonumber(st.sunIntensity) or 0)*(tonumber(st.directSunTransmittance) or 1))))
      local moon=max(0,min(1,st.receiverMoonIntensity~=nil and (tonumber(st.receiverMoonIntensity) or 0) or ((tonumber(st.moonIntensity) or 0)*(tonumber(st.directMoonTransmittance) or 1))))
      local function bucket(v,n) return floor(max(0,min(.999,tonumber(v) or 0))*n) end
      local code=table.concat({bucket(sr,8),bucket(sg,8),bucket(sb,8),bucket(over,5),bucket(sun,5),bucket(moon,3)},":")
      return r,g,b,code,over
    end
  end
  local cloud,storm,precip=0,0,0
  local WC=req("WorldClimate")
  if WC and type(WC.peek)=="function" then
    local ok,q=hostTry(WC.peek)
    if ok and q then cloud=max(0,min(1,tonumber(q.cloud) or 0));storm=max(0,min(1,tonumber(q.storm) or 0));precip=max(0,min(1,tonumber(q.precip) or 0)) end
  end
  local direct,sun,moon,warm,hour,ambient=0,0,0,0,12,.30
  local CE=req("CelestialEngine")
  if CE and type(CE.state)=="function" then
    local ok,q=hostTry(CE.state)
    if ok and q then
      direct=max(0,min(1,tonumber(q.directLight) or 0));sun=max(0,min(1,tonumber(q.sunLight) or 0));moon=max(0,min(1,tonumber(q.moonLight) or 0))
      warm=max(0,min(1,tonumber(q.sunsetWarmth) or 0));hour=tonumber(q.hour) or hour;ambient=max(0,min(1,tonumber(q.ambient) or ambient)
      )
      if q.optics and tonumber(q.optics.cloud) then cloud=max(cloud,max(0,min(1,tonumber(q.optics.cloud)))) end
    end
  end
  local night=1-max(0,min(1,sun*1.65+ambient*.55))
  local over=max(cloud,storm*.92,precip*.55)
  local detail=max(.25,min(1,settingScalar("waterWeatherDetailScale",.80)))
  local r=.052+(.018*direct+.020*moon+.028*warm-.014*over)*detail
  local g=.205+(.052*direct+.022*moon+.014*warm-.055*over-.020*night)*detail
  local b=.390+(.075*direct+.050*moon-.018*warm-.070*over-.030*night)*detail
  r,g,b=max(.025,min(.18,r)),max(.10,min(.36,g)),max(.20,min(.58,b))
  local function bucket(v,n) return floor(max(0,min(.999,v))*n) end
  local code=table.concat({bucket(cloud,5),bucket(storm,4),bucket(direct,5),bucket(moon,3),bucket(warm,4),bucket((hour%24)/24,6)},":")
  return r,g,b,code,over
end
C._waterAtmosphereTone=waterAtmosphereTone

local function imageFrom(kind)
  local slot=kind.."Texture"
  if not (love and love.image and love.graphics and love.image.newImageData and love.graphics.newImage) then return nil end
  local partialSkinStage=tonumber(kind:match("^icePartialSkin(%d+)$"))
  local skinStage=tonumber(kind:match("^iceSkin(%d+)$")) or partialSkinStage
  local meltStage=tonumber(kind:match("^iceMelt(%d+)$"))
  local isIceBase=kind=="ice" or skinStage~=nil
  local isIceSized=isIceBase or meltStage~=nil
  local base=isIceSized and 128 or ((kind=="water" or kind=="foam" or kind=="ripple" or kind=="mist" or kind=="fish") and 64 or ((kind=="pondBed" or kind=="marineBed") and 32 or 4))
  local minEdge=isIceSized and 32 or (kind=="fish" and 32) or ((kind=="water" or kind=="foam" or kind=="ripple" or kind=="mist") and 16 or ((kind=="pondBed" or kind=="marineBed") and 8 or 4))
  local scale=textureScaleNow(kind)
  -- Generated materials are periodic procedural textures, so resizing them does
  -- not delete authored art. Quantise to a multiple of 16/8 where practical so
  -- the periodic ice/value-noise octaves remain exact at every tier.
  local quantum=isIceSized and 16 or ((base>=64) and 8 or ((base>=32) and 4 or 1))
  local size=max(minEdge,floor(base*scale/quantum+.5)*quantum)
  local sizeSlot=slot.."Size";local keySlot=slot.."Key"
  local waterR,waterG,waterB,waterTone,waterOver=.055,.205,.385,"base",0
  if kind=="water" or meltStage then waterR,waterG,waterB,waterTone,waterOver=waterAtmosphereTone() end
  local iceDetail=isIceSized and max(0,min(1,settingScalar("iceSurfaceDetailScale",.75))) or .75
  local rippleDetail=(kind=="ripple") and max(0,min(1,settingScalar("rainRippleScale",.75))) or .75
  local materialDetailKey=(isIceSized and string.format("ice%.2f",iceDetail)) or (kind=="ripple" and string.format("rip%.2f",rippleDetail)) or "static"
  local cacheKey=tostring(size).."|"..((kind=="water" or meltStage) and (waterTone.."|"..materialDetailKey) or materialDetailKey)
  if C[slot] and C[keySlot]==cacheKey then return C[slot] end
  if C[slot] and C[slot].release then hostTry(C[slot].release,C[slot]) end
  C[slot],C[sizeSlot],C[keySlot]=nil,nil,nil
  local d=love.image.newImageData(size,size)
  -- Thirty-two optically successive frost/melt steps make breakup visibly
  -- slower and smoother without changing gameplay collision or water authority.
  local coverage=skinStage and (0.040+0.038*skinStage) or nil
  -- Allocated ONCE per fish texture rebuild, not once per texture pixel.
  local fishPalettes=kind=="fish" and {
    {.79,.89,.91}, -- minnow: clean bright silver and a thin blue-grey lateral line
    {.53,.74,.90}, -- trout: cool, visibly blue silver with discrete dark spots
    {.68,.77,.33}, -- perch: yellow-green with broad dark vertical bars
    {.97,.67,.31}, -- carp: warm copper with low-contrast overlapping scales
    {.34,.67,.63}, -- eel: dark teal, elongated uninterrupted body
    {.90,.89,.72}, -- shad: pearl-silver with one restrained green-grey bar
    {.99,.88,.58}, -- angelfish: pale gold with deep, widely spaced dark bars
  } or nil
  for y=0,size-1 do for x=0,size-1 do
    if isIceBase then
      d:setPixel(x,y,icePixel(x,y,size,coverage,iceDetail,partialSkinStage~=nil))
    elseif meltStage then
      -- Dynamic meltwater puddles on ALL connected solid ice. Three world-stable
      -- noise scales create mixed small/medium/large pools; increasing stages
      -- lower their thresholds so pools expand and merge naturally during thaw.
      local m=max(0,min(1,meltStage/ICE_MELT_STAGES))
      local n1=iceNoise(x,y,size)
      local n2=valueNoise((x+19)/8,(y+47)/8,size/8)
      local n3=valueNoise((x+61)/16,(y+7)/16,size/16)
      local small=smooth01((n1-(.77-.30*m))/.12)
      local medium=smooth01((n2-(.80-.38*m))/.14)
      local large=smooth01((n3-(.86-.46*m))/.16)
      local pool=max(small*.46,medium*.74,large)
      local edge=smooth01(min(1,pool*1.45))
      local glint=.5+.5*sin((x*.61+y*.23)/size*TAU*2.0+n2*1.7)
      -- Meltwater must read as LIQUID against pale/frosted ice, while still
      -- inheriting the same weather/time-of-day water tone. Darken the body
      -- response slightly and retain a restrained moving-sky-style glint.
      local r=max(0,min(1,waterR*.72+.022*glint))
      local g=max(0,min(1,waterG*.82+.034*glint))
      local b=max(0,min(1,waterB*.92+.050*glint))
      local a=max(0,min(.86,edge*(.34+.58*m)*iceDetail))
      d:setPixel(x,y,r,g,b,a)
    elseif kind=="water" then
      -- Broad and fine world-stable variation is material colour only. The
      -- silhouette is real displaced geometry below; this keeps the safe
      -- non-reflective fallback from ever reading as a solid blue card.
      local n,f=iceNoise(x,y,size)
      local band=0.5+0.5*sin((x*0.72+y*0.31)/size*TAU*3.0+(n-0.5)*1.8)
      local r=waterR+0.030*n+0.014*band
      local g=waterG+0.085*n+0.026*f
      local b=waterB+0.112*n+0.043*band
      local mute=1-0.16*waterOver
      local lum=(r+g+b)/3;r=lum+(r-lum)*mute;g=lum+(g-lum)*mute;b=lum+(b-lum)*mute
      d:setPixel(x,y,max(0,min(1,r)),max(0,min(1,g)),max(0,min(1,b)),1)
    elseif kind=="foam" then
      -- Broken bubbly whitewater with a hard-enough alpha field for the voxel
      -- cutout renderer. It looks like aerated water rather than a white decal.
      local n=iceNoise(x,y,size);local f=valueNoise((x+17)/2,(y+29)/2,size/2)
      local strand=0.5+0.5*sin((x*1.7+y*0.53)/size*TAU*5.0+(n-0.5)*3.2)
      local a=((0.58*n+0.42*f+0.16*strand)>0.59) and 0.92 or 0.18
      local c=0.82+0.16*max(n,f)
      d:setPixel(x,y,c,min(1,c+0.035),1.0,a)
    elseif kind=="ripple" then
      -- The mesh is already an annulus. A circular texture here used to be
      -- remapped independently onto every one of the 12 ring segments, which
      -- produced repeated star/cross shapes in FPV. Treat U as the radial
      -- coordinate of the annulus instead: soft bands become true concentric
      -- wave crests with no camera-facing spokes and no extra geometry.
      local u=(x+0.5)/size
      local a=rippleMaterialAlpha(u,rippleDetail)
      d:setPixel(x,y,0.76,0.93,1.0,a)
    elseif kind=="mist" then
      local dx,dy=(x+0.5)/size-0.5,(y+0.5)/size-0.5
      local edge=max(0,1-abs(dx)*1.7);local vertical=max(0,1-(dy+0.08)*(dy+0.08)*3.4)
      local n=iceNoise(x,y,size);local wisps=0.55+0.45*valueNoise((x+11)/4,(y+37)/4,size/4)
      local a=max(0,min(.62,edge*vertical*wisps*(0.22+0.40*n)))
      d:setPixel(x,y,0.91,0.96,1.0,a)
    elseif kind=="pondBed" then
      -- A muted silt/pebble bed gives translucent authored ponds bounded depth
      -- instead of exposing the generic world-underlay colour underneath them.
      local n=iceNoise(x,y,size);local peb=hash(x*5+13,y*7+29)
      local r=0.20+0.14*n;local g=0.18+0.11*n;local b=0.105+0.075*n
      if peb>0.94 then r,g,b=r+0.12,g+0.11,b+0.09 end
      d:setPixel(x,y,min(1,r),min(1,g),min(1,b),1)
    elseif kind=="marineBed" then
      -- Real depth-tested subsurface colour, NOT a screen-space tint or a
      -- second water surface. At high downward transmission the backdrop
      -- can be sunset/void sky (orange/red) without a seabed beneath it.
      -- Keep an underwater blue-green floor BELOW every real fish and water
      -- wave; this remains hidden behind land and behind opaque grazing water.
      local n=iceNoise(x,y,size);local m=hash(x*7+17,y*11+29)
      local sand=m>.976 and .035 or 0
      d:setPixel(x,y,0.030+.026*n+sand,0.105+.065*n+sand,0.195+.105*n+sand,1)
    elseif kind=="fish" then
      -- Seven distinct natural species hues in ONE pre-existing fish texture.
      -- Each profiled world-space fish retains its immutable birth species;
      -- UV sampling chooses that species band, not a camera-selected slot.
      -- All body/fins/eyes still share one material, mesh and draw call.
      local species=min(7,1+floor(y*7/size))
      local col=fishPalettes[species]
      -- Species-specific pigmentation is painted into the EXISTING world
      -- texture atlas once on rebuild.  No camera overlay, extra fish, texture
      -- allocation, sprite, or shader/Water ownership change.  The old single
      -- subtle stripe made distant perch/angelfish and minnow/shad alike.
      -- Use broad stable anatomical colour patches which survive the original
      -- material's linear minification in real 35-degree water views.
      local n=hash(x*3+5,y*5+11)
      local u=(x+.5)/size
      local light=(n-.5)*.048
      if species==1 then -- minnow, one quiet silver flank mark
        if u>.43 and u<.55 then light=light-.18 end
      elseif species==2 then -- trout, spaced distinctive freckles
        if hash(floor(x/5)+17,floor(y/4)+29)>.72 then light=light-.29 end
      elseif species==3 then -- perch, broad regular dark vertical bars
        if floor(u*5)%2==0 then light=light-.23 end
      elseif species==4 then -- carp, small warm scale flecks
        if hash(floor(x/4)+31,floor(y/4)+43)>.72 then light=light+.09 end
      elseif species==5 then -- eel, uninterrupted deep-teal body
        if u>.58 and u<.68 then light=light+.09 end
      elseif species==6 then -- shad, single restrained dark shoulder mark
        if u>.69 and u<.82 then light=light-.21 end
      elseif species==7 then -- angelfish, fewer high-contrast dark bars
        if floor(u*3)%2==0 then light=light-.16 end
      end
      d:setPixel(x,y,max(0,min(1,col[1]+light)),
        max(0,min(1,col[2]+light)),max(0,min(1,col[3]+light)),1)
    else
      local n=hash(x,y)
      d:setPixel(x,y,0.105+n*.025,0.275+n*.035,0.39+n*.045,1)
    end
  end end
  local t=love.graphics.newImage(d);t:setFilter("linear","linear");t:setWrap("repeat","repeat")
  -- 8.1.81: once the GPU image owns the generated pixels, retire the CPU-side
  -- ImageData immediately instead of waiting for a later Lua collection.
  if d and type(d.release)=="function" then hostTry(d.release,d) end
  C[slot]=t;C[sizeSlot]=size;C[keySlot]=cacheKey;C._textureSlots=C._textureSlots or {};C._textureSlots[slot]=true
  return t
end

local function iceTextureForStage(stage)
  stage=max(1,min(ICE_SKIN_STAGES,floor(tonumber(stage) or 1)))
  return imageFrom("iceSkin"..stage)
end
local function icePartialTextureForStage(stage)
  stage=max(1,min(ICE_SKIN_STAGES,floor(tonumber(stage) or 1)))
  return imageFrom("icePartialSkin"..stage)
end
local function iceMeltTextureForStage(stage)
  stage=max(1,min(ICE_MELT_STAGES,floor(tonumber(stage) or 1)))
  return imageFrom("iceMelt"..stage)
end

local function meshForBody(b,V3,uvScale,tag)
  uvScale=uvScale or 32;tag=tag or "water"
  local key=b.signature.."|"..tag
  -- Dynamic breakup changes only on the slower ice tick. Retire the prior
  -- fragment generation before allocating another, bounded to ONE / body.
  if b._thawFragmentParent then
    local parent=b._thawFragmentParent
    -- A thaw fragment can own more than one material/geometry role in the SAME
    -- frame (for example the load-bearing ice slab plus its melt overlay).
    -- The old single `_lastFragmentMeshKey` made the second role release the
    -- first mesh after it had already been queued in `_iceDraws`, producing a
    -- released-mesh submission later in drawAfterWater(). Keep one bounded key
    -- per role/tag instead; each tag still retires its own previous generation.
    local keys=parent._lastFragmentMeshKeys
    if type(keys)~="table" then keys={};parent._lastFragmentMeshKeys=keys end
    local previous=keys[tag]
    if previous and previous~=key then
      local old=C.meshes[previous]
      if old and old.mesh and old.mesh.release then hostTry(old.mesh.release,old.mesh) end
      C.meshes[previous]=nil
    end
    keys[tag]=key
    -- Clear the legacy single-key owner if a hot-reloaded parent carries it.
    -- Never release it here: it may be the same mesh referenced by an active
    -- draw row from the previous frame and will be reclaimed by normal cache
    -- retirement/invalidate once no current tag owns it.
    parent._lastFragmentMeshKey=nil
  end
  if b._thawSkinParent then
    local parent=b._thawSkinParent
    if parent._lastThawSkinMeshKey and parent._lastThawSkinMeshKey~=key then
      local old=C.meshes[parent._lastThawSkinMeshKey]
      if old and old.mesh and old.mesh.release then hostTry(old.mesh.release,old.mesh) end
      C.meshes[parent._lastThawSkinMeshKey]=nil
    end
    parent._lastThawSkinMeshKey=key
  end
  local cached=C.meshes[key]
  if cached and cached.rectCount==#b.rects then return cached.mesh end
  if not (love and love.graphics and love.graphics.newMesh and V3 and V3.FORMAT) then return nil end
  local verts={}
  local function v(x,y,z,u,w) verts[#verts+1]={x,y,z,u,w,1} end
  for _,r in ipairs(b.rects) do
    local y=b._thawFragmentParent and -1.92 or -2
    local u0,v0,u1,v1=r.x0/uvScale,r.z0/uvScale,r.x1/uvScale,r.z1/uvScale
    v(r.x0,y,r.z0,u0,v0);v(r.x1,y,r.z0,u1,v0);v(r.x1,y,r.z1,u1,v1)
    v(r.x0,y,r.z0,u0,v0);v(r.x1,y,r.z1,u1,v1);v(r.x0,y,r.z1,u0,v1)
  end
  if tag=="iceBlock" then
    -- Load-bearing frozen water is a shallow solid slab, not just a texture on
    -- the liquid plane. Only exposed perimeter faces are emitted, so adjacent
    -- frozen cells remain one coherent block and there is no internal overdraw.
    local cells={};for _,c in ipairs(b.cells or {}) do cells[tostring(c.gx)..":"..tostring(c.gz)]=true end
    -- Frozen water gets a thin visible perimeter, not a one-pixel-deep pale
    -- block. Never alter cartridge collision authority or walkability here.
    local y0,y1=b._thawFragmentParent and -1.92 or -2.0,-2.68;local cellSize=tonumber(b.cellSize) or 16
    local function exposed(x,z)
      local cw=C._CW
      if cw and type(cw.visualBodyAt)=='function' then
        local ok,other=hostTry(cw.visualBodyAt,(x+.5)*cellSize,(z+.5)*cellSize)
        if ok and other and other~=b and other~=b._thawFragmentParent then return false end -- no wall into the next sea
      end
      return true
    end
    local function side(x0,z0,x1,z1)
      local len=max(abs(x1-x0),abs(z1-z0),1);local uu=len/cellSize
      v(x0,y0,z0,0,0);v(x1,y0,z1,uu,0);v(x1,y1,z1,uu,1)
      v(x0,y0,z0,0,0);v(x1,y1,z1,uu,1);v(x0,y1,z0,0,1)
    end
    for _,c in ipairs(b.cells or {}) do
      local gx,gz=c.gx,c.gz;local x0,z0=gx*cellSize,gz*cellSize;local x1,z1=x0+cellSize,z0+cellSize
      if not cells[tostring(gx-1)..":"..tostring(gz)] and exposed(gx-1,gz) then side(x0,z1,x0,z0) end
      if not cells[tostring(gx+1)..":"..tostring(gz)] and exposed(gx+1,gz) then side(x1,z0,x1,z1) end
      if not cells[tostring(gx)..":"..tostring(gz-1)] and exposed(gx,gz-1) then side(x0,z0,x1,z0) end
      if not cells[tostring(gx)..":"..tostring(gz+1)] and exposed(gx,gz+1) then side(x1,z1,x0,z1) end
    end
  end
  local ok,m=hostTry(love.graphics.newMesh,V3.FORMAT,verts,"triangles","static")
  if not ok then return nil end
  C.meshes[key]={mesh=m,rectCount=#b.rects};return m
end

-- Authoritative cells are immutable during a topology epoch. Group their
-- freeze skin into three world-space shore-distance bands (actual shoreline,
-- one cell in, and interior). Build ONCE per topology, never per ice update.
-- This changes visual coverage only: every cell still uses its real body's
-- existing load-bearing, temperature, tide, and thaw-clock state.
local function iceGrowthBands(b,V3)
  local cells=b and b.cells or {}
  if (b.visualOnly and not b.voidWater) or #cells<2 or #cells>2048 or not love or not love.graphics
      or not love.graphics.newMesh or not V3 or not V3.FORMAT then return nil end
  local size=tonumber(b.cellSize) or 16
  if size<=0 then return nil end
  local topo=tostring(C._CW and C._CW._topologyKey or '')
  local key=tostring(b.signature)..'|iceGrowth|'..topo..'|'..size..'|'..#cells
  local cache=C._iceGrowthCache
  if cache and cache.topology~=topo then
    for _,group in pairs(cache.entries) do
      for _,m in pairs(group) do if m.release then hostTry(m.release,m) end end
    end
    C._iceGrowthCache=nil;cache=nil
  end
  if not cache then
    cache={topology=topo,entries={},count=0}
    C._iceGrowthCache=cache
  end
  if cache.entries[key] then return cache.entries[key] end
  if cache.count>=48 or (cache.cells or 0)+#cells>6000 then return nil end
  -- An entire stream-loaded town cannot allocate unlimited frosted quads.
  local set={}
  local function cellkey(x,z) return tostring(x)..':'..tostring(z) end
  for _,cell in ipairs(cells) do set[cellkey(cell.gx,cell.gz)]=true end
  local near={};local fringe={}
  local function isShore(x,z)
    if set[cellkey(x,z)] then return false end
    local cw=C._CW
    if cw and type(cw.visualBodyAt)=='function' then
      local ok,other=hostTry(cw.visualBodyAt,(x+.5)*size,(z+.5)*size)
      if ok and other then return false end -- next to WATER, not land
    end
    return true
  end
  for _,cell in ipairs(cells) do
    local x,z=cell.gx,cell.gz
    if isShore(x-1,z) or isShore(x+1,z) or isShore(x,z-1) or isShore(x,z+1) then
      near[cellkey(x,z)]=true
    end
  end
  if not next(near) then return nil end -- all edges are streamed water
  for _,cell in ipairs(cells) do
    local x,z=cell.gx,cell.gz
    if not near[cellkey(x,z)] and (near[cellkey(x-1,z)] or near[cellkey(x+1,z)]
        or near[cellkey(x,z-1)] or near[cellkey(x,z+1)]) then fringe[cellkey(x,z)]=true end
  end
  local vertGroups={{},{},{}}
  local function quad(g,x,z)
    local x1,z1=x+size,z+size;local u0,v0,u1,v1=x/192,z/192,x1/192,z1/192
    g[#g+1]={x,-2,z,u0,v0,1};g[#g+1]={x1,-2,z,u1,v0,1};g[#g+1]={x1,-2,z1,u1,v1,1}
    g[#g+1]={x,-2,z,u0,v0,1};g[#g+1]={x1,-2,z1,u1,v1,1};g[#g+1]={x,-2,z1,u0,v1,1}
  end
  for _,cell in ipairs(cells) do
    local k=cellkey(cell.gx,cell.gz)
    local g=near[k] and 1 or fringe[k] and 2 or 3
    quad(vertGroups[g],cell.gx*size,cell.gz*size)
  end
  local groups={}
  for band=1,3 do
    if #vertGroups[band]>0 then
      local ok,mesh=hostTry(love.graphics.newMesh,V3.FORMAT,vertGroups[band],'triangles','static')
      if not (ok and mesh) then
        for _,m in pairs(groups) do if m.release then hostTry(m.release,m) end end
        return nil
      end
      groups[band]=mesh
    end
  end
  cache.entries[key]=groups;cache.count=cache.count+1;cache.cells=(cache.cells or 0)+#cells
  return groups
end

-- Winter partial-thaw collision remains exact whole-cell authority, but a bare
-- open 16x16 gameplay cell reads as a square missing tile in 3D. Build a
-- deterministic visual-only ice rim around each authoritative open cell. The
-- centre remains real reflective water; this geometry owns no collision and
-- never changes ConnectedWater topology. Every cell gets a different world-
-- stable octagonal pool outline, so sparse melt holes look like irregular
-- puddles instead of a repeated checkerboard cutout.
local function partialThawPoolPoints(gx,gz,size,stage)
  size=max(4,tonumber(size) or 16)
  stage=max(1,min(ICE_SKIN_STAGES,floor(tonumber(stage) or 1)))
  local x0,z0=(tonumber(gx) or 0)*size,(tonumber(gz) or 0)*size
  local cx,cz=x0+size*.5,z0+size*.5
  -- A tiny deterministic centre drift prevents rows of pools lining up even
  -- when the authoritative thaw sampler happens to select a regular cadence.
  local hcx=hash((gx or 0)*17+53,(gz or 0)*29+97)
  local hcz=hash((gx or 0)*31+11,(gz or 0)*13+71)
  cx=cx+(hcx-.5)*size*.11;cz=cz+(hcz-.5)*size*.11
  local iceCover=(stage-1)/max(1,ICE_SKIN_STAGES-1)
  local baseR=size*(.325-.072*iceCover)
  -- Cover the COMPLETE authoritative cell perimeter. An inscribed outer
  -- octagon leaves four triangular water gaps at the corners and makes the
  -- gameplay cell boundary visible again. Corners + side midpoints form the
  -- full square boundary while the inner eight points alone own irregularity.
  local outer={
    {x=x0,z=z0},{x=x0+size*.5,z=z0},{x=x0+size,z=z0},{x=x0+size,z=z0+size*.5},
    {x=x0+size,z=z0+size},{x=x0+size*.5,z=z0+size},{x=x0,z=z0+size},{x=x0,z=z0+size*.5},
  }
  local inner={}
  local ocx,ocz=x0+size*.5,z0+size*.5
  for i=1,8 do
    local odx,odz=outer[i].x-ocx,outer[i].z-ocz
    local olen=max(.001,sqrt(odx*odx+odz*odz));local dx,dz=odx/olen,odz/olen
    local a=atan2(dz,dx)
    local hv=hash((gx or 0)*101+i*37+7,(gz or 0)*83+i*61+19)
    local hv2=hash((gx or 0)*43+i*17+23,(gz or 0)*109+i*29+5)
    local radial=baseR*(.78+.34*hv)
    local aniso=1+(.12*(hv2-.5))*cos(a*2+hv*TAU)
    radial=min(olen-1.4,max(size*.14,radial*aniso))
    inner[i]={x=cx+dx*radial,z=cz+dz*radial}
  end
  return outer,inner
end
C._partialThawPoolPoints=partialThawPoolPoints

local function meshForPartialThawRim(b,V3,stage)
  if not (b and b.cells and #b.cells>0 and love and love.graphics and love.graphics.newMesh and V3 and V3.FORMAT) then return nil end
  local size=tonumber(b.cellSize) or 16
  stage=max(1,min(ICE_SKIN_STAGES,floor(tonumber(stage) or 1)))
  local key=tostring(b.signature)..'|thawSkinPartialRim|'..tostring(b._generation or 0)..'|'..stage
  if b._thawSkinParent then
    local parent=b._thawSkinParent
    local previous=parent._lastThawSkinMeshKey
    if previous and previous~=key then
      local old=C.meshes[previous]
      if old and old.mesh and old.mesh.release then hostTry(old.mesh.release,old.mesh) end
      C.meshes[previous]=nil
    end
    parent._lastThawSkinMeshKey=key
  end
  local cached=C.meshes[key]
  if cached and cached.cellCount==#b.cells then return cached.mesh end
  local verts={}
  -- Partial-winter puddles are holes IN the surviving sheet, not detached
  -- floes. Keep this visual rim exactly flush with the thaw-fragment top so
  -- its outer gameplay-cell boundary disappears into neighbouring solid ice.
  local y=-1.92
  local function v(q)
    -- Use broad world-space UVs, not one repeated 16x16 tile per hole. The
    -- same generated ice material therefore flows continuously across the rim
    -- while geometry, rather than texture repetition, owns the puddle outline.
    verts[#verts+1]={q.x,y,q.z,q.x/192,q.z/192,1}
  end
  for _,cell in ipairs(b.cells) do
    local outer,inner=partialThawPoolPoints(cell.gx,cell.gz,size,stage)
    for i=1,8 do
      local j=i%8+1
      v(outer[i]);v(outer[j]);v(inner[j])
      v(outer[i]);v(inner[j]);v(inner[i])
    end
  end
  local ok,m=hostTry(love.graphics.newMesh,V3.FORMAT,verts,'triangles','static')
  if not ok then return nil end
  C.meshes[key]={mesh=m,cellCount=#b.cells,partialThawRim=true,stage=stage}
  return m
end
C._meshForPartialThawRim=meshForPartialThawRim

local function iceStageForBand(f,band)
  local progression=max(0,min(1,(tonumber(f) or 0)/.90))
  -- Cold shorelines knit first; the bias converges back to zero at the
  -- load-bearing threshold so the entire sheet joins without a late pop.
  local taper=1-smooth01((progression-.48)/.52)
  local offset=(band==1 and .21 or band==2 and .085 or -.055)*taper
  local coverage=max(0,min(1,progression+offset))
  if coverage<.035 then return nil end
  return max(1,min(ICE_SKIN_STAGES,floor(coverage*ICE_SKIN_STAGES)+1))
end
C._iceStageForBand=iceStageForBand

-- An inter-body WATER boundary is not a shoreline. Marking it as land
-- pins the finite waves and builds a vertical water skirt at the boundary,
-- creating the straight 'invisible wall' between authored/8px/void seas.
-- The cartridge/observed hydrosphere decides ownership; no Surf authority is
-- invented for visual-only bodies. Map-neighbour topology keys also invalidate
-- the coast/pinning mesh when the connected rendered world changes.
local function trueShore(b,gx,gz,cellSize)
  local CW=C._CW
  if CW and type(CW.visualBodyAt)=='function' then
    local ok,other=hostTry(CW.visualBodyAt,(gx+0.5)*cellSize,(gz+0.5)*cellSize)
    if ok and other and other~=b then return false end
  end
  return true
end

-- All bank seals use identity placement and the current water texture.
-- Keep the original per-body triangle and UV order even across map seams.
local function appendShore678(verts,b,surface)
  local yTop,yBottom=-2.0,-6.35;local cellSize=tonumber(b.cellSize) or 16
  local function v(x,y,z,u,w) verts[#verts+1]={x,y,z,u,w,0.78} end
  local function quad(x0,z0,x1,z1)
    local len=max(abs(x1-x0),abs(z1-z0),1);local u1=len/cellSize
    v(x0,yTop,z0,0,0);v(x1,yTop,z1,u1,0);v(x1,yBottom,z1,u1,1)
    v(x0,yTop,z0,0,0);v(x1,yBottom,z1,u1,1);v(x0,yBottom,z0,0,1)
  end
  -- The physical pinning pass already classified these exact shore edges.
  -- Bank normals require the opposite winding. Preserve cell and quad order.
  if surface and surface.edges and surface.cells705==b.cells then
    for _,r in ipairs(surface.edges) do quad(r[3],r[4],r[1],r[2]) end
    return
  end
  local cells={};for _,c in ipairs(b.cells or {}) do cells[tostring(c.gx)..":"..tostring(c.gz)]=true end
  for _,c in ipairs(b.cells or {}) do
    local gx,gz=c.gx,c.gz;local x0,z0=gx*cellSize,gz*cellSize;local x1,z1=x0+cellSize,z0+cellSize
    if not cells[tostring(gx-1)..":"..tostring(gz)] and trueShore(b,gx-1,gz,cellSize) then quad(x0,z1,x0,z0) end
    if not cells[tostring(gx+1)..":"..tostring(gz)] and trueShore(b,gx+1,gz,cellSize) then quad(x1,z0,x1,z1) end
    if not cells[tostring(gx)..":"..tostring(gz-1)] and trueShore(b,gx,gz-1,cellSize) then quad(x0,z0,x1,z0) end
    if not cells[tostring(gx)..":"..tostring(gz+1)] and trueShore(b,gx,gz+1,cellSize) then quad(x1,z1,x0,z1) end
  end
end

local function releaseShore678(batch)
  if batch then
    for _,mesh in ipairs(batch.meshes) do
      if mesh.release then hostTry(mesh.release,mesh) end
    end
  end
end

-- Cache only the current ordered coastline. Body signatures own the cells,
-- while neighbouring water bodies can change the exposed edges via trueShore.
local function shoreline678(bodies,V3,surfaces)
  local topology=C._CW and C._CW._topologyKey
  local prior=C._shoreBatch678
  local match=prior and prior.topology==topology and prior.format==V3.FORMAT
    and prior.sampler==C._CW.visualBodyAt and #bodies==#prior.ids
  if match then
    for i,b in ipairs(bodies) do
      if prior.ids[i]~=b.signature or prior.sizes[i]~=b.cellSize or prior.cells[i]~=b.cells
          or prior.counts[i]~=#(b.cells or {}) then match=false;break end
    end
    if match then return prior end
  end
  local g=love and love.graphics
  if #bodies==0 or not (g and g.newMesh and V3.FORMAT) then
    releaseShore678(prior);C._shoreBatch678=nil
    return nil
  end

  local nextBatch={format=V3.FORMAT,topology=topology,sampler=C._CW.visualBodyAt,
    ids={},sizes={},cells={},counts={},meshes={}}
  local function upload(verts)
    if #verts==0 then return true end
    local ok,m=hostTry(g.newMesh,V3.FORMAT,verts,'triangles','static')
    if not ok or not m then return false end
    nextBatch.meshes[#nextBatch.meshes+1]=m
    return true
  end
  local function build(merge)
    local vertices={}
    for i,b in ipairs(bodies) do
      local n=#(b.cells or {})
      -- A cell emits at most four quads. Bound aggregate staging without
      -- splitting an individual body that already worked on this device.
      if #vertices>0 and (not merge or #vertices+n*24>65532) then
        if not upload(vertices) then return false end
        vertices={}
      end
      appendShore678(vertices,b,surfaces and surfaces[b])
      nextBatch.ids[i],nextBatch.sizes[i]=b.signature,b.cellSize
      nextBatch.cells[i],nextBatch.counts[i]=b.cells,n
    end
    return upload(vertices)
  end
  local ok,done=hostTry(build,true)
  if not ok or not done then
    releaseShore678(nextBatch);nextBatch.meshes={}
    -- A driver may reject the larger buffer. Retry the original split once.
    if ok and #bodies>1 then ok,done=hostTry(build,false) end
    if not ok or not done then
      releaseShore678(nextBatch)
      return nil -- Never present a previous map's coastline on failure.
    end
  end
  C._shoreBatch678=nextBatch
  releaseShore678(prior)
  return nextBatch
end

-- -------------------------------------------------------------------------
-- 8.1.38 living ponds + complete outer VOID ocean
local MAX_POND_FISH=48
-- Four axial stations and six radial sides form an actual tapered body instead
-- of the previous two intersecting triangular wedges. The 68 triangles include
-- filled end caps, separately outlined dorsal/anal/pectoral/caudal fins, and
-- two small surface eyes. This is still ONE bounded dynamic world mesh/draw.
local FISH_TRIANGLES=68
local FISH_VERTICES=FISH_TRIANGLES*3
local MAX_EDGE_FISH=16 -- bounded visible portion of PRE-SPAWNED fish; no fish in outerSea
local FISH_CLEARANCE=6.10 -- covers the longest species nose, tail and fin
local OUTER_SEA_RANGE=32768

-- Only cartridge-authored POND bodies are allowed into the living-water pass.
-- Host-semantic 8px fragments and both finite/far VOID water are presentation
-- water and must never acquire fish or shallow-pond semantics.
local function isLivingPond(b)
  return b~=nil and b.kind=="POND" and b.visualOnly~=true and b.voidWater~=true and b.hostWater~=true
end
C._isLivingPond=isLivingPond

local function pondAlpha(b)
  local area=max(1,tonumber(b and b.area) or 1)
  return 0.46+0.08*min(1,max(0,(area-1)/23))
end
C._pondAlpha=pondAlpha

-- Water-to-water is safe, land/unknown/outside the finite apron is never safe.
-- Do NOT query gameplay bodyAt() for synthetic water: VOID water is visual-only.
local function fishMaskFor(b)
  local cells=b.cells or {}
  local mask=b._fishMask678
  local topology=C._CW and C._CW._topologyKey
  -- A connected-map stream may REUSE its cell table and its length. The
  -- observed-water topology epoch must invalidate both fish caches even if
  -- the pool's object identity and area happen to be unchanged.
  if mask and b._fishMaskCells==cells and b._fishMaskCount==#cells
      and b._fishMaskSignature==b.signature
      and b._fishMaskTopology==topology then return mask end
  -- Index signed cell coordinates directly. Keep the original topology
  -- checks, including an epoch change with reused cells and length.
  mask={}
  for _,c in ipairs(cells) do
    local x,z=tonumber(c.gx),tonumber(c.gz)
    if x and z and x==x and z==z then
      local column=mask[x]
      if not column then column={};mask[x]=column end
      column[z]=true
    end
  end
  b._fishMask678,b._fishMaskCells,b._fishMaskCount=mask,cells,#cells
  b._fishMaskSignature,b._fishMaskTopology=b.signature,topology
  return mask
end
local function fishWaterAt(mask,size,x,z)
  local column=mask[floor(x/size)]
  return column~=nil and column[floor(z/size)]==true
end
-- Test the whole fish footprint AND the intermediate swept path. A centre-only
-- collision allowed tails/noses to cross shorelines and diagonals through land.
local function fishFits(b,x,z,a)
  if not b then return false end
  local mask,size=fishMaskFor(b),tonumber(b.cellSize) or 16
  local dx,dz=cos(a),sin(a);local sx,sz=-dz,dx
  local nose=FISH_CLEARANCE;local tail=FISH_CLEARANCE*.89;local side=1.55
  return fishWaterAt(mask,size,x,z) and fishWaterAt(mask,size,x+dx*nose,z+dz*nose)
    and fishWaterAt(mask,size,x-dx*tail,z-dz*tail)
    and fishWaterAt(mask,size,x+sx*side,z+sz*side)
    and fishWaterAt(mask,size,x-sx*side,z-sz*side)
    and fishWaterAt(mask,size,x+dx*nose+sx*side,z+dz*nose+sz*side)
    and fishWaterAt(mask,size,x+dx*nose-sx*side,z+dz*nose-sz*side)
    -- The upgraded forked caudal and pectoral fins occupy a true swept
    -- volume. A centre-only tail probe can cross a diagonal dry corner even
    -- while the nose corners are wet: test both rearmost tail flanks too.
    and fishWaterAt(mask,size,x-dx*tail+sx*side,z-dz*tail+sz*side)
    and fishWaterAt(mask,size,x-dx*tail-sx*side,z-dz*tail-sz*side)
end
C._fishFits=fishFits

local function pondFishCount(b)
  if not isLivingPond(b) then return 0 end
  local id=tonumber(b.id) or 0;local area=max(1,tonumber(b.area) or 1)
  return 3+floor(hash(id*31+area*7,area*19+11)*7) -- deterministic 3..9
end
C._pondFishCountForBody=pondFishCount

local function meshForPondBed(b,V3)
  local key=b.signature.."|pondBed";local q=C.meshes[key]
  if q then return q.mesh end
  if not (love and love.graphics and love.graphics.newMesh and V3 and V3.FORMAT) then return nil end
  local rows={};local cellSize=tonumber(b.cellSize) or 16
  local function v(x,y,z,u,w) rows[#rows+1]={x,y,z,u,w,0.78} end
  for _,c in ipairs(b.cells or {}) do
    local x0,z0=c.gx*cellSize,c.gz*cellSize;local x1,z1=x0+cellSize,z0+cellSize
    local depth=5.20+0.65*hash(c.gx*17+3,c.gz*23+9);local y=-depth
    v(x0,y,z0,x0/32,z0/32);v(x1,y,z0,x1/32,z0/32);v(x1,y,z1,x1/32,z1/32)
    v(x0,y,z0,x0/32,z0/32);v(x1,y,z1,x1/32,z1/32);v(x0,y,z1,x0/32,z1/32)
  end
  local ok,m=hostTry(love.graphics.newMesh,V3.FORMAT,rows,"triangles","static");if not ok then return nil end
  C.meshes[key]={mesh=m,rectCount=#(b.rects or {})};return m
end

local function ensureFishMesh(V3)
  if C.fishMesh then return C.fishMesh end
  if not (love and love.graphics and love.graphics.newMesh and V3 and V3.FORMAT) then return nil end
  local ok,m=hostTry(love.graphics.newMesh,V3.FORMAT,MAX_POND_FISH*FISH_VERTICES,"triangles","stream")
  if ok then C.fishMesh=m end;return C.fishMesh
end

local function fishPush(rows,n,x,y,z,u,v,shade)
  n=n+1;local r=rows[n];if not r then r={};rows[n]=r end
  r[1],r[2],r[3],r[4],r[5],r[6]=x,y,z,u,v,shade or 1;return n
end
local function fishPoint(fx,y,fz,dx,dz,sx,sz,long,side,up)
  local points=C._fishPointScratch or {};C._fishPointScratch=points
  local i=(C._fishPointCursor or 0)+1;C._fishPointCursor=i
  local p=points[i]
  if not p then p={};points[i]=p end
  p[1],p[2],p[3],p[4]=fx+dx*long+sx*side,y+up,fz+dz*long+sz*side,nil
  return p
end

-- Candidate: fish markings must stay anchored to the fish's head-to-tail
-- axis. Old per-triangle (0,1,.5) UVs tiled each bar/freckle on every tiny
-- facet, obscuring species morphology as the fish turned in world space.
-- Updated once per fish, not per triangle or per camera; no extra GPU mesh.
local fishUvFrame={}
local function fishAtlasU(p)
  if p[4] then return p[4] end
  local f=fishUvFrame
  local axis=((p[1]-f.x)*f.dx+(p[3]-f.z)*f.dz)*f.invLen
  p[4]=.01+.98*max(0,min(1,(axis+f.finReach)*f.invSpan))
  return p[4]
end
local function fishTri(rows,n,a,b,c,shade,atlasV)
  local v=atlasV or .5
  n=fishPush(rows,n,a[1],a[2],a[3],fishAtlasU(a),v,shade)
  n=fishPush(rows,n,b[1],b[2],b[3],fishAtlasU(b),v,shade)
  n=fishPush(rows,n,c[1],c[2],c[3],fishAtlasU(c),v,shade)
  return n
end

-- Fish must occupy the *actual water that is visible beside the player*.
-- Previous near-VOID-only admission on Route 41 found 118 valid cells, but
-- every one projected above the 35-degree water horizon. The cartridge SEA
-- had 2166 authoritative water cells and was not eligible at all. Never
-- invent gameplay collision: both authored water cells and 8px host visual
-- water fragments originate in the existing water classifier; VOID remains
-- finite-only, with the far synthetic ocean permanently fish-free.
local function isOpenFishWaterBody(b)
  if not (b and not b.outerSea and not b.loadBearing and (tonumber(b.ice) or 0)<.68) then return false end
  if b.voidWater then return b.visualOnly==true and #(b.cells or {})>=1 end
  if b.kind~='SEA' and b.kind~='RIVER' and b.kind~='LAKE' then return false end
  if b.visualOnly and not b.hostWater then return false end
  return #(b.cells or {})>=9 and (not b.hostWater or (tonumber(b.area) or 0)>=24)
end
C._isOpenFishWaterBody=isOpenFishWaterBody

-- Identical species/mesh/texture for original pond and eligible open-water fish.
local function compileOpenFishSpawnBase(b,CW)
  if not (isOpenFishWaterBody(b) and CW and CW._state) then return {} end
  local cells=b.cells or {};local population=b.fishPopulation
  local topology=CW._topologyKey
  local cache=b._openFishSpawnBase
  if cache and cache.cells==cells and cache.count==#cells and cache.signature==b.signature
      and cache.topology==topology and cache.population==population
      and cache.populationCount==#(population or {}) then return cache.rows end
  local rows={}
  if population then
    for _,p in ipairs(population) do
      if fishFits(b,p.x,p.z,0) then
        rows[#rows+1]={x=p.x,z=p.z,cell=p.cell,key=p.key,species=p.species}
      end
    end
  else
    local size=tonumber(b.cellSize) or 16
    -- Collision/habitat eligibility is topology invariant. Precompile it once;
    -- player-relative range/order remains exact and is recomputed only when the
    -- player position used by the legacy path actually changes.
    for _,c in ipairs(cells) do
      local x,z=(c.gx+.5)*size,(c.gz+.5)*size
      if fishFits(b,x,z,0) then rows[#rows+1]={x=x,z=z,cell=c} end
    end
  end
  b._openFishSpawnBase={cells=cells,count=#cells,signature=b.signature,topology=topology,
    population=population,populationCount=#(population or {}),rows=rows}
  return rows
end
C._compileOpenFishSpawnBase=compileOpenFishSpawnBase

local function openWaterFishCandidates(b,CW)
  if not (isOpenFishWaterBody(b) and CW and CW._state) then return {} end
  local p=CW._state.player
  if not p then return {} end
  local px=tonumber(p.px or p.x);local pz=tonumber(p.py or p.y or p.z)
  if (not px or not pz) and p.cellX and p.cellY then px,pz=p.cellX*16,p.cellY*16 end
  if not (px and pz) then return {} end
  px,pz=px+8,pz+8
  local cells=b.cells or {};local population=b.fishPopulation
  local topology=CW._topologyKey
  local cache=b._openFishCandidateCache
  if cache and cache.px==px and cache.pz==pz and cache.cells==cells
      and cache.count==#cells and cache.signature==b.signature and cache.topology==topology
      and cache.population==population and cache.populationCount==#(population or {}) then return cache.rows end

  local base=compileOpenFishSpawnBase(b,CW)
  -- Ping-pong two persistent selection arrays. Existing compatibility tests can
  -- still observe a new selection object after relocation, but normal walking
  -- no longer allocates one candidate table per eligible water cell/fish.
  local rows
  if cache and cache.rows==b._openFishRowsA then rows=b._openFishRowsB else rows=b._openFishRowsA end
  if not rows then rows={};if not b._openFishRowsA then b._openFishRowsA=rows else b._openFishRowsB=rows end end
  local n=0
  local reach=population and (b.voidWater and 220 or 190) or (b.voidWater and 210 or 160)
  local reach2=reach*reach
  for _,q in ipairs(base) do
    local dist2=(q.x-px)^2+(q.z-pz)^2
    if dist2<=reach2 and (population or b.voidWater or dist2>=18*18) then
      n=n+1;rows[n]=q;q.dist2=dist2
    end
  end
  for i=#rows,n+1,-1 do rows[i]=nil end
  table.sort(rows,function(a,c)
    if a.dist2~=c.dist2 then return a.dist2<c.dist2 end
    if population then return tostring(a.key or '')<tostring(c.key or '') end
    return a.cell.gz==c.cell.gz and a.cell.gx<c.cell.gx or a.cell.gz<c.cell.gz
  end)
  b._openFishCandidateCache={px=px,pz=pz,cells=cells,count=#cells,signature=b.signature,topology=topology,
    population=population,populationCount=#(population or {}),rows=rows}
  return rows
end
-- Keep the old finite-edge helper as a strict compatibility API; the new
-- fish allocator uses openWaterFishCandidates for authoritative seas/lakes.
local function edgeFishCandidates(b,CW)
  if not (b and b.voidWater and not b.outerSea) then return {} end
  return openWaterFishCandidates(b,CW)
end
C._edgeFishCandidates=edgeFishCandidates
C._openWaterFishCandidates=openWaterFishCandidates

-- Fish start in view, but then swim in persistent WORLD coordinates. Camera
-- turns and map boundaries NEVER move an existing fish. Projecting at spawn
-- time only solves allocating the whole six-fish school past the horizon.
local function projectedWaterCandidates(candidates,V3)
  if not (V3 and type(V3.project)=='function' and type(V3.size)=='function') then return {} end
  local ok,w,h=hostTry(V3.size)
  if not (ok and tonumber(w) and tonumber(h) and w>0 and h>0) then return {} end
  local visible={}
  for _,p in ipairs(candidates) do
    local projected,x,y=hostTry(V3.project,p.x,-4,p.z)
    if projected and type(x)=='number' and type(y)=='number'
       and x>=w*.06 and x<=w*.94 and y>=h*.18 and y<=h*.87 then
      visible[#visible+1]=p
    end
  end
  return visible
end
C._projectedWaterCandidates=projectedWaterCandidates

-- One persistent state per actual body and fish: no orbiting through dry blocks.
local function fishStep(b,state,t,seed)
  local dt=0
  if state.lastT~=nil then dt=max(0,min(.12,(tonumber(t) or 0)-state.lastT)) end
  state.lastT=tonumber(t) or 0
  local speed=state.speed
  local function fitsAhead(a,dist)
    local dx,dz=cos(a),sin(a)
    return fishFits(b,state.x+dx*dist,state.z+dz*dist,a)
       and fishFits(b,state.x+dx*dist*.5,state.z+dz*dist*.5,a)
  end
  -- A dry bank triggers a turn towards an actually clear water corridor. Test
  -- the entire fish, and reject diagonal shortcuts across a corner.
  local look=max(2.8,speed*.65)
  if not fitsAhead(state.angle,look) then
    local sign=(seed%2==0) and 1 or -1
    local candidates={pi/4,-pi/4,pi/2,-pi/2,3*pi/4,-3*pi/4,pi}
    if sign<0 then candidates={-pi/4,pi/4,-pi/2,pi/2,-3*pi/4,3*pi/4,pi} end
    local target=nil
    for _,v in ipairs(candidates) do
      local angle=state.angle+v
      if fishFits(b,state.x,state.z,angle) and fitsAhead(angle,look) then target=angle;break end
    end
    if target then state.target=target;state.turns=(state.turns or 0)+1
    else state.target=state.angle+pi;state.turns=(state.turns or 0)+1 end
  end
  if state.target then
    local dif=(state.target-state.angle+pi)%(2*pi)-pi
    local turn=min(abs(dif),max(.11,dt*5.5))
    local candidate=state.angle+(dif<0 and -turn or turn)
    if fishFits(b,state.x,state.z,candidate) then state.angle=candidate end
    if abs(dif)<=turn+.001 then state.target=nil end
  end
  local move=speed*dt
  if move>0 then
    local steps=max(1,math.ceil(move/.35));local step=move/steps
    for _=1,steps do
      local nx=state.x+cos(state.angle)*step;local nz=state.z+sin(state.angle)*step
      if fishFits(b,nx,nz,state.angle) and fishFits(b,(state.x+nx)*.5,(state.z+nz)*.5,state.angle) then
        state.x,state.z=nx,nz
      else state.target=state.angle+pi*.75;state.turns=(state.turns or 0)+1;break end
    end
  end
  return state.x,state.z,state.angle
end
C._fishStep=fishStep

local function fishSeedState(b,i,cell,x,z,t,identity)
  local id=tonumber(b.id) or 0
  -- A body number can change after a building/map return. Birth shape and
  -- avoidance turn order for a map population belong to its cartridge key.
  if type(identity)=='string' then
    id=0
    for j=1,#identity do id=(id*33+identity:byte(j))%1000003 end
  end
  local h=hash(id*73+i*19,cell.gx*11+cell.gz*29)
  local angle=h*TAU
  for q=0,7 do
    local a=angle+q*pi/4
    if fishFits(b,x,z,a) then
      -- Stable species, depth and morphology belong to the fish at BIRTH,
      -- never to whichever camera-visible seed cell is selected next frame.
      return {x=x,z=z,angle=a,speed=3.2+2.1*hash(i*23+id,cell.gx*31+cell.gz*3),lastT=t,seed=id,
        s1=hash(id*73+i*19,cell.gx*11+cell.gz*29),
        s2=hash(id*97+i*31,cell.gx*37+cell.gz*7)}
    end
  end
end

-- Seven genuinely different small-water silhouettes: not seven duplicates
-- of one mesh. Species is fixed at map entry and never changes with camera.
local FISH_SPECIES={
  {name='minnow',length=.68,width=.70,height=.68,tail=.78,fin=.62},
  {name='trout',length=1.16,width=.78,height=.92,tail=1.08,fin=1.22},
  {name='perch',length=.91,width=1.17,height=1.34,tail=.85,fin=1.60},
  {name='carp',length=1.14,width=1.30,height=1.20,tail=.77,fin=.92},
  {name='eel',length=1.72,width=.46,height=.43,tail=.46,fin=.40},
  {name='shad',length=1.08,width=.85,height=.90,tail=1.55,fin=.86},
  {name='angelfish',length=.72,width=1.18,height=1.78,tail=1.15,fin=1.94},
}
C.FISH_SPECIES=FISH_SPECIES
function C.seedMapFish(W)
  if not (W and W.observed) then return 0 end
  C._fishState=C._fishState or {};local states=C._fishState
  local count,active=0,{}
  for _,b in ipairs(W.renderBodies or {}) do
    if isOpenFishWaterBody(b) or isLivingPond(b) then
      for _,spot in ipairs(b.fishPopulation or {}) do
        if type(spot.key)=='string' then active[spot.key]=true end
        if not states[spot.key] or not fishFits(b,states[spot.key].x,states[spot.key].z,states[spot.key].angle) then
          local st=fishSeedState(b,spot.species,spot.cell,spot.x,spot.z,nil,spot.key)
          if st then
            st.species=spot.species;st.identity=spot.key;st.birthX=spot.x;st.birthZ=spot.z
            states[spot.key]=st
          end
        end
        if states[spot.key] then count=count+1 end
      end
    end
  end
  -- Snapshot the complete world birth epoch, not only today's 16 GPU slots.
  -- A topology/mesh transition can temporarily expose an empty renderBodies
  -- table even while the same cartridge map remains active. Do not authorize
  -- stale-slot eviction from that partial observation.
  local map=W._fishPopulationMap
  -- A partial streaming observation must not replace a complete map birth
  -- epoch. This count is never the visible 16-fish GPU draw budget.
  if C._activeFishBirthsMap~=map or count>=(C._activeFishBirthsCount or 0) then
    C._activeFishBirths,C._activeFishBirthsMap=active,map
    C._activeFishBirthsCount=count
  end
  C._fishMapPopulationCount=count
  -- An authored interior has NO liquid scene. The renderer is not invoked by
  -- Battle Art while indoors, so its last outdoor GPU and optical counters
  -- would otherwise survive an A -> indoor -> A map change. Clear only the
  -- presentation report/borrowed draw list, NEVER the persistent world fish
  -- state, water geometry caches, or their birth identities. A transient
  -- zero-fish observation with live water bodies is not a dry interior.
  local bodies=W.renderBodies or {}
  local dryIndoor=W._state and W._state.map and W._state.map.def
    and W._outdoorMapDef and not W._outdoorMapDef(W._state.map.def)
  local tinyIndoorOnly=dryIndoor and true or false
  if tinyIndoorOnly then
    for _,body in ipairs(bodies) do
      if body.kind~='POND' or #(body.cells or {})>=4 or body.voidWater then
        tinyIndoorOnly=false;break
      end
    end
  end
  if count==0 and not W.outerSea and (#bodies==0 or tinyIndoorOnly) then
    C._edgeFishCount,C._edgeFishVisible=0,0
    C._pondFishCount,C._pondFishVisible,C._pondBodyCount=0,0,0
    C._marineFloorReady,C._marineFloorRequired=false,false
    C._opticalWaterPrepass,C._opticalWaterBlend,C._fishViewTransmission=0,0,0
    C._fishFrustumCandidates,C._fishFrustumSelectedOnScreen=0,0
    C._fishTrueViewportCandidates,C._fishTrueViewportSelected,C._fishTrueViewportSpecies=0,0,0
    for i=#(C._edgeFishDraws or {}),1,-1 do C._edgeFishDraws[i]=nil end
  end
  return count
end

-- Native Yellow/Crystal long-camera audit: 103/152 world-born fish shrank to
-- 16/21 merely from turning the camera for 50-90 seconds. The 900-frame
-- stale-GPU-slot TTL must NOT delete an active cartridge-map population.
-- Keep birth identity while its authored water is observed; evict historical
-- maps with the old TTL so long play and mobile memory remain bounded. Work
-- is O(current water population) only once per 120 fish draw frames.
local function pruneInactiveFishTracks(states,stamp,water)
  if stamp%120~=0 then return end
  -- Use the COMMITTED map-entry birth epoch: a briefly absent/partial mesh
  -- must never erase swimming fish simply because the clock hits frame 960.
  local active=C._activeFishBirths
  -- The native voxel renderer can invalidate itself AFTER the cartridge
  -- observation seeded all fish (water-style/host ownership handoff). That
  -- reset clears the birth registry while the already-observed root water
  -- is still valid, and fish draw alone never calls the map-entry seeder.
  -- Reconnect once on the next bounded 120-frame cleanup, not every draw.
  if not (active and water and C._activeFishBirthsMap==water._fishPopulationMap)
     and water and water.observed then
    C.seedMapFish(water)
    active=C._activeFishBirths
  end
  if not (active and water and C._activeFishBirthsMap==water._fishPopulationMap) then
    active={}
    for _,body in ipairs(water and (water.renderBodies or water.bodies) or {}) do
      for _,spot in ipairs(body.fishPopulation or {}) do
        if type(spot.key)=='string' then active[spot.key]=true end
      end
    end
  end
  for key,q in pairs(states) do
    local liveBirth=q.identity==key and active[key]==true
    if not liveBirth and stamp-(q.stamp or 0)>(q.identity and 900 or 120) then
      states[key]=nil
    end
  end
end
C._pruneFishTracks=pruneInactiveFishTracks

-- Persistent per-pass rows avoid shedding thousands of vertices when a
-- small school follows a large one on the same shared streaming mesh.
-- The upload still receives the exact live span and the current pass only.
local function buildFishRows(Water,t,which)
  local slot=which=='edge' and '_edgeRows678' or '_pondRows678'
  local rows=C[slot] or {}
  C[slot],C._fishRows=rows,rows
  local n,visible,edgeVisible=0,0,0
  local shape=C._fishShape678
  if not shape then
    shape={profile={{.90,0,0},{.38,.87,.83},{-.16,1,1},{-.79,.16,.20}},
      lateral={1,.5,-.5,-1,-.5,.5},vertical={0,.866,.866,0,-.866,-.866},
      shade={.96,.99,.89,.77,.76,.87},rings={{},{},{},{}}}
    C._fishShape678=shape
  end
  C._fishPointCursor=0 -- pooled temporary positions, not 2000 new Lua tables/frame
  C._fishState=C._fishState or {};local states=C._fishState
  C._fishFrame=(C._fishFrame or 0)+1
  local stamp=C._fishFrame
  if which=='edge' then
    C._fishFrustumCandidates,C._fishFrustumSelectedOnScreen=0,0
    C._fishTrueViewportCandidates,C._fishTrueViewportSelected,C._fishTrueViewportSpecies=0,0,0
  end
  local targets={}
  if which~='edge' then
    for _,d in ipairs(C._pondDraws or {}) do targets[#targets+1]={d=d,edge=false} end
  end
  if which~='pond' then
    for _,d in ipairs(C._edgeFishDraws or {}) do targets[#targets+1]={d=d,edge=true} end
  end
  for _,entry in ipairs(targets) do
    local d=entry.d;local b=d[4];local want=tonumber(d[7]) or 0
    if b and want>0 and (tonumber(b.ice) or 0)<.68 and not b.loadBearing then
      local cells=b.cells or {};local size=tonumber(b.cellSize) or 16
      local candidate=entry.edge and ((C._edgeSpawnBody==b and C._edgeSpawnCandidates) or edgeFishCandidates(b,C._CW)) or nil
      local front=entry.edge and C._edgeSpawnBody==b and C._edgeSpawnVisibleCandidates or nil
      -- Map population slots are born on observation; camera only selects
      -- which existing fish enter the draw budget. Synthetic legacy test
      -- bodies without a map snapshot retain their old one-time fallback.
      local spawn=b.fishPopulation and candidate or (front and #front>0 and front or candidate)
      -- Authored fish already exist in stable world-space population slots.
      -- A nearest-only draw budget can spend ALL its triangles behind the
      -- camera even while other real fish swim in its frustum. Choose the
      -- already-born on-screen tracks FIRST; use the old distance-ordered
      -- candidates for remaining slots. Never spawn or translate for camera.
      -- Bound to 192 small projections once per edge draw, not per vertex;
      -- reuse scratch tables to avoid garbage churn on phones.
      if entry.edge and b.fishPopulation and spawn and #spawn>=want
        and C._V3 and type(C._V3.project)=='function' and type(C._V3.size)=='function' then
        local ok,w,h=hostTry(C._V3.size)
        if ok and tonumber(w) and tonumber(h) and w>0 and h>0 then
          -- Distinguish the ACTUAL raster viewport from the 4% guard band.
          -- The guard band is useful to keep partially entering fish alive,
          -- but its projected center is not an on-screen fish sighting.
          local on=C._fishFrustumOn or {};local margin=C._fishFrustumMargin or {}
          local off=C._fishFrustumOff or {}
          C._fishFrustumOn,C._fishFrustumMargin,C._fishFrustumOff=on,margin,off
          for j=#on,1,-1 do on[j]=nil end
          for j=#margin,1,-1 do margin[j]=nil end
          for j=#off,1,-1 do off[j]=nil end
          local nCore,nMargin,nOff=0,0,0
          for j=1,min(#spawn,192) do
            local p=spawn[j];local st=states[p.key]
            local x,z=(st and st.x or p.x),(st and st.z or p.z)
            local projected,sx,sy=hostTry(C._V3.project,x,-4,z)
            if projected and type(sx)=='number' and type(sy)=='number'
                and sx>=0 and sx<w and sy>=0 and sy<h then
              nCore=nCore+1;on[nCore]=p
            elseif projected and type(sx)=='number' and type(sy)=='number'
                and sx>=-w*.04 and sx<=w*1.04 and sy>=-h*.04 and sy<=h*1.04 then
              nMargin=nMargin+1;margin[nMargin]=p
            else nOff=nOff+1;off[nOff]=p end
          end
          local nOn=nCore+nMargin
          -- A capped 192-track scan remains an observation of nearby born
          -- tracks; it never alters birth identity or the actual draw budget.
          if nOn>0 then
            local chosen=C._fishFrustumChosen or {};C._fishFrustumChosen=chosen
            for j=#chosen,1,-1 do chosen[j]=nil end
            local n=0
            local taken=C._fishFrustumTaken or {};C._fishFrustumTaken=taken
            for p in pairs(taken) do taken[p]=nil end
            -- Prefer every species ALREADY IN THE PICTURE before admitting
            -- a silhouette whose center is outside it, then use near-to-far
            -- distance order within each band. A different camera cannot
            -- spawn, reposition or relabel a world-born fish.
            if nCore>want then
              for species=1,#FISH_SPECIES do
                for j=1,nCore do
                  local p=on[j]
                  if p.species==species then
                    n=n+1;chosen[n]=p;taken[p]=true;break
                  end
                end
                if n>=want then break end
              end
            end
            for j=1,nCore do
              if n>=want then break end
              local p=on[j]
              if not taken[p] then n=n+1;chosen[n]=p;taken[p]=true end
            end
            -- A species represented only at the image edge can use an
            -- available leftover slot, never displace a center inside view.
            if nCore<want and nOn>want then
              for species=1,#FISH_SPECIES do
                if n>=want then break end
                local already=false
                for j=1,n do if chosen[j].species==species then already=true;break end end
                if not already then
                  for j=1,nMargin do
                    local p=margin[j]
                    if p.species==species then
                      n=n+1;chosen[n]=p;taken[p]=true;break
                    end
                  end
                end
              end
            end
            for j=1,nMargin do
              if n>=want then break end
              local p=margin[j]
              if not taken[p] then n=n+1;chosen[n]=p;taken[p]=true end
            end
            for j=1,min(nOff,want-n) do n=n+1;chosen[n]=off[j] end
            spawn=chosen
            local chosenCore,seenCore=0,C._fishTrueViewportSeen or {}
            C._fishTrueViewportSeen=seenCore
            for species in pairs(seenCore) do seenCore[species]=nil end
            for j=1,nCore do
              local p=on[j]
              if taken[p] then
                chosenCore=chosenCore+1
                if p.species then seenCore[p.species]=true end
              end
            end
            C._fishTrueViewportSelected=chosenCore
            local distinct=0
            for _ in pairs(seenCore) do distinct=distinct+1 end
            C._fishTrueViewportSpecies=distinct
          else
            C._fishTrueViewportSelected,C._fishTrueViewportSpecies=0,0
          end
          C._fishTrueViewportCandidates=nCore
          C._fishFrustumCandidates=nOn
          C._fishFrustumSelectedOnScreen=min(nOn,want)
        end
      end
      local id=tonumber(b.id) or 0
      for i=1,want do
        if visible>=MAX_POND_FISH then break end
        local c,x,z,spot
        if entry.edge then
          -- The legacy synthetic school is view-seeded, but map-entry
          -- populations use fixed world slots regardless of camera framing.
          local count=spawn and #spawn or 0
          local ix=count>0 and (b.fishPopulation and i or min(count,1+floor((i-0.5)*count/want))) or 0
          spot=count>0 and spawn[ix] or nil
          if spot then c,x,z=spot.cell,spot.x,spot.z end
        elseif b.fishPopulation and #b.fishPopulation>0 then
          spot=b.fishPopulation[((i-1)%#b.fishPopulation)+1]
          c,x,z=spot.cell,spot.x,spot.z
        elseif #cells>0 then
          c=cells[(floor(hash(id*41+i*13,i*59+17)*#cells)%#cells)+1]
          local h1=hash(id*73+i*19,c.gx*11+c.gz*29)
          local h2=hash(id*97+i*31,c.gx*37+c.gz*7)
          x,z=(c.gx+.30+.40*h1)*size,(c.gz+.30+.40*h2)*size
        end
        if c and x and z then
          -- A connected authored body keeps its ID when observation adds or
          -- removes a neighbouring map. Its cell signature may change, but
          -- already swimming fish remain at their existing world coordinates
          -- when those coordinates are still wet. Synthetic VOID and 8px host
          -- water have no such persistent authored identity: retain their
          -- explicit world/map signature to avoid cross-map fish teleporting.
          local trackIdentity=(not b.voidWater and not b.hostWater and id>0)
              and ('authored:'..tostring(id)) or tostring(b.signature)
          local key=(spot and spot.key) or (trackIdentity..'|fish|'..i)
          local state=states[key]
          if state and not fishFits(b,state.x,state.z,state.angle) then state=nil;states[key]=nil end
          if not state then
            state=fishSeedState(b,spot and spot.species or i,c,x,z,t,spot and spot.key)
            if state and spot then state.species=spot.species;state.identity=spot.key end
            states[key]=state
          end
          if state then
            state.stamp=stamp
            local fx,fz,a=fishStep(b,state,t,state.seed or i)
            local s1=state.s1 or hash(id*73+i*19,c.gx*11+c.gz*29)
            local s2=state.s2 or hash(id*97+i*31,c.gx*37+c.gz*7)
            state.s1,state.s2=s1,s2
            local dx,dz=cos(a),sin(a);local sx,sz=-dz,dx
            local species=FISH_SPECIES[state.species or (1+floor(s1*#FISH_SPECIES))] or FISH_SPECIES[1]
            local size=entry.edge and 1.35 or 1
            local finRatio=(entry.edge and 1.06 or 1.35)*species.fin
            -- A native framebuffer audit found that seven distinct models
            -- occupy roughly 1-3 screen pixels at normal ocean distances.
            -- Increase real *world* mesh readability (never a HUD overlay),
            -- but CAP the nose and trailing fin inside fishFits' existing
            -- collision-tested clearance. No additional fish, vertices or
            -- texture allocations. Pond fish keep their previous dimensions.
            local openReadable=entry.edge and 1.96 or 1
            local finReach=max(1.05,finRatio)
            local len=min((1.25+.75*s2)*size*species.length*openReadable,
              (FISH_CLEARANCE*.86)/finReach)
            fishUvFrame.x,fishUvFrame.z=fx,fz
            fishUvFrame.dx,fishUvFrame.dz=dx,dz
            fishUvFrame.invLen,fishUvFrame.finReach=1/len,finReach
            fishUvFrame.invSpan=1/(finReach+1.02)
            local wid=min((.34+.16*s1)*(entry.edge and 1.20 or 1)*species.width*openReadable,1.26)
            local ht=(.25+.12*s2)*(entry.edge and 1.25 or 1)*species.height
              *(entry.edge and 1.45 or 1)
            -- Real distant 0.3.20 frames contain side-on fish only 2-3px
            -- tall although their world models are selected and GPU-drawn.
            -- Preserve the seven distinct body ratios, but give open-water
            -- fish a capped world-mesh readability floor; never billboard,
            -- teleport, add fish, or enlarge beyond fishFits' lateral 1.55px
            -- swept clearance. Pond specimens retain their original art.
            if entry.edge then
              local small=species.height<.75
              ht=min(1.35,ht*(small and 1.70 or 1.20))
              wid=min(1.26,max(wid,small and .52 or .60))
            end
            local tailWag=sin((t or 0)*9+s2*TAU)*.25
            local surf=-2+effectiveTide(b)
            -- The nominal tide plane is NOT the moving ocean surface: a
            -- trough can fall 3-5 world pixels below it, exposing a fish that
            -- was only checked against y=-2. Sample the same wave clock and
            -- field as the real water mesh at the entire fish's footprint.
            local bodyH=0
            if C._centeredRelief and physicalWaveHeightForBody then
              bodyH=physicalWaveHeightForBody(b)
            end
            if bodyH>0 and waveSampleAtT then
              local function surfaceAt(x,z)
                local raw=waveSampleAtT(Water,x,z,t,0)
                return -2+effectiveTide(b)+(raw-.5)*bodyH
              end
              surf=min(surfaceAt(fx,fz),
                surfaceAt(fx+dx*len,fz+dz*len),
                surfaceAt(fx-dx*len*finReach+sx*tailWag,fz-dz*len*finReach+sz*tailWag),
                surfaceAt(fx+sx*wid*1.20,fz+sz*wid*1.20),
                surfaceAt(fx-sx*wid*1.20,fz-sz*wid*1.20))
            end
            local y=surf-(entry.edge and (1.48+.42*s1) or (1.55+1.25*s1))
              -max(0,ht-.80)+sin((t or 0)*1.7+s2*TAU)*.12
            if entry.edge then
              -- The taller real open-water dorsal outline must still fit
              -- BELOW the LOWEST moving wave sample in this fish footprint.
              -- Never make readability look like fish riding on the ocean.
              y=min(y,surf-.22-ht*(1.15+.24*species.fin))
            end
            local atlasV=((state.species or (1+floor(s1*#FISH_SPECIES)))-.5)/#FISH_SPECIES
            -- Profiled six-sided volume (nose, shoulders, belly, tail stem).
            -- The old two intersecting diamonds read as one long triangle at
            -- the actual Surf camera pitch. Four axial stations give a head,
            -- full abdomen and narrow caudal peduncle in EVERY 3D camera.
            -- Rounded/blunt anatomical snout instead of a needle-pointed
            -- triangle. Eels retain the long narrow head, while broad fish
            -- and angelfish get a deeper forehead in their genuine world mesh.
            local noseRound=state.species==5 and .27 or (state.species==7 and .58 or .43)
            -- Triangles copy numbers immediately. No mesh row points to
            -- scratch positions once this fish is complete.
            C._fishPointCursor=0
            local profile,lateral,vertical,shade,rings=shape.profile,shape.lateral,shape.vertical,shape.shade,shape.rings
            profile[1][2],profile[1][3]=noseRound,noseRound*.98
            local function point(long,side,up)
              -- The tail bends in world space, not in view/camera space.
              local bend=long<0 and (-long/len)*tailWag or 0
              return fishPoint(fx,y,fz,dx,dz,sx,sz,long,side+bend,up)
            end
            for r=1,4 do
              local cfg=profile[r];local ring=rings[r]
              for q=1,6 do
                ring[q]=point(len*cfg[1],wid*cfg[2]*lateral[q],ht*cfg[3]*vertical[q])
              end
            end
            local fishStart=n
            for r=1,3 do
              local head,back=rings[r],rings[r+1]
              for q=1,6 do
                local nxt=q%6+1
                n=fishTri(rows,n,head[q],head[nxt],back[q],shade[q],atlasV)
                n=fishTri(rows,n,back[q],head[nxt],back[nxt],shade[q]*.94,atlasV)
              end
            end
            local noseTip=point(len*1.02,0,0)
            local tailRoot=point(-len*.81,0,0)
            for q=1,6 do
              local nxt=q%6+1
              n=fishTri(rows,n,noseTip,rings[1][q],rings[1][nxt],.96,atlasV)
              n=fishTri(rows,n,tailRoot,rings[4][nxt],rings[4][q],.79,atlasV)
            end
            -- Forked caudal tail is a genuine pair of lobes with a notch;
            -- dorsal/anal fins have front/back faces rather than a single
            -- huge unsupported triangle. Species.fin controls the silhouette.
            local baseBack=point(-len*.77,0,0)
            local tailCenter=point(-len*(finReach-.14),tailWag*.8,0)
            local tailUpper=point(-len*finReach,tailWag+wid*.59,ht*(.72+.20*species.tail))
            local tailLower=point(-len*finReach,tailWag-wid*.59,-ht*(.72+.20*species.tail))
            n=fishTri(rows,n,baseBack,tailUpper,tailCenter,.88,atlasV)
            n=fishTri(rows,n,baseBack,tailCenter,tailLower,.73,atlasV)
            n=fishTri(rows,n,tailCenter,tailUpper,baseBack,.81,atlasV)
            n=fishTri(rows,n,tailLower,tailCenter,baseBack,.70,atlasV)
            local dorsalA=point(len*.27,0,ht*.79)
            local dorsalB=point(-len*.37,0,ht*.86)
            local dorsalTip=point(-len*.12,0,ht*(1.15+.24*species.fin))
            local dorsalMid=point(-len*.06,0,ht*1.02)
            n=fishTri(rows,n,dorsalA,dorsalTip,dorsalMid,.96,atlasV)
            n=fishTri(rows,n,dorsalMid,dorsalTip,dorsalB,.92,atlasV)
            n=fishTri(rows,n,dorsalMid,dorsalTip,dorsalA,.90,atlasV)
            n=fishTri(rows,n,dorsalB,dorsalTip,dorsalMid,.84,atlasV)
            local analA=point(len*.06,0,-ht*.91)
            local analB=point(-len*.45,0,-ht*.77)
            local analTip=point(-len*.21,0,-ht*(1.12+.15*species.fin))
            local analMid=point(-len*.14,0,-ht*.98)
            n=fishTri(rows,n,analA,analMid,analTip,.79,atlasV)
            n=fishTri(rows,n,analMid,analB,analTip,.76,atlasV)
            n=fishTri(rows,n,analTip,analMid,analA,.73,atlasV)
            n=fishTri(rows,n,analTip,analB,analMid,.70,atlasV)
            for sign=-1,1,2 do
              local pectoralA=point(len*.13,sign*wid*.69,-ht*.05)
              local pectoralB=point(-len*.19,sign*wid*.73,-ht*.13)
              local pectoralTip=point(-len*.12,sign*wid*1.20,-ht*.32)
              n=fishTri(rows,n,pectoralA,pectoralB,pectoralTip,.87,atlasV)
              n=fishTri(rows,n,pectoralTip,pectoralB,pectoralA,.76,atlasV)
              -- Two small dark faceted eyes: real surface geometry, not
              -- camera-facing sprites or extra texture/draw calls.
              local ey=ht*.24;local ex=len*.42;local side=sign*wid*.85
              local eyeTop=point(ex,side,ey+ht*.105)
              local eyeBottom=point(ex,side,ey-ht*.105)
              local eyeNose=point(ex+len*.085,side,ey)
              local eyeBack=point(ex-len*.085,side,ey)
              n=fishTri(rows,n,eyeTop,eyeNose,eyeBottom,.17,atlasV)
              n=fishTri(rows,n,eyeTop,eyeBottom,eyeBack,.17,atlasV)
            end
            C._fishLastVertexCount=n-fishStart
            visible=visible+1;if entry.edge then edgeVisible=edgeVisible+1 end
          end
        end
      end
    end
  end
  -- Bounded persistence: retain tracks through brief invisible frames, shed
  -- obsolete water/topology states instead of leaking them on every map change.
  -- Camera-hidden but STILL AUTHORED population members retain their swim
  -- position and species; only departed maps/obsolete legacy slots expire.
  pruneInactiveFishTracks(states,stamp,C._CW)
  for i=#rows,n+1,-1 do rows[i]=nil end
  C._pondFishVisible=(which=='edge') and (C._pondFishVisible or 0) or (visible-edgeVisible)
  C._edgeFishVisible=(which=='pond') and (C._edgeFishVisible or 0) or edgeVisible
  return n
end

local function adaptiveAxis(center,range,extras)
  local vals={[center]=true};local p,step,band=0,64,512
  while p<range do
    p=min(range,p+step);vals[center+p]=true;vals[center-p]=true
    if p>=band then step=min(step*2,2048);band=band*2 end
  end
  for _,v in ipairs(extras or {}) do vals[tonumber(v) or 0]=true end
  local out={};for v in pairs(vals) do out[#out+1]=v end;table.sort(out);return out
end
-- Refine the OPEN-WATER side of the root-map apron only. The old horizon
-- axis jumped in 64-world-pixel increments straight off the 96px apron;
-- the authored/finite mesh is tessellated at 4/8px, so wave crests on each
-- side interpolated differently and formed a persistent straight rim.
-- The 32px edge sampling band has bounded O(map perimeter) axis additions;
-- distant sea and connected-map holes retain adaptive distant LOD. Refuse
-- pathological huge/invalid extents instead of creating a 32K dense grid.
local function addNearRimAxis(extras,holes,axis)
  for _,r in ipairs(holes or {}) do
    if r.inner then
      local lo=tonumber(r[axis.."0"]);local hi=tonumber(r[axis.."1"])
      if lo and hi and hi>lo and hi-lo<=2048 then
        local step=32
        local first=floor((lo-32)/step)*step
        local last=floor((hi+32)/step)*step
        for x=first,last,step do extras[#extras+1]=x end
      end
    end
  end
end

local function rectContainsCell(r,x0,z0,x1,z1)
  return x0>=r.x0 and x1<=r.x1 and z0>=r.z0 and z1<=r.z1
end

-- The same synthetic-ocean signature may be reused while connected maps
-- load/unload, or an observed water hole is edited in place. A signature-only
-- GPU cache silently leaves old cutouts over newly rendered terrain/water.
-- Compare the actual bounded hole rectangles and root/range; this is O(maps),
-- not O(ocean vertices), and creates no per-frame mesh churn for steady maps.
local function sameOuterGeometry(e,sea,topology,range,cx,cz)
  if not (e and e.key==tostring(sea.signature).."|outerPhysical"
      and e.topology==topology and e.range==range and e.cx==cx and e.cz==cz) then return false end
  local old=e.holes or {};local new=sea.holes or {}
  if #old~=#new then return false end
  for i,r in ipairs(new) do
    local q=old[i]
    if not q or q[1]~=r.x0 or q[2]~=r.z0 or q[3]~=r.x1
        or q[4]~=r.z1 or q[5]~=(r.inner==true) then return false end
  end
  return true
end
-- One-return bounded GPU reuse: frequent A -> B -> A map transitions should not
-- re-tessellate and allocate the complete outer ocean on both directions.
-- Keep at most ONE retired geometry with its exact topology + hole mask. CPU
-- memory is bounded too; never cache an unusually large ocean. 3D water OFF,
-- host detach and hot reload explicitly destroy both active and retired meshes.
local RETIRED_OUTER_MAX_VERTICES=12000
local function releaseOuterEntry(e)
  if not e then return end
  if e.mesh and e.mesh.release then hostTry(e.mesh.release,e.mesh) end
  if e.iceMesh and e.iceMesh.release then hostTry(e.iceMesh.release,e.iceMesh) end
end
local function retireOuterEntry(e)
  if not e then return end
  if C._retiredOuterEntry and C._retiredOuterEntry~=e then
    releaseOuterEntry(C._retiredOuterEntry)
    C._outerCacheEvictions=(C._outerCacheEvictions or 0)+1
  end
  C._retiredOuterEntry=nil
  if (tonumber(e.vertexCount) or math.huge)<=RETIRED_OUTER_MAX_VERTICES then
    C._retiredOuterEntry=e
  else
    releaseOuterEntry(e)
    C._outerCacheEvictions=(C._outerCacheEvictions or 0)+1
  end
end
local function outerSeaEntry(sea,V3)
  if not (sea and sea.outerSea and love and love.graphics and love.graphics.newMesh and V3 and V3.FORMAT) then return nil end
  local key=tostring(sea.signature).."|outerPhysical"
  local range=min(OUTER_SEA_RANGE,tonumber(sea.range) or OUTER_SEA_RANGE);local cx,cz=tonumber(sea.cx) or 0,tonumber(sea.cz) or 0
  local topology=C._CW and C._CW._topologyKey or nil
  if sameOuterGeometry(C._outerEntry,sea,topology,range,cx,cz) then return C._outerEntry end
  -- Only reuse geometry when the exact current connected-map topology and
  -- every live inner/neighbor cutout match. A same-named map is NOT sufficient.
  local retired=C._retiredOuterEntry
  if sameOuterGeometry(retired,sea,topology,range,cx,cz) then
    local previous=C._outerEntry
    C._outerEntry=retired;C._retiredOuterEntry=nil
    retired.lastT,retired.lastH=nil,nil  -- force current wave phase on return
    retireOuterEntry(previous)
    C._outerCacheHits=(C._outerCacheHits or 0)+1
    return retired
  end
  C._outerCacheMisses=(C._outerCacheMisses or 0)+1
  -- Stage the replacement before touching the last complete ocean mesh.
  -- A temporary GL allocation failure during map streaming must fail-open
  -- WITHOUT destroying our only rollback geometry; never draw the old mesh
  -- under a new hole mask while a replacement is unavailable.
  local previous=C._outerEntry
  local ex,ez={},{}
  for _,r in ipairs(sea.holes or {}) do ex[#ex+1]=r.x0;ex[#ex+1]=r.x1;ez[#ez+1]=r.z0;ez[#ez+1]=r.z1 end
  addNearRimAxis(ex,sea.holes,"x");addNearRimAxis(ez,sea.holes,"z")
  local xs,zs=adaptiveAxis(cx,range,ex),adaptiveAxis(cz,range,ez)
  local rows,coords,indices,newFades,dc={},{},{},{},0
  local holes=sea.holes or {}
  local ordinary=C._ordinary705
  -- Bound both the hole mask and the 768-unit moving belt. Most of the
  -- horizon lies outside these bounds, regardless of how many connected maps
  -- supplied cutouts. Inside the bounds retain the exact per-hole test.
  local xlo,xhi,zlo,zhi=math.huge,-math.huge,math.huge,-math.huge
  if ordinary then
    for _,r in ipairs(holes) do
      xlo,xhi=min(xlo,r.x0),max(xhi,r.x1)
      zlo,zhi=min(zlo,r.z0),max(zhi,r.z1)
    end
  end
  local function fade(x,z)
    if ordinary and (x<=xlo-768 or x>=xhi+768 or z<=zlo-768 or z>=zhi+768) then return 0 end
    local weight=0
    for _,r in ipairs(holes) do
      local dx=max(r.x0-x,0,x-r.x1)
      local dz=max(r.z0-z,0,z-r.z1)
      local distance=max(dx,dz)
      if distance<768 then
        local w=distance<=512 and 1 or (1-smooth01((distance-512)/256))
        if w>weight then weight=w end
      end
    end
    return weight
  end
  -- Retain the original first-visit order within each band. Ordinary water
  -- gives static vertices negative temporary IDs, then shifts them behind
  -- the moving prefix. This avoids two additional copies of the station grid.
  local far=ordinary and {} or nil
  local upper,lower={},{}
  local function vid(line,column,x,z)
    local i=line[column];if i then return i end
    local row={x,-2,z,x/64,z/64,1}
    if ordinary then
      local weight=fade(x,z)
      if weight==0 then
        i=#far+1;far[i]=row;line[column]=-i;return -i
      end
      dc=dc+1;newFades[dc]=weight
    end
    i=#rows+1;line[column]=i;rows[i]=row;coords[i*2-1]=x;coords[i*2]=z;return i
  end
  local count=0
  for zi=1,#zs-1 do
    upper,lower=lower,upper
    for column=1,#xs do lower[column]=false end
    local z0,z1=zs[zi],zs[zi+1]
    local within=not ordinary or (z0>=zlo and z1<=zhi)
    for xi=1,#xs-1 do
      local x0,x1=xs[xi],xs[xi+1];local blocked=false
      if within and (not ordinary or (x0>=xlo and x1<=xhi)) then
        for _,r in ipairs(holes) do if rectContainsCell(r,x0,z0,x1,z1) then blocked=true;break end end
      end
      if not blocked then
        local a,b=vid(upper,xi,x0,z0),vid(upper,xi+1,x1,z0)
        local c,d=vid(lower,xi+1,x1,z1),vid(lower,xi,x0,z1)
        indices[count+1]=a;indices[count+2]=b;indices[count+3]=c
        indices[count+4]=a;indices[count+5]=c;indices[count+6]=d
        count=count+6
      end
    end
  end
  if ordinary then
    for i=1,#far do
      local j,r=dc+i,far[i]
      rows[j]=r;coords[j*2-1],coords[j*2]=r[1],r[3];newFades[j]=0
    end
    for i=1,count do
      local id=indices[i]
      if id<0 then indices[i]=dc-id end
    end
  else
    local dynamic,fades={},{}
    for i=1,#rows do
      local weight=fade(coords[i*2-1],coords[i*2])
      fades[i]=weight
      dynamic[i]=weight>0
      if weight>0 then dc=dc+1 end
    end
    local remap,newRows,newCoords={}, {}, {}
    local function appendOld(oldi)
      local ni=#newRows+1;remap[oldi]=ni;newRows[ni]=rows[oldi]
      newCoords[ni*2-1],newCoords[ni*2]=coords[oldi*2-1],coords[oldi*2]
      newFades[ni]=fades[oldi]
    end
    for i=1,#rows do if dynamic[i] then appendOld(i) end end
    for i=1,#rows do if not dynamic[i] then appendOld(i) end end
    for i=1,#indices do indices[i]=remap[indices[i]] end
    rows,coords=newRows,newCoords
  end
  local function indexMesh(mesh)
    if type(mesh.setVertexMap)~="function" then return false end
    local ok,result=hostTry(mesh.setVertexMap,mesh,indices)
    return ok and (not ordinary or result~=false)
  end
  local ok,m=hostTry(love.graphics.newMesh,V3.FORMAT,rows,"triangles","stream");if not ok or not m then return nil end
  if not indexMesh(m) then if m.release then hostTry(m.release,m) end;return nil end
  -- Ice has the authored near-water ice atlas scale (192px), not the
  -- liquid atlas scale (64px). Its static surface also avoids retaining a
  -- previously displaced Gerstner crest when freezing begins.
  -- LÖVE copies the complete vertex buffer during newMesh. On ordinary
  -- public water, reuse those staging rows for the static seabed/ice upload
  -- instead of allocating a second table for every horizon station. A host
  -- adapter can retain the original Lua rows, so keep separate buffers there.
  local staged=C._ordinary705 and type(m)=="userdata" and type(m.typeOf)=="function"
  if staged then
    local checked,isMesh=hostTry(m.typeOf,m,"Mesh")
    staged=checked and isMesh==true
  end
  local iceRows
  if staged then
    iceRows=rows
    for i=1,#rows do
      local r=rows[i];r[4],r[5]=r[1]/192,r[3]/192
    end
  else
    iceRows={}
    for i,r in ipairs(rows) do iceRows[i]={r[1],-2,r[3],r[1]/192,r[3]/192,1} end
  end
  local okIce,im=hostTry(love.graphics.newMesh,V3.FORMAT,iceRows,"triangles","static")
  if not (okIce and im and indexMesh(im)) then
    if im and im.release then hostTry(im.release,im) end
    if m.release then hostTry(m.release,m) end
    return nil
  end
  local vertexCount=#rows
  if staged then
    -- Only this packed prefix ever moves. Restore its liquid UVs before
    -- the first wave update. The static tail lives in both GPU buffers and
    -- its exact station coordinates remain available to the seam compiler.
    for i=1,dc do
      local r=rows[i];r[4],r[5]=r[1]/64,r[3]/64
    end
    for i=vertexCount,dc+1,-1 do rows[i]=nil end
  end
  local holeSnapshot={}
  for i,r in ipairs(holes) do holeSnapshot[i]={r.x0,r.z0,r.x1,r.z1,r.inner==true} end
  local replacement={key=key,topology=topology,range=range,cx=cx,cz=cz,holes=holeSnapshot,
    mesh=m,iceMesh=im,rows=rows,coords=coords,xs=xs,zs=zs,fades=newFades,indices=indices,
    dynamicCount=dc,vertexCount=vertexCount,indexCount=#indices,lastT=nil,lastH=nil}
  -- Both meshes now own the index buffer. Only its count is read later.
  if C._ordinary705 then replacement.indices=nil end
  C._outerEntry=replacement
  if previous and previous~=replacement then retireOuterEntry(previous) end
  return replacement
end

-- LÖVE returns nil on success, but a host adapter may explicitly refuse
-- an upload or draw without throwing. Do not submit stale geometry in that case.
local function submitted678(fn,...)
  local ok,result=hostTry(fn,...)
  return ok and result~=false
end

local waveKernel
local function updateOuterSea(e,Water,h,t)
  if not (e and e.mesh and e.mesh.setVertices) then return false end
  -- The wave clock is quantized. A direction change within one beat
  -- replaces the first train without necessarily changing time or height.
  local train=Water and Water.WAVE_TRAINS and Water.WAVE_TRAINS[1]
  local kernel=train and waveKernel(Water)
  -- Each kernel constructs fresh coefficient records. Use one as its
  -- identity without keeping an old spectrum or host alive on retired meshes.
  local spectrum=kernel and kernel.items[1]
  if e.lastH==h and (h==0 or (e.lastT==t and e.lastTrain681==train
      and e.lastSpectrum683==spectrum)) then return true end
  local dc=tonumber(e.dynamicCount) or 0
  for i=1,dc do
    local x,z=e.coords[i*2-1],e.coords[i*2]
    local raw,sx,sz=0.5,0,0
    if h~=0 then raw,sx,sz=waveSampleAtT(Water,x,z,t,h,kernel) end
    local fade=e.fades and e.fades[i] or 1
    local r=e.rows[i];r[1],r[2],r[3]=x+sx*fade,-2+(raw-0.5)*h*fade,z+sz*fade
  end
  local ok=true
  if dc>0 then ok=submitted678(e.mesh.setVertices,e.mesh,e.rows,1,dc) end
  if ok then e.lastT,e.lastH,e.lastTrain681,e.lastSpectrum683=t,h,train,spectrum else e.lastH=nil end
  return ok
end

local function copy4(t)
  return t and {t[1],t[2],t[3],t[4]} or nil
end
local function renderBodies(CW)
  if not CW then return {} end
  return CW.renderBodies or CW.bodies or {}
end
local function liquidWave(CW)
  local sum,area=0,0
  for _,b in ipairs(renderBodies(CW)) do
    local mf=motionFactorForBody(b)
    if not b.loadBearing and mf>0 then sum=sum+(tonumber(b.wave) or 0)*b.area;area=area+b.area end
  end
  return area>0 and sum/area or 0
end
local function trainAt(ang,wavelength,speed,weight)
  local f=TAU/max(8,tonumber(wavelength) or 64)
  return {cos(ang)*f,sin(ang)*f,speed,weight}
end
local function rotateLegacyTrain(t,ang,scale)
  local len=sqrt(t[1]*t[1]+t[2]*t[2])
  return {cos(ang)*len,sin(ang)*len,t[3]*(0.55+0.65*scale),t[4]}
end
local function rememberDynamics(Water)
  if C._origDynamics then return end
  local S=req("Settings")
  local style=S and S.weatherStyle and S.weatherStyle()
  local q={trains={},plain703=style=="2d" or style=="3d"}
  for i,t in ipairs(Water.WAVE_TRAINS or {}) do q.trains[i]=copy4(t) end
  q.height=Water.WAVE_HEIGHT;q.swell=copy4(Water.WAVE_SWELL);q.bend=copy4(Water.WAVE_BEND)
  q.fps=Water.WAVE_FPS;q.pixels=Water.WAVE_PIXELS_PER_STEP;q.slope=Water.WAVE_SLOPE;q.slopeLean=Water.WAVE_SLOPE_LEAN
  C._origDynamics=q
end
local function applyWaterDynamics(Water,CW)
  if not (Water and Water.WAVE_TRAINS and Water.invalidate) then return end
  rememberDynamics(Water)
  -- ConnectedWater publishes the normalized prevailing direction directly.
  -- Do not build its public diagnostics table every render frame just to read
  -- these two scalars. Third-party/older authorities that lack the fields keep
  -- the old sample() fallback for compatibility.
  local wx,wz=CW.windX,CW.windZ
  if wx==nil or wz==nil then
    local s=(type(CW.sample)=="function" and CW.sample()) or {}
    wx,wz=s.windX,s.windZ
  end
  local ang=atan2(wz or 0,wx or 1)
  local wave=liquidWave(CW);local bucket=floor(min(1.5,max(0,wave))*4+0.25)
  local hostCaps=(CW and type(CW.voxelWaterHost)=="function" and CW.voxelWaterHost()) or (CW and CW._voxelWaterHost) or nil
  local publicBattleArt=hostCaps and hostCaps.publicBattleArtWater==true
  local structured=type(Water._waveTime)=="function"
    and type(Water.WAVE_TRAINS)=="table" and type(Water.WAVE_TRAINS[1])=="table"
    and type(Water.WAVE_SWELL)=="table" and type(Water.WAVE_BEND)=="table"
    and (type(Water._trainSource)=="function" or publicBattleArt)
  -- Upstream Battle Art 1.10.x deliberately does not export _trainSource, but
  -- its public WAVE_* tables + _waveTime use the same 0..H relief convention.
  -- The capability is proven by the bridge fingerprint above, not guessed from
  -- the shared BATTLE_ART_VOXEL_FORK id. Once physical mesh ownership succeeds,
  -- prepare() sets Water.WAVE_HEIGHT=0 so Battle Art keeps reflections/depth
  -- while its second geometric relief surface is removed.
  C._centeredRelief=structured and true or false
  C._ordinary705=structured and publicBattleArt and C._origDynamics.plain703
  if C._ordinary705 then
    local S=req("Settings")
    local style=S and S.weatherStyle and S.weatherStyle()
    C._ordinary705=style=="2d" or style=="3d"
  end
  if not C._ordinary705 then C._layouts705,C._roomSector705,C._rowPool707,C._roomRows710=nil,nil,nil,nil end
  if not structured then
    -- Compatibility fallback for a Water module that exposes the older public
    -- train/height seam but not Voxel Realism's 0..H relief field. Preserve the
    -- proven 8.1.30 behavior instead of assuming its height convention.
    local sector=floor(((ang%TAU)/TAU)*16+0.5)%16
    local h=max(0,min(6,floor(0.5+5*max(0.08,wave))))
    Water.WAVE_HEIGHT=h;C.currentWaveHeight=h;C._liquidWave=wave
    if C.lastSector~=sector then
      C.lastSector,C.lastWaveBucket=sector,bucket
      local a=sector/16*TAU;local scale=max(0.12,bucket/4)
      for i,t in ipairs(C._origDynamics.trains or {}) do
        local off=(i==1 and 0 or (i==2 and 1.35 or -1.12))
        Water.WAVE_TRAINS[i]=rotateLegacyTrain(t,a+off,scale)
      end
      C._waveKernel=nil
      hostTry(Water.invalidate)
    end
    return
  end
  -- A brief gust can cross a 15-degree boundary and immediately cross
  -- back. Both crossings otherwise rotate the entire wave field and force
  -- companions with literal wave vectors to compile a new water shader.
  -- Keep the present heading for one extra degree on either edge. The
  -- initial heading still rounds to the nearest sector, including at north.
  local direction=(ang%TAU)/TAU*24
  local sector=floor(direction+0.5)%24
  -- Reapply the same hysteresis after walking indoors. The host tuning was
  -- restored on entry, so lastSector must stay nil until trains are rebuilt.
  local previous=C.lastSector or C._roomSector705
  C._roomSector705=nil
  if previous and previous~=sector then
    local delta=abs(direction-previous)
    if min(delta,24-delta)<=0.5+1/15 then sector=previous end
  end

  -- PHYSICAL SURFACE RELIEF. h is peak-to-trough world relief. Structured
  -- Voxel Realism hosts receive an actual tessellated moving mesh; the old
  -- fragment relief remains an automatic compatibility fallback.
  local h=(wave<=0.010) and 0 or max(1.35,min(8.50,0.95+5.45*wave))
  Water.WAVE_HEIGHT=h;C.currentWaveHeight=h
  Water.WAVE_SLOPE=3.15+1.45*min(1,wave/1.45)
  Water.WAVE_SLOPE_LEAN=1.22
  Water.WAVE_FPS=30
  Water.WAVE_PIXELS_PER_STEP=1

  -- Gerstner/trochoidal-inspired spectrum: aligned 2nd/3rd harmonics pinch the
  -- main crest and broaden the trough, oblique trains break repetition, and a
  -- long swell/bend field makes waves arrive in coherent moving sets.
  if C.lastSector==sector then C.lastWaveBucket=bucket;C._liquidWave=wave;return end
  C.lastSector,C.lastWaveBucket,C._liquidWave=sector,bucket,wave
  local a=sector/24*TAU
  Water.WAVE_TRAINS[1]=trainAt(a,78,1.00,0.46)
  Water.WAVE_TRAINS[2]=trainAt(a,39,2.00,0.17)
  Water.WAVE_TRAINS[3]=trainAt(a,26,3.00,0.06)
  Water.WAVE_TRAINS[4]=trainAt(a+0.46,51,0.72,0.20)
  Water.WAVE_TRAINS[5]=trainAt(a-0.82,23,-0.52,0.11)
  for i=6,#Water.WAVE_TRAINS do Water.WAVE_TRAINS[i]=nil end
  Water.WAVE_SWELL=trainAt(a+0.08,290,0.42,0.32)
  Water.WAVE_BEND=trainAt(a+pi*0.5,220,0.28,0.95)
  C._waveKernel=nil
  hostTry(Water.invalidate)
end

-- Exact Lua mirror of the host shader's smooth field. This is used only for
-- presentation sampling (ripple height and the surfing body/camera). Gameplay
-- collision continues to use ConnectedWater.surfaceYAt(), which intentionally
-- remains the stable tide datum.
local function waveTimeValue(Water)
  local t=0
  if Water and type(Water._waveTime)=="function" then local ok,v=hostTry(Water._waveTime);if ok then t=tonumber(v) or 0 end end
  return t
end
waveKernel=function(Water)
  local k=C._waveKernel
  if k and k.water==Water and k.trains==Water.WAVE_TRAINS and k.t1==(Water.WAVE_TRAINS and Water.WAVE_TRAINS[1]) then return k end
  k={water=Water,trains=Water and Water.WAVE_TRAINS,t1=Water and Water.WAVE_TRAINS and Water.WAVE_TRAINS[1],items={}}
  for i,tr in ipairs((Water and Water.WAVE_TRAINS) or {}) do
    local kx,kz=tonumber(tr[1]) or 0,tonumber(tr[2]) or 0
    local kl=sqrt(kx*kx+kz*kz)
    k.items[i]={kx=kx,kz=kz,speed=tonumber(tr[3]) or 0,weight=tonumber(tr[4]) or 0,
      nx=kl>1e-7 and kx/kl or 0,nz=kl>1e-7 and kz/kl or 0}
  end
  local b=Water and Water.WAVE_BEND or nil;local sw=Water and Water.WAVE_SWELL or nil
  k.b1,k.b2,k.b3,k.b4=tonumber(b and b[1]) or 0,tonumber(b and b[2]) or 0,tonumber(b and b[3]) or 0,tonumber(b and b[4]) or 0
  k.s1,k.s2,k.s3,k.s4=tonumber(sw and sw[1]) or 0,tonumber(sw and sw[2]) or 0,tonumber(sw and sw[3]) or 0,tonumber(sw and sw[4]) or 0
  -- The five physical wave trains all have a horizontal direction. Keep
  -- zero-direction and nonstandard spectra on the general sampler.
  k.fiveMoving=#k.items==5
  if k.fiveMoving then
    for i=1,5 do
      local tr=k.items[i]
      if tr.nx==0 and tr.nz==0 then k.fiveMoving=false;break end
    end
  end
  -- In the common initial sea state both harmonics run along X. Their
  -- phase is exactly constant down a column of the mesh. Keep this lookup
  -- on the kernel so a new spectrum or a wind turn always discards it.
  if k.fiveMoving and k.items[2].kz==0 and k.items[3].kz==0 then
    k.columns={}
  end
  C._waveKernel=k;return k
end

-- One spectrum walk returns both height and Gerstner-style horizontal orbital
-- displacement. 8.1.35 walked the same wave trains twice for every physical
-- vertex. Pre-normalized/cached train coefficients also avoid repeated tonumber
-- and vector-length work without changing a single wave, vertex or quality tier.
waveSampleAtT=function(Water,x,z,t,h,k,foam)
  if not k then
    if not (Water and Water.WAVE_TRAINS and Water.WAVE_TRAINS[1]) then return 0.5,0,0 end
    k=waveKernel(Water)
  end
  local sum,sx,sz=0,0,0
  local bendPhase=k.b4~=0 and k.b4*sin(x*k.b1+z*k.b2+t*k.b3) or 0
  local env=1
  if k.s4~=0 then env=1-k.s4*(0.5+0.5*sin(x*k.s1+z*k.s2+t*k.s3)) end
  local hh=tonumber(h) or 0;local doHoriz=hh>0
  local items=k.items
  if foam and not doHoriz and k.fiveMoving then
    -- A height-only crest sample needs neither orbital offsets nor a
    -- column-cache insertion. Preserve phase and accumulation order.
    local a,b,c,d,e=items[1],items[2],items[3],items[4],items[5]
    sum=sum+sin(x*a.kx+z*a.kz+t*a.speed+bendPhase)*a.weight*env
    sum=sum+sin(x*b.kx+z*b.kz+t*b.speed)*b.weight
    sum=sum+sin(x*c.kx+z*c.kz+t*c.speed)*c.weight
    sum=sum+sin(x*d.kx+z*d.kz+t*d.speed)*d.weight
    sum=sum+sin(x*e.kx+z*e.kz+t*e.speed)*e.weight
  elseif doHoriz and k.fiveMoving then
    -- Keep the common physical path in the vertex loop's LuaJIT trace.
    -- Only the first train is modulated by the swell and bend fields.
    local it=items[1]
    local phase=x*it.kx+z*it.kz+t*it.speed+bendPhase
    sum=sum+sin(phase)*it.weight*env
    local q=0.20*hh*it.weight*cos(phase)
    sx=sx-it.nx*q;sz=sz-it.nz*q
    if k.columns then
      -- The bucket width matches the finest regular grid. Compare the
      -- original X and time, so collisions and fractional stations only
      -- cost a miss. Retain at most 512 entries across all water bodies.
      local index=floor(x*.25)%512+1
      local v=k.columns[index]
      if not v then v={};k.columns[index]=v end
      if v[1]~=x or v[2]~=t then
        it=items[2];phase=x*it.kx+z*it.kz+t*it.speed
        v[3],v[4]=sin(phase)*it.weight,cos(phase)
        it=items[3];phase=x*it.kx+z*it.kz+t*it.speed
        v[5],v[6]=sin(phase)*it.weight,cos(phase)
        v[1],v[2]=x,t
      end
      -- Preserve the addition and multiplication order. Local wave
      -- height, shoreline attenuation and the orbital clamp are live.
      sum=sum+v[3]+v[5]
      it=items[2]
      q=0.20*hh*it.weight*v[4]
      sx=sx-it.nx*q;sz=sz-it.nz*q
      it=items[3]
      q=0.20*hh*it.weight*v[6]
      sx=sx-it.nx*q;sz=sz-it.nz*q
    else
      it=items[2]
      phase=x*it.kx+z*it.kz+t*it.speed
      sum=sum+sin(phase)*it.weight
      q=0.20*hh*it.weight*cos(phase)
      sx=sx-it.nx*q;sz=sz-it.nz*q
      it=items[3]
      phase=x*it.kx+z*it.kz+t*it.speed
      sum=sum+sin(phase)*it.weight
      q=0.20*hh*it.weight*cos(phase)
      sx=sx-it.nx*q;sz=sz-it.nz*q
    end
    it=items[4]
    phase=x*it.kx+z*it.kz+t*it.speed
    sum=sum+sin(phase)*it.weight
    q=0.20*hh*it.weight*cos(phase)
    sx=sx-it.nx*q;sz=sz-it.nz*q
    it=items[5]
    phase=x*it.kx+z*it.kz+t*it.speed
    sum=sum+sin(phase)*it.weight
    q=0.20*hh*it.weight*cos(phase)
    sx=sx-it.nx*q;sz=sz-it.nz*q
  else
    -- Numeric traversal is materially cheaper in the per-vertex water hot path
    -- than ipairs on low-power Lua runtimes and preserves the exact train order.
    for i=1,#items do
      local it=items[i];local phase=x*it.kx+z*it.kz+t*it.speed
      if i==1 then phase=phase+bendPhase;sum=sum+sin(phase)*it.weight*env
      else sum=sum+sin(phase)*it.weight end
      if doHoriz and (it.nx~=0 or it.nz~=0) then
        local q=0.20*hh*it.weight*cos(phase)
        sx=sx-it.nx*q;sz=sz-it.nz*q
      end
    end
  end
  if doHoriz then
    local lim=min(1.75,0.30*hh);local l2=sx*sx+sz*sz
    -- Most vertices never hit the orbital clamp. Avoid sqrt entirely in that
    -- overwhelmingly common case; when clamping is needed, the old formula is
    -- evaluated unchanged.
    if l2>lim*lim and l2>0 then local l=sqrt(l2);sx,sz=sx*lim/l,sz*lim/l end
  end
  return max(0,min(1,sum*0.5+0.5)),sx,sz
end
-- Developer/QA oracle seam for the GPU-water prototype. Production rendering
-- continues to use the local function directly; exporting it changes no output.
C._waveSampleAtT=waveSampleAtT
local function waveRawAtT(Water,x,z,t,pass)
  local raw=waveSampleAtT(Water,x,z,t,0,pass and pass.kernel,pass)
  return raw
end
local function waveRawAt(Water,x,z) return waveRawAtT(Water,x,z,waveTimeValue(Water)) end
-- physicalWaveHeightForBody is declared above buildFishRows for fish/surface parity.
local function waveHorizontalAtT(Water,x,z,t,h) local _,sx,sz=waveSampleAtT(Water,x,z,t,h);return sx,sz end

function C.waveDisplacementAt(x,z,continuous)
  if C._enabled==false then return 0 end
  local CW=C._CW or req("ConnectedWater");local Water=C._Water or req("Water")
  local b=CW and CW.bodyAt and CW.bodyAt(x,z) or nil
  if not b or b.loadBearing or motionFactorForBody(b)<=0 then return 0 end
  if not C._centeredRelief then return 0 end
  local h=C._usingPhysicalSurface and physicalWaveHeightForBody(b) or (tonumber(C.currentWaveHeight) or tonumber(Water and Water.WAVE_HEIGHT) or 0)
  if C._usingPhysicalSurface then h=localWaveHeightForBody(b,x,z,h) end
  if h<=0 then return 0 end
  local raw=waveRawAt(Water,tonumber(x) or 0,tonumber(z) or 0)
  if continuous then return (raw-0.5)*h end
  return floor(raw*h+0.5)-h*0.5
end
function C.visualSurfaceYAt(x,z,continuous)
  local CW=C._CW or req("ConnectedWater");local b=CW and CW.bodyAt and CW.bodyAt(x,z) or nil
  if not b then return nil end
  local datum=-2+effectiveTide(b)
  if b.loadBearing then return datum end
  return datum+C.waveDisplacementAt(x,z,continuous)
end


-- -------------------------------------------------------------------------
-- Real 3D liquid surface + whitewater
--
-- Voxel Realism's native reflective pass shades a flat rasterised sheet and
-- ray-marches relief in the fragment shader. From an elevated overworld view
-- that can still have the silhouette of a rectangle. Weather FX 8.1.33 keeps
-- that mature reflection/Fresnel pass but feeds it a genuinely displaced mesh
-- whose vertices follow the same wave spectrum. The cartridge mask remains the
-- shoreline authority and the collision plane remains the stable tide datum.

local function surfaceStepForBody(b)
  if (tonumber(b and b.cellSize) or 16)<=8 then return 4 end
  -- Geometry carries the large silhouette while the reflective shader carries
  -- the fine normal/detail field. 4 px is reserved for small close-scale water;
  -- broad lakes/seas use 8 px, still giving roughly ten samples across the
  -- dominant 78 px swell while cutting vertex/trig traffic by about 4x.
  local area=tonumber(b and b.area) or 0
  return area>256 and 8 or 4
end

physicalWaveHeightForBody=function(b)
  local motion=motionFactorForBody(b)
  local w=max(0,tonumber(b and b.wave) or 0)
  if motion<=0 or w<=0 then return 0 end
  local kind=tostring(b and (b.waveKind or b.kind) or "LAKE")
  local floorH=(kind=="SEA" and 3.20) or (kind=="LAKE" and 2.65) or (kind=="RIVER" and 1.85) or 1.25
  local capH=(kind=="SEA" and 9.25) or (kind=="LAKE" and 8.25) or (kind=="RIVER" and 5.75) or 3.75
  -- 8.5.3: any remaining ice is wave-locked in ConnectedWater. Once fully
  -- thawed, multiply the whole relief envelope by the post-thaw motion factor
  -- so the old calm-water floor cannot pop in at full height on one frame.
  return max(floorH,min(capH,0.95+5.55*w))*motion
end

-- Large-scale fetch follows the connected body's outer shoreline. Small docks
-- and internal platforms can still make local foam, but do not flatten the
-- offshore swell of a large lake/sea.
local function fetchScale707(kind)
  if kind=="SEA" then return .70,.48
  elseif kind=="LAKE" then return .74,.36
  elseif kind=="RIVER" then return .86,.11 end
  return .82,.08
end
local function waveScale(b,x,z,weatherDetail)
  local CW=C._CW or req("ConnectedWater");local q=0
  local valid=false
  if CW and type(CW.openWaterFactorAt)=="function" then
    local ok,v=hostTry(CW.openWaterFactorAt,x,z,b)
    if ok and tonumber(v) then q=max(0,min(1,tonumber(v)));valid=true end
  end
  local kind=tostring(b and (b.waveKind or b.kind) or "LAKE");local scale
  if kind=="SEA" then scale=.70+(.48*q)*weatherDetail
  elseif kind=="LAKE" then scale=.74+(.36*q)*weatherDetail
  elseif kind=="RIVER" then scale=.86+(.11*q)*weatherDetail
  else scale=.82+(.08*q)*weatherDetail end
  return scale,valid
end
localWaveHeightForBody=function(b,x,z,h,detail)
  h=tonumber(h) or physicalWaveHeightForBody(b)
  if h<=0 then return 0 end
  return h*waveScale(b,x,z,detail or max(.35,min(1,settingScalar("waterWeatherDetailScale",.80))))
end
C._localWaveHeightForBody=localWaveHeightForBody

-- Only reserve contiguous arrays of known size on the ordinary mesh path.
-- Hosts without LuaJIT's table.new still build identical growing arrays.
function C._array711(n)
  if C._reserve711==nil then
    local ok,fn=pcall(require,"table.new")
    C._reserve711=ok and type(fn)=="function" and fn or false
  end
  if C._reserve711 and n>0 and n<=262144 then return C._reserve711(n,0) end
  return {}
end

-- Stationary vertices sample the same shoreline fetch for the lifetime of
-- their topology. Cache only that multiplier. Tide, train phase, motion and
-- the actual height remain live, and moving foam always samples its own XZ.
local function surfaceScales(e,b,detail)
  local cw=C._CW
  if not (cw and cw._topologyKey and cw.openWaterFactorAt) then return nil end
  local f=e.fetch
  if f and f.body==b and f.detail==detail and f.sampler==cw.openWaterFactorAt
      and f.kind==b.kind and f.waveKind==b.waveKind and f.islands==b._fetchIslandDist
      and f.near==b._fetchNear and f.full==b._fetchFull and f.tile==cw.TILE
      and f.minX==b.minGX and f.maxX==b.maxGX and f.minZ==b.minGZ and f.maxZ==b.maxGZ then
    return f.values
  end
  e.fetch={body=b,detail=detail,sampler=cw.openWaterFactorAt,values=C._ordinary705 and C._array711(#e.coords/2) or {},
    kind=b.kind,waveKind=b.waveKind,islands=b._fetchIslandDist,
    near=b._fetchNear,full=b._fetchFull,tile=cw.TILE,
    minX=b.minGX,maxX=b.maxGX,minZ=b.minGZ,maxZ=b.maxGZ}
  -- Resolve the pure built-in shoreline fetch in one protected call.
  -- First-use geometry can contain thousands of points. Replaced callbacks
  -- still use waveScale with an individual error boundary at every point.
  if C._ordinary705 and cw.fillFetch706 and #e.coords>=48 then
    local base,gain=fetchScale707(b.waveKind or b.kind)
    local ok,complete=hostTry(cw.fillFetch706,b,e.coords,e.fetch.values,base,gain,detail)
    if not ok or not complete then e.fetch.values={} end
  end
  return e.fetch.values
end

-- Only the immutable numeric layout survives a normal outdoor handoff.
-- Re-evaluate exposed shores on each arrival. An adjacent 8 px body can
-- change pinning even when every 16 px cell on this side is unchanged.
-- Keep no GPU resource, live body, host reference, fetch, tide or wave state.
local function surfaceLayout705(cells,edges,step,size)
  for i,item in ipairs(C._layouts705 or {}) do
    local same=item.step==step and item.size==size and #item.cells==#cells*2 and #item.edges==#edges*4
    if same then
      for j,c in ipairs(cells) do
        if item.cells[j*2-1]~=c.gx or item.cells[j*2]~=c.gz then same=false;break end
      end
    end
    if same then
      for j,r in ipairs(edges) do
        local k=j*4
        if item.edges[k-3]~=r[1] or item.edges[k-2]~=r[2] or item.edges[k-1]~=r[3] or item.edges[k]~=r[4] then
          same=false;break
        end
      end
      if same then
        if i>1 then table.remove(C._layouts705,i);table.insert(C._layouts705,1,item) end
        return item
      end
    end
  end
end
local function rememberLayout705(b,step,size,edges,coords,pins,indices)
  local count=#b.cells*2+#edges*4+#coords+#pins+#indices
  -- The Route 19 / Fuchsia pair has 29 shapes and 368901 numeric elements.
  -- Eight entries evicted every large surface before even one city revisit.
  -- Bound both total slots and shape count. One outlier cannot evict both
  -- shores, and no shape retains a live map, material, mesh or wave phase.
  if count>196608 then return end
  local pool=C._layouts705 or {}
  local total=count
  for i,item in ipairs(pool) do
    total=total+item.count
    if i>=32 or total>393216 then
      for j=#pool,i,-1 do pool[j]=nil end
      break
    end
  end
  local cells,edge=C._array711(#b.cells*2),C._array711(#edges*4)
  for i,c in ipairs(b.cells) do cells[2*i-1],cells[2*i]=c.gx,c.gz end
  for i,r in ipairs(edges) do
    local j=i*4
    edge[j-3],edge[j-2],edge[j-1],edge[j]=r[1],r[2],r[3],r[4]
  end
  table.insert(pool,1,{cells=cells,edges=edge,count=count,step=step,size=size,coords=coords,pins=pins,indices=indices})
  C._layouts705=pool
end

-- Ordinary 8/16 px cartridge cells always subdivide evenly. A one-station
-- border lets us walk each shoreline ring with +/-1 and +/-pitch, including
-- negative world coordinates. Sparse or off-grid bodies use the original
-- rounded weld. Keep identical corner order (including the diagonal).
local function denseSurface707(cells,size,step,edges,coords,indices)
  if size~=8 and size~=16 then return end
  local x0,x1,z0,z1=math.huge,-math.huge,math.huge,-math.huge
  for i=1,#cells do
    local c=cells[i]
    local x,z=c.gx,c.gz
    if x~=floor(x) or z~=floor(z) or abs(x)>16777216 or abs(z)>16777216 then return end
    x0,x1,z0,z1=min(x0,x),max(x1,x),min(z0,z),max(z1,z)
  end
  local n=size/step
  local pitch=(x1-x0+1)*n+3
  local count=pitch*((z1-z0+1)*n+3)
  if count>262144 or count>#cells*n*n*6 then return end
  local grid=C._array711(count)
  if not C._reserve711 then for i=1,count do grid[i]=false end end
  local vertices=0
  local function add(k,x,z)
    vertices=vertices+1
    grid[k]=vertices
    coords[2*vertices-1],coords[2*vertices]=x,z
    return vertices
  end
  local j=0
  for i=1,#cells do
    local c=cells[i]
    local bx,bz=c.gx*size,c.gz*size
    local first=((c.gz-z0)*n+1)*pitch+(c.gx-x0)*n+2
    for dz=0,n-1 do
      local k=first+dz*pitch
      local z=bz+dz*step
      local a=grid[k] or add(k,bx,z)
      local d=grid[k+pitch]
      for dx=1,n do
        k=k+1
        local x=bx+dx*step
        local b=grid[k] or add(k,x,z)
        local cc=grid[k+pitch] or add(k+pitch,x,z+step)
        d=d or add(k+pitch-1,x-step,z+step)
        indices[j+1],indices[j+2],indices[j+3]=a,b,cc
        indices[j+4],indices[j+5],indices[j+6]=a,cc,d
        j=j+6
        a,d=b,cc
      end
    end
  end
  local pins,queue=C._array711(vertices),{}
  for i=1,vertices do pins[i]=1 end
  local tail=0
  local function mark(k,p)
    local id=grid[k]
    if id and pins[id]==1 then
      pins[id]=p
      tail=tail+1;queue[tail]=k
    end
  end
  for i=1,#edges do
    local r=edges[i]
    local k=(r[2]/step-z0*n+1)*pitch+r[1]/step-x0*n+2
    local stride=((r[4]-r[2])*pitch+r[3]-r[1])/size
    for t=0,n do mark(k+t*stride,0) end
  end
  local first=1
  -- Distance three is already full motion. No queue or probes for it.
  for ring=1,2 do
    local last=tail
    for i=first,last do
      local k=queue[i]
      mark(k+1,ring/3);mark(k-1,ring/3)
      mark(k+pitch,ring/3);mark(k-pitch,ring/3)
    end
    first=last+1
  end
  return pins
end

-- Native stream meshes copy the data at submission. Repurpose the released
-- meshes' numeric rows exactly once. At a doorway the same station counts
-- often return, so take a complete array without moving every row pointer.
-- Counts never authorize geometry reuse. Rewrite all six fields before use.
local function fillSurface707(rows,coords,count)
  local pool=C._rowPool707
  if pool then
    for i=#pool,max(1,#pool-31),-1 do
      local batch=pool[i]
      if #batch==count then
        pool[i]=pool[#pool];pool[#pool]=nil
        for j=1,count do
          local x,z=coords[2*j-1],coords[2*j]
          local r=batch[j]
          r[1],r[2],r[3],r[4],r[5],r[6]=x,-2,z,x/64,z/64,1
        end
        return batch
      end
    end
  end
  if count>=64 and C._reserve711 then rows=C._array711(count) end
  local source=pool and pool[#pool]
  local pos=source and #source or 0
  for i=1,count do
    local x,z=coords[2*i-1],coords[2*i]
    if pos>0 then
      local r=source[pos]
      r[1],r[2],r[3],r[4],r[5],r[6]=x,-2,z,x/64,z/64,1
      rows[i]=r;source[pos]=nil;pos=pos-1
      if pos==0 then
        pool[#pool]=nil;source=pool[#pool];pos=source and #source or 0
      end
    else
      rows[i]={x,-2,z,x/64,z/64,1}
    end
  end
  return rows
end

-- A large wet area can have thousands more stations than the adjacent
-- coast. Keep just this difference available for the return crossing,
-- within the same 32768-row handoff cap. Drop it on small or dry maps.
local function trimSurfacePool710(entries)
  local pool=C._rowPool707
  if not pool then return end
  local left=0
  for i=1,#pool do left=left+#pool[i] end
  if entries and left>0 and left<=12288 then
    local used=0
    for _,e in pairs(entries) do used=used+e.vertexCount end
    if used>=8192 and used+left<=32768 then return end
  end
  C._rowPool707=nil
end

local function surfaceEntryForBody(b,V3)
  if not (b and b.cells and #b.cells>0 and love and love.graphics and love.graphics.newMesh and V3 and V3.FORMAT) then return nil end
  local step=surfaceStepForBody(b);local cellSize=tonumber(b.cellSize) or 16;local key=b.signature.."|physical|"..tostring(step).."|"..tostring(cellSize).."|"..tostring(C._CW and C._CW._topologyKey or "")
  local e=C._surfaceEntries[key];if e then return e end
  local rows,coords,indexBy,indices,edges={},{},{},{},{}
  -- Numeric rows keep negative and fractional grid stations distinct. Only
  -- the vertex lookup rounds, just as the original welded coordinate did.
  -- Both lookup grids are local to this topology construction.
  local cells={}
  for _,c in ipairs(b.cells) do
    local row=cells[c.gz]
    if not row then row={};cells[c.gz]=row end
    row[c.gx]=true
  end
  for _,c in ipairs(b.cells) do
    local x0,z0=c.gx*cellSize,c.gz*cellSize
    local gx,gz=c.gx,c.gz;local x1,z1=x0+cellSize,z0+cellSize
    -- edge normal points inward. It is used by shore-break foam and also marks
    -- vertices that must not slide horizontally under authored land.
    local row=cells[gz]
    if not row[gx-1] and trueShore(b,gx-1,gz,cellSize) then edges[#edges+1]={x0,z0,x0,z1,1,0} end
    if not row[gx+1] and trueShore(b,gx+1,gz,cellSize) then edges[#edges+1]={x1,z1,x1,z0,-1,0} end
    if not (cells[gz-1] and cells[gz-1][gx]) and trueShore(b,gx,gz-1,cellSize) then edges[#edges+1]={x1,z0,x0,z0,0,1} end
    if not (cells[gz+1] and cells[gz+1][gx]) and trueShore(b,gx,gz+1,cellSize) then edges[#edges+1]={x0,z1,x1,z1,0,-1} end
  end

  local ordinary=C._ordinary705
  -- Small ponds use a finer grid. Even three cells can have 65 stations.
  local reusable=ordinary and #b.cells>=3
  local source=reusable and surfaceLayout705(b.cells,edges,step,cellSize)
  local pins
  if source then
    coords,pins,indices=source.coords,source.pins,source.indices
    rows=fillSurface707(rows,coords,#pins)
  elseif reusable then
    if cellSize==8 or cellSize==16 then
      local n=cellSize/step
      indices=C._array711(#b.cells*n*n*6)
    end
    pins=denseSurface707(b.cells,cellSize,step,edges,coords,indices)
    if pins then
      rows=fillSurface707(rows,coords,#pins)
      rememberLayout705(b,step,cellSize,edges,coords,pins,indices)
    end
  end
  if not pins then
    local function lookup(x,z)
      local row=indexBy[floor(z+0.5)]
      return row and row[floor(x+0.5)]
    end
    local function vertex(x,z)
      local ix,iz=floor(x+0.5),floor(z+0.5)
      local row=indexBy[iz]
      if not row then row={};indexBy[iz]=row end
      local idx=row[ix]
      if idx then return idx end
      idx=#rows+1;row[ix]=idx
      rows[idx]={x,-2,z,x/64,z/64,1};coords[idx*2-1]=x;coords[idx*2]=z
      return idx
    end
    local count=0
    for _,c in ipairs(b.cells) do
      local x0,z0=c.gx*cellSize,c.gz*cellSize
      for dz=0,cellSize-step,step do for dx=0,cellSize-step,step do
        local x,z=x0+dx,z0+dz
        local a=vertex(x,z);local bb=vertex(x+step,z);local cc=vertex(x+step,z+step);local d=vertex(x,z+step)
        indices[count+1]=a;indices[count+2]=bb;indices[count+3]=cc
        indices[count+4]=a;indices[count+5]=cc;indices[count+6]=d
        count=count+6
      end end
    end
    -- Shore-pinning mask: 0 at the exact cartridge coastline, blended to full
    -- Gerstner orbital motion over three tessellation rings.
    local dist,queue={},{};local qh=1
    local function markEdge(x0,z0,x1,z1)
      local dx,dz=x1-x0,z1-z0;local len=max(abs(dx),abs(dz));local count=max(1,floor(len/step+0.5))
      for j=0,count do
        local x=x0+dx*j/count;local z=z0+dz*j/count;local idx=lookup(x,z)
        if idx and dist[idx]==nil then dist[idx]=0;queue[#queue+1]=idx end
      end
    end
    for _,edge in ipairs(edges) do markEdge(edge[1],edge[2],edge[3],edge[4]) end
    while queue[qh] do
      local idx=queue[qh];qh=qh+1;local x,z=coords[idx*2-1],coords[idx*2];local nd=dist[idx]+1
      if nd<=3 then
        -- Build-time shoreline BFS used to allocate four tiny coordinate tables
        -- for every visited vertex. Probe the same four neighbors directly.
        local ni=lookup(x+step,z);if ni and dist[ni]==nil then dist[ni]=nd;queue[#queue+1]=ni end
        ni=lookup(x-step,z);if ni and dist[ni]==nil then dist[ni]=nd;queue[#queue+1]=ni end
        ni=lookup(x,z+step);if ni and dist[ni]==nil then dist[ni]=nd;queue[#queue+1]=ni end
        ni=lookup(x,z-step);if ni and dist[ni]==nil then dist[ni]=nd;queue[#queue+1]=ni end
      end
    end
    pins={};for i=1,#rows do pins[i]=min(1,(dist[i] or 3)/3) end

    if reusable then rememberLayout705(b,step,cellSize,edges,coords,pins,indices) end
  end
  -- The first update always writes the complete displaced surface before
  -- ownership is accepted. Skip uploading a flat copy to the same buffer.
  local ok,m=hostTry(love.graphics.newMesh,V3.FORMAT,ordinary and #rows or rows,"triangles","stream")
  if ordinary and (not ok or not m) then ok,m=hostTry(love.graphics.newMesh,V3.FORMAT,rows,"triangles","stream") end
  if not ok or not m then return nil end
  if type(m.setVertexMap)~="function" then if m.release then hostTry(m.release,m) end;return nil end
  local okMap,result=hostTry(m.setVertexMap,m,indices)
  if not okMap or (ordinary and result==false) then
    if m.release then hostTry(m.release,m) end
    return nil
  end
  e={mesh=m,rows=rows,coords=coords,pins=pins,indices=indices,edges=edges,step=step,lastT=nil,lastH=nil,vertexCount=#rows,indexCount=#indices}
  if ordinary then e.cells705=b.cells;e.indices=nil end
  C._surfaceEntries[key]=e;return e
end

-- The finite 4/8px water and the distant 32px ocean can share the same
-- reflective shader and still form a *geometric* line: a fine wave crest at
-- z=16 will not lie on the outer triangle interpolated between z=0 and 32.
-- Weld just the finite synthetic-apron perimeter into that coarse triangle,
-- then restore its original fine waves over a 32px interior band. Do not add
-- Cartesian axes across the entire 32K ocean (which exhausts its mesh budget).
-- Descriptors depend on the real outer mesh's axis stations, not a guessed
-- 32px lattice; connected-map holes may introduce additional stations.
local function syntheticSeaSeam(e,b,outer,sea)
  local descriptors={}
  if not (b and b.voidWater and b.visualOnly and outer and sea and sea.holes
      and outer.xs and outer.zs and e and e.coords) then return descriptors end
  local root
  for _,hole in ipairs(sea.holes) do if hole.inner then root=hole;break end end
  if not root then return descriptors end
  local coords=outer.coords
  local stations={}
  -- Each join below fixes one endpoint coordinate to a root boundary.
  -- Ignore unrelated horizon stations before formatting any string keys.
  -- Include the full boundary lines, even beyond corners, so the original
  -- bracketing interval and missing-neighbor behavior stay intact.
  local borderOnly=C._ordinary705
  for i=1,outer.vertexCount or #outer.rows do
    local x,z=coords[i*2-1],coords[i*2]
    if not borderOnly or x==root.x0 or x==root.x1 or z==root.z0 or z==root.z1 then
      stations[tostring(x)..":"..tostring(z)]=(outer.fades and outer.fades[i]) or 1
    end
  end
  -- Adjacent fine rows repeatedly query the same boundary interval and
  -- fraction. Share the lookup, never the final per-vertex blend or join.
  local lines=borderOnly and {x={},z={}}
  local function edge(x,z,axis,constant)
    local p=axis=="x" and x or z
    local arr=axis=="x" and outer.xs or outer.zs
    local aa,bb,line
    if lines then
      line=lines[axis][constant]
      if not line then line={};lines[axis][constant]=line end
      local saved=line[p]
      if saved then return {saved[1],saved[2],saved[3],saved[4],saved[5]} end
      -- Match the first inclusive interval even at exact axis stations.
      local lo,hi=2,#arr
      if hi<2 or p<arr[1] or p>arr[hi] then return nil end
      while lo<hi do
        local mid=floor((lo+hi)/2)
        if arr[mid]<p then lo=mid+1 else hi=mid end
      end
      aa,bb=arr[lo-1],arr[lo]
    else
      for j=1,#arr-1 do
        if p>=arr[j] and p<=arr[j+1] then aa,bb=arr[j],arr[j+1];break end
      end
    end
    if not aa then return nil end
    local ax,az,bx,bz
    if axis=="x" then ax,az,bx,bz=aa,constant,bb,constant
    else ax,az,bx,bz=constant,aa,constant,bb end
    if not (stations[tostring(ax)..":"..tostring(az)]
        and stations[tostring(bx)..":"..tostring(bz)]) then return nil end
    local pair={ax,az,bx,bz,bb>aa and (p-aa)/(bb-aa) or 0}
    if line then line[p]=pair end
    return pair
  end
  for i=1,#e.rows do
    local x,z=e.coords[i*2-1],e.coords[i*2]
    if x>=root.x0 and x<=root.x1 and z>=root.z0 and z<=root.z1 then
      local dx=min(x-root.x0,root.x1-x)
      local dz=min(z-root.z0,root.z1-z)
      local distance=min(dx,dz)
      if distance<32 then
        local desc
        if dx<=dz then desc=edge(x,z,"z",x-root.x0<=root.x1-x and root.x0 or root.x1)
        else desc=edge(x,z,"x",z-root.z0<=root.z1-z and root.z0 or root.z1) end
        if desc then desc[6]=1-smooth01(distance/32);descriptors[i]=desc end
      end
    end
  end
  return descriptors,stations
end

local function compileSeamSamples(e,outer,stations)
  local seam=e and e.seam or {}
  e._seamVertices683=nil
  if next(seam)==nil then
    -- Ordinary lakes and ponds never join the distant ocean. Clear any
    -- previous weld without indexing thousands of unrelated stations.
    e._seamSamplePoints,e._seamSampleFades={},{}
    e._seamRaw,e._seamSx,e._seamSz,e._seamDy={},{},{},{}
    return
  end
  local points,indexBy,fades={},{},{}
  -- Cache the ACTUAL coarse-ocean station fade at topology-build time. The
  -- outer mesh attenuates orbital X/Z and vertical relief around its root hole;
  -- a seam sample that ignores that fade welds the fine apron to a different
  -- moving surface and creates a straight breathing rim in FPV. String keys are
  -- deliberately confined to this rare compile path; live frames stay numeric.
  local outerFadeByPoint=stations or {}
  if not stations and outer and outer.coords and outer.rows then
    for i=1,outer.vertexCount or #outer.rows do
      local x,z=outer.coords[i*2-1],outer.coords[i*2]
      outerFadeByPoint[tostring(x)..":"..tostring(z)]=(outer.fades and outer.fades[i]) or 1
    end
  end
  local function pointId(x,z)
    local key=tostring(x)..":"..tostring(z);local id=indexBy[key]
    if id then return id end
    id=#points/2+1;indexBy[key]=id;points[id*2-1],points[id*2]=x,z
    fades[id]=outerFadeByPoint[key] or 1
    return id
  end
  local perimeter={}
  for i=1,#(e and e.rows or {}) do
    local join=seam[i]
    if join then
      join[7],join[8]=pointId(join[1],join[2]),pointId(join[3],join[4])
      perimeter[#perimeter+1]=i
    end
  end
  e._seamVertices683=perimeter
  e._seamSamplePoints=points
  e._seamSampleFades=fades
  e._seamRaw=e._seamRaw or {};e._seamSx=e._seamSx or {};e._seamSz=e._seamSz or {};e._seamDy=e._seamDy or {}
end
C._compileSeamSamples=compileSeamSamples

local function updatePhysicalSurface(e,Water,h,t,b,outer,sea,outerH)
  if not (e and e.mesh and e.mesh.setVertices) then return false end
  if e._seamOuter~=outer or e._seamBody~=b then
    local seam,stations=syntheticSeaSeam(e,b,outer,sea)
    e.seam=seam
    compileSeamSamples(e,outer,stations)
    e._seamOuter,e._seamBody=outer,b
    e.lastT=nil
  end
  local points=e._seamSamplePoints or {}
  local joined=#points>0
  local detail=h>0 and max(.35,min(1,settingScalar("waterWeatherDetailScale",.80))) or 0
  local scales=h>0 and surfaceScales(e,b,detail) or nil
  -- Only welded perimeter rows depend on the outer wave height and tide.
  -- The body model translation remains live for every other surface. Keep
  -- the original dependencies on hosts without a stable fetch topology.
  local trackOuter=joined or (h>0 and not scales)
  local tideDelta=trackOuter and ((sea and effectiveTide(sea) or 0)-effectiveTide(b)) or 0
  local steady=h==0 and (not joined or outerH==0)
  local train=Water and Water.WAVE_TRAINS and Water.WAVE_TRAINS[1]
  local kernel=train and waveKernel(Water)
  local spectrum=kernel and kernel.items[1]
  local sameLocal=e.lastT~=nil and ((e.lastT==t and e.lastTrain681==train
      and e.lastSpectrum683==spectrum) or steady)
      and e.lastH==h and e.lastDetail==detail and e.lastScales==scales
  if sameLocal and (not trackOuter or (e.lastOuterH==outerH and e.lastTideDelta==tideDelta)) then return true end
  -- On a held wave beat, only the welded perimeter depends on a changing
  -- outer height or tide. Keep the other vertices exactly as uploaded.
  -- Unversioned shoreline reads and failed uploads still take the full path.
  local perimeter=sameLocal and joined and (scales or h==0) and e._seamVertices683
  local rows,coords,pins=e.rows,e.coords,e.pins
  local seam=e.seam or {}
  local rawCache,sxCache,szCache,dyCache=e._seamRaw,e._seamSx,e._seamSz,e._seamDy
  local seamFades=e._seamSampleFades or {}
  local oh=outerH or 0
  local retryFetch=false
  for id=1,#points/2 do
    local px,pz=points[id*2-1],points[id*2]
    -- Match updateOuterSea() exactly: the coarse ocean uses ONE outer-sea wave
    -- height, then attenuates all displacement by its per-station hole fade.
    -- Do not run localWaveHeightForBody() here; that function belongs to the
    -- fine/authored surface and was the source of a near/far seam mismatch.
    local fade=seamFades[id] or 1
    local raw,sx,sz=waveSampleAtT(Water,px,pz,t,oh,kernel)
    rawCache[id]=raw
    sxCache[id]=sx*fade
    szCache[id]=sz*fade
    dyCache[id]=(raw-0.5)*oh*fade
  end
  for index=1,perimeter and #perimeter or #rows do
    local i=perimeter and perimeter[index] or index
    local x,z=coords[i*2-1],coords[i*2]
    local scale=scales and scales[i]
    if h>0 and not scale then
      local valid
      -- A host fetch callback can change the train table. Re-check the
      -- spectrum after crossing that boundary, even inside one mesh pass.
      kernel=nil
      scale,valid=waveScale(b,x,z,detail)
      if scales then
        if valid then scales[i]=scale else retryFetch=true end
      end
    end
    local localH=h*(scale or 0)
    local raw,sx,sz=0.5,0,0
    if localH~=0 then raw,sx,sz=waveSampleAtT(Water,x,z,t,localH,kernel) end
    local pin=pins[i] or 0
    local r=rows[i];r[1]=x+sx*pin;r[2]=-2+h*0.5+(raw-0.5)*localH;r[3]=z+sz*pin
    local join=seam[i]
    if join then
      local ai,ci=join[7],join[8];local alpha,weight=join[5],join[6]
      local outerSx=lerp(sxCache[ai],sxCache[ci],alpha)
      local outerSz=lerp(szCache[ai],szCache[ci],alpha)
      local outerDy=lerp(dyCache[ai] or 0,dyCache[ci] or 0,alpha)
      r[1]=r[1]+(outerSx-sx*pin)*weight
      r[2]=r[2]+(tideDelta+outerDy-(raw-0.5)*localH)*weight
      r[3]=r[3]+(outerSz-sz*pin)*weight
    end
  end
  local ok=submitted678(e.mesh.setVertices,e.mesh,rows,1,#rows)
  if ok and not retryFetch then
    e.lastT,e.lastH,e.lastOuterH,e.lastTideDelta=t,h,outerH,tideDelta
    e.lastDetail,e.lastScales,e.lastTrain681,e.lastSpectrum683=detail,scales,train,spectrum
  else
    e.lastT=nil -- retry a refused upload or incomplete shoreline sample
  end
  return ok
end

-- Exact-row dynamic streams: same V3 vertex format/order/count, but on the
-- verified LuaJIT/LÖVE host BinaryStreamMesh can pack persistent ByteData via
-- FFI instead of asking LÖVE to walk thousands of nested Lua vertex tables.
-- Unsupported hosts retain the original Mesh:setVertices path unchanged.
local function dynamicStream(slot,V3,cap,chunk)
  if C[slot] then return C[slot] end
  if C[slot.."Unavailable"] then return nil end
  if not (V3 and V3.FORMAT) then return nil end
  local B=req("BinaryStreamMesh")
  if not (B and type(B.new)=="function") then C[slot.."Unavailable"]=true;return nil end
  -- Gen1Recomp 0.3.20 deliberately denies `ffi` inside mod sandboxes. Do not
  -- pay an extra abstraction call just to fall back to the exact same table
  -- upload there; retain the old Mesh:setVertices path directly. Hosts that
  -- explicitly expose the binary API still opt into the reusable stream.
  if type(B.binarySupported)=="function" and not B.binarySupported() then C[slot.."Unavailable"]=true;return nil end
  local stream,err=B.new(V3.FORMAT,{mode="triangles",usage="stream",capacity=cap,chunk=chunk or 256})
  if not stream then C[slot.."Unavailable"]=true;C._lastHostError=tostring(err);return nil end
  C[slot]=stream;return stream
end

local function ensureFoamMesh(V3,cap)
  cap=cap or 18000
  local stream=dynamicStream("_foamStream",V3,cap,512)
  if stream and stream.meshObject then local m=stream:meshObject();if m then C.foamMesh=m;return m end end
  if C.foamMesh then return C.foamMesh end
  if not (love and love.graphics and love.graphics.newMesh and V3 and V3.FORMAT) then return nil end
  local ok,m=hostTry(love.graphics.newMesh,V3.FORMAT,cap,"triangles","stream")
  if ok then C.foamMesh=m end;return C.foamMesh
end
local function ensureMistMesh(V3,cap)
  cap=cap or 3600
  if C.mistMesh then return C.mistMesh end
  if not (love and love.graphics and love.graphics.newMesh and V3 and V3.FORMAT) then return nil end
  local ok,m=hostTry(love.graphics.newMesh,V3.FORMAT,cap,"triangles","stream")
  if ok then C.mistMesh=m end;return C.mistMesh
end
local function foamPush(rows,n,x,y,z,u,v,shade)
  n=n+1;local r=rows[n]
  if not r then rows[n]={x,y,z,u,v,shade or 1};return n end
  r[1],r[2],r[3],r[4],r[5],r[6]=x,y,z,u,v,shade or 1;return n
end
local function foamQuadCoords(rows,n,x1,y1,z1,x2,y2,z2,x3,y3,z3,x4,y4,z4)
  -- Hot water frames already reuse `rows`; keep the geometry scalar too. The
  -- old helper required four freshly allocated point tables for every curl
  -- segment even though the GPU receives the same six vertices either way.
  n=foamPush(rows,n,x1,y1,z1,0,0,1);n=foamPush(rows,n,x2,y2,z2,1,0,1);n=foamPush(rows,n,x3,y3,z3,1,1,1)
  -- All six-row packets use the same diagonal, even when a ribbon
  -- replaces a curl. The mesh reads these shared rows synchronously.
  if C._sharedRows709 then
    rows[n+1],rows[n+2]=rows[n-2],rows[n];n=n+2
  else
    n=foamPush(rows,n,x1,y1,z1,0,0,1);n=foamPush(rows,n,x3,y3,z3,1,1,1)
  end
  n=foamPush(rows,n,x4,y4,z4,0,1,1)
  return n
end
local function waterYAtT(b,Water,h,t,x,z,detail,pass)
  if pass then
    -- Only the built-in sampler enters here. Fetch stays live at the
    -- actual displaced point, including the island distance field.
    if h<=0 then return pass.datum end
    local q=pass.fetch(x,z,b)
    local localH=h*(pass.base+(pass.gain*q)*detail)
    return pass.datum+(waveRawAtT(Water,x,z,t,pass)-.5)*localH
  end
  local localH=C._usingPhysicalSurface and localWaveHeightForBody(b,x,z,h,detail) or h
  return -2+effectiveTide(b)+(waveRawAtT(Water,x,z,t)-0.5)*localH
end
local function primaryDirection(Water)
  local tr=Water and Water.WAVE_TRAINS and Water.WAVE_TRAINS[1]
  if not tr then return 1,0,-1,0,0 end
  local kx,kz=tonumber(tr[1]) or 0,tonumber(tr[2]) or 0
  local l=sqrt(kx*kx+kz*kz);if l<1e-6 then return 1,0,-1,0,0 end
  local dx,dz=kx/l,kz/l
  -- phase=kx+wt travels opposite k for positive omega. The fifth return is
  -- physical crest speed in world pixels/second, used by temporally coherent
  -- whitewater tracks so foam rides the same dominant crest instead of hopping
  -- between fixed sample points.
  local speed=abs(tonumber(tr[3]) or 0)/l
  return dx,dz,-dx,-dz,speed
end

-- Foam in 8.1.33/8.1.34 was generated by re-testing fixed world points each
-- frame. A point could be above the crest threshold on frame N, vanish on N+1,
-- and a distant point could qualify instead. That is the white-square
-- "teleporting" failure. 8.1.35 uses analytic persistent tracks instead:
-- every candidate has a deterministic lifetime and moves continuously with the
-- dominant crest/current. A reset happens only at zero-size at the ends of the
-- envelope, so changing cycles cannot produce a visible jump.
local function foamEnvelope(q)
  q=q-floor(q)
  local rise=smooth01(min(1,q/0.20))
  local fall=smooth01(min(1,(1-q)/0.24))
  return rise*fall
end

local function trackPhase(t,period,seed)
  period=max(0.25,tonumber(period) or 1.5)
  local u=(tonumber(t) or 0)/period+(tonumber(seed) or 0)
  local cycle=floor(u);local q=u-cycle
  -- Cycles still meet at exact zero-size, but callers receive the cycle index
  -- and use it to choose a new path. The enhanced water therefore never
  -- replays the identical short foam animation every 1-2 seconds.
  return q,foamEnvelope(q),cycle
end
C._trackPhase=trackPhase

-- Cross-section U/taper terms are authored constants. Cache them once instead
-- of re-running sin() and fractional pow for every foam ribbon every frame.
local FOAM_SECTION={}
for j=0,4 do local u=j/4;FOAM_SECTION[j]={u,(u*2-1),0.10+0.90*(sin(pi*u)^0.72)} end

local function foamRibbon(rows,n,b,Water,h,t,cx,cz,ax,az,half,halfWidth,strength,seed,yLift,detail,pass)
  -- Five cross-sections make a tapered, slightly crooked ribbon. Unlike a
  -- four-corner quad it has no rectangular silhouette at distance. Both length
  -- and width collapse smoothly with strength, so birth/death is continuous.
  strength=max(0,min(1,tonumber(strength) or 0));if strength<=0 then return n end
  local al=sqrt(ax*ax+az*az);if al<1e-6 then ax,az,al=1,0,1 end;ax,az=ax/al,az/al
  local bx,bz=-az,ax
  local vis=sqrt(strength);half=half*vis;halfWidth=halfWidth*strength
  -- Keep the exact five cross-sections and exact math, but carry previous
  -- points as scalars. 8.1.35 allocated ten short-lived Lua tables per ribbon
  -- per frame; on a rough ocean that created avoidable GC pressure/stutter.
  local plx,ply,plz,prx,pry,prz,prevU=nil,nil,nil,nil,nil,nil,nil
  for j=0,4 do
    local section=FOAM_SECTION[j];local u=section[1];local s=section[2]*half
    local taper=section[3]
    local crooked=(hash((seed or 0)+j*37,19+j*11)-0.5)*halfWidth*0.80
    local ccx=cx+ax*s+bx*crooked;local ccz=cz+az*s+bz*crooked
    local w=halfWidth*taper
    local lx,lz=ccx+bx*w,ccz+bz*w;local rx,rz=ccx-bx*w,ccz-bz*w
    local lift=(yLift or 0.09)+(0.025*sin((u+(seed or 0)*0.013)*TAU))
    local ly=waterYAtT(b,Water,h,t,lx,lz,detail,pass)+lift
    local ry=waterYAtT(b,Water,h,t,rx,rz,detail,pass)+lift
    if plx then
      n=foamPush(rows,n,plx,ply,plz,prevU,0,1)
      n=foamPush(rows,n,prx,pry,prz,prevU,1,1)
      n=foamPush(rows,n,rx,ry,rz,u,1,1)
      if C._sharedRows709 then
        rows[n+1],rows[n+2]=rows[n-2],rows[n];n=n+2
      else
        n=foamPush(rows,n,plx,ply,plz,prevU,0,1)
        n=foamPush(rows,n,rx,ry,rz,u,1,1)
      end
      n=foamPush(rows,n,lx,ly,lz,u,0,1)
    end
    plx,ply,plz,prx,pry,prz,prevU=lx,ly,lz,rx,ry,rz,u
  end
  return n
end
C._foamRibbonOracle=foamRibbon
C._waterYAtTOracle=waterYAtT

local function foamCurlLip(rows,n,b,Water,h,t,cx,cz,crossX,crossZ,travelX,travelZ,half,rise,reach,strength,detail,pass)
  -- A tapered three-stage folded lip attached to the SAME moving whitecap
  -- track. The old implementation could create a lip at an unrelated fixed
  -- sample on the next frame; this one cannot detach or teleport.
  strength=max(0,min(1,strength or 0));if strength<=0 then return n end
  local vis=sqrt(strength);half=half*vis;rise=rise*strength;reach=reach*vis
  local function pair(frac,height,width)
    local ccx=cx+travelX*reach*frac;local ccz=cz+travelZ*reach*frac
    local hw=half*width
    local lx,lz=ccx-crossX*hw,ccz-crossZ*hw;local rx,rz=ccx+crossX*hw,ccz+crossZ*hw
    return lx,waterYAtT(b,Water,h,t,lx,lz,detail,pass)+0.10+height,lz,rx,waterYAtT(b,Water,h,t,rx,rz,detail,pass)+0.10+height,rz
  end
  local l0x,l0y,l0z,r0x,r0y,r0z=pair(0,0,.70)
  local l1x,l1y,l1z,r1x,r1y,r1z=pair(.34,rise*.62,.96)
  local l2x,l2y,l2z,r2x,r2y,r2z=pair(.76,rise,.82)
  local l3x,l3y,l3z,r3x,r3y,r3z=pair(1.10,rise*.68,.48)
  n=foamQuadCoords(rows,n,l0x,l0y,l0z,r0x,r0y,r0z,r1x,r1y,r1z,l1x,l1y,l1z)
  n=foamQuadCoords(rows,n,l1x,l1y,l1z,r1x,r1y,r1z,r2x,r2y,r2z,l2x,l2y,l2z)
  n=foamQuadCoords(rows,n,l2x,l2y,l2z,r2x,r2y,r2z,r3x,r3y,r3z,l3x,l3y,l3z)
  return n
end

local function whitecapTrackAt(b,Water,t,c,rough,visibleOnly,pass)
  local travelX,travelZ,phaseSpeed
  if pass then travelX,travelZ,phaseSpeed=pass.tx,pass.tz,pass.speed
  else local dx,dz;dx,dz,travelX,travelZ,phaseSpeed=primaryDirection(Water) end
  local crossX,crossZ=-travelZ,travelX
  local gx,gz=tonumber(c.gx) or 0,tonumber(c.gz) or 0;local cellSize=tonumber(b and b.cellSize) or 16
  local seed=hash(gx*37+11,gz*53+17);local seed2=hash(gx*71+29,gz*31+43)
  local period=1.45+0.42*seed2
  local q,life,cycle=trackPhase(t,period,seed)
  if pass and visibleOnly and life<=.012 then return nil,nil,0 end
  local cycleA=hash(gx*97+cycle*131+17,gz*61+cycle*47+29)
  local cycleB=hash(gx*43+cycle*89+7,gz*101+cycle*53+11)
  -- Actual Voxel Realism dominant crest speed is ~5-6 px/s. Cap unknown-host
  -- values so one analytic lifetime cannot leave its owning 16px water cell.
  local speed=min(7.0,max(1.8,phaseSpeed))
  local travelSpan=min(cellSize*.66,speed*period)
  local crossOffset=(seed2-0.5)*min(3.2,cellSize*.20)+(cycleA-0.5)*min(2.2,cellSize*.14)
  local alongOffset=(q-0.5)*travelSpan+(cycleB-0.5)*min(1.2,cellSize*.075)
  local cx=gx*cellSize+cellSize*.5+crossX*crossOffset+travelX*alongOffset
  local cz=gz*cellSize+cellSize*.5+crossZ*crossOffset+travelZ*alongOffset
  local raw=waveRawAtT(Water,cx,cz,t,pass)
  -- The crest and curvature multipliers never exceed one. A dead track
  -- or a sample below crest threshold cannot add any triangles. The QA
  -- oracle still returns the exact curvature for these tracks.
  if visibleOnly and (life<=0.012 or raw<=0.80-0.14*rough) then return cx,cz,0 end
  local crestGate=0.80-0.14*rough;local pinchGate=0.014-0.007*rough
  local crest=smooth01((raw-crestGate)/max(0.045,1-crestGate))
  if pass and visibleOnly and life*crest<=.012 then return cx,cz,0 end
  local a=waveRawAtT(Water,cx+travelX*2,cz+travelZ*2,t,pass)
  local z=waveRawAtT(Water,cx-travelX*2,cz-travelZ*2,t,pass)
  local pinch=max(0,2*raw-a-z)
  local sharp=smooth01((pinch-pinchGate)/0.030)
  local strength=life*crest*(0.35+0.65*sharp)
  return cx,cz,strength,q,life,raw,pinch,seed,seed2,travelX,travelZ,crossX,crossZ,cycle
end

-- Small executable seam for the temporal-coherence regression test. It returns
-- numbers only and allocates nothing during the renderer's normal path.
C._whitecapTrackAt=whitecapTrackAt
C._foamEnvelope=foamEnvelope

-- Static foam eligibility is topology data, not frame-live animation. Compile
-- the superset once and retain deterministic ordering; live frames only apply
-- the existing wave/impact envelopes to candidates that could possibly appear.
-- On ordinary water, compact each list into contiguous records. Large
-- coastal entries previously allocated a separate hash table per candidate.
-- Retain the original shape for diagnostic clients and other renderers.
local function foamCandidatesForBody(b,e,CW,packed)
  local topology=CW and CW._topologyKey or nil
  local cells=b and b.cells or {};local edges=e and e.edges or nil
  local cache=b and b._foamCandidateCache
  local bodyId=tonumber(b and b.id) or 0;local rapid=max(0.35,min(1,tonumber(b and b.rapidness) or 0.6))
  local river=b.kind=="RIVER" or (tonumber(b.rapidness) or 0)>0.35
  if cache and cache.packed==packed and (not packed or cache.river==river)
      and cache.topology==topology and cache.signature==b.signature and cache.cells==cells
      and cache.count==#cells and cache.edges==edges and cache.bodyId==bodyId and cache.rapidness==rapid then return cache end
  local white,rapids,shores={},{},{}
  local nw,nr,ns=0,0,0
  for _,c in ipairs(cells) do
    local gx,gz=tonumber(c.gx) or 0,tonumber(c.gz) or 0
    local gate=hash(gx*13+5,gz*17+7)
    -- density tops out at 0.49 (rough=1), so every omitted cell is
    -- mathematically incapable of becoming a whitecap under existing equations.
    if gate<0.49 then
      if packed then white[nw+1],white[nw+2]=c,gate;nw=nw+2
      else white[#white+1]={cell=c,gate=gate} end
    end
    if river then
      local rapidGate=hash(gx*7+13,gz*11+29)
      if rapidGate<(0.34+0.42*rapid) then
        local seed,side=hash(gx*41+3,gz*67+19),hash(gx*23+17,gz*47+5)
        if packed then
          rapids[nr+1],rapids[nr+2],rapids[nr+3],rapids[nr+4]=gx,gz,seed,side;nr=nr+4
        else rapids[#rapids+1]={cell=c,gx=gx,gz=gz,seed=seed,sideSeed=side} end
      end
    end
  end
  for ei,edge in ipairs(edges or {}) do
    for seg=0,1 do
      local static=hash(ei*3+seg*17,bodyId*23+11)
      -- Actual chance is bounded by 0.38 for all wave states/impact angles.
      if static<0.38 then
        local period=1.65+0.85*hash(ei*13+seg*31,bodyId*7+5)
        if packed then
          shores[ns+1],shores[ns+2],shores[ns+3],shores[ns+4],shores[ns+5]=edge,ei,seg,static,period;ns=ns+5
        else shores[#shores+1]={edge=edge,ei=ei,seg=seg,static=static,period=period} end
      end
    end
  end
  cache={packed=packed,river=packed and river,topology=topology,signature=b.signature,cells=cells,count=#cells,edges=edges,bodyId=bodyId,rapidness=rapid,white=white,rapids=rapids,shores=shores}
  b._foamCandidateCache=cache
  return cache
end
C._foamCandidatesForBody=foamCandidatesForBody

-- Only reject a complete ribbon, lip or spray when its entire world box
-- misses one homogeneous side plane. No perspective divide or near-plane
-- approximation. Keep extra margin for raster edges and float conversion.
local function foamView708(V3,t,h)
  local m,k,x,z=V3.vp,V3.curveK,V3.curveX,V3.curveZ
  if type(m)~="table" or type(k)~="number" or not (k>=0 and k<=1) then return end
  if k>0 and (type(x)~="number" or type(z)~="number" or not (abs(x)<1e7 and abs(z)<1e7)) then return end
  local q=C._foamPlanes708 or {}
  for i=1,16 do
    local v=m[i]
    if type(v)~="number" or not (abs(v)<1e8) then return end
    q[i]=v
  end
  if abs(m[13])+abs(m[14])+abs(m[15])+abs(m[16])<1e-9 then return end
  q.k,q.x,q.z,q.t,q.h=k,x,z,t,h
  for i=1,4 do
    local a=i<=2 and 1 or 5
    local sign=i%2==0 and 1 or -1
    local p=17+4*(i-1)
    for j=0,3 do q[p+j]=1.06*m[13+j]+sign*m[a+j] end
    -- Longest rapid is 5.6 plus <1.4 of width and jitter. Folded
    -- crests, including the curl reach, and shoreline spray fit too.
    q[p+3]=q[p+3]+9*(abs(q[p])+abs(q[p+2]))+.005
  end
  C._foamPlanes708=q
  return q
end

local function hiddenFoam708(q,x,z,y,h)
  -- Height uses a clamped sample and at most 1.18 times body relief.
  -- Three extra units cover spray, crest lift and curl. The public
  -- shader can lower a vertex by k times its squared focus distance.
  local ext=.60*h+3
  local low,high=y-ext,y+ext
  if q.k>0 then
    local dx,dz=abs(x-q.x)+9,abs(z-q.z)+9
    low=low-q.k*(dx*dx+dz*dz)
  end
  for i=17,29,4 do
    local b=q[i+1]
    if q[i]*x+b*(b>0 and high or low)+q[i+2]*z+q[i+3]<0 then return true end
  end
  return false
end

local function buildFoamRows(CW,Water,V3,t,h,entries,heights)
  C._foamView708=nil
  C._foamSkipped708,C._mistSkipped708=0,0
  -- Leave no aliases in the independent-row compatibility path.
  local packed=C._ordinary705 or nil
  if C._sharedRows709 and not packed then C._foamRows,C._mistRows={},{} end
  C._sharedRows709=packed
  local rows=C._foamRows;local n=0;local cap=18000
  local mistRows=C._mistRows;local mn=0;local mistCap=3600
  C._whitecapQuads,C._curlQuads,C._rapidQuads,C._shoreFoamQuads,C._shoreMistQuads=0,0,0,0,0
  local _,_,travelX,travelZ,speed=primaryDirection(Water)
  -- Reuse the entries from this prepare only. A replaced host callback
  -- must retain per-sample error protection and live input reads.
  local pass
  if entries and C._usingPhysicalSurface and C._CW==CW and CW.isNativeFetch707
      and CW.isNativeFetch707() and Water.WAVE_TRAINS and Water.WAVE_TRAINS[1] then
    pass={fetch=CW.openWaterFactorAt,kernel=waveKernel(Water),tx=travelX,tz=travelZ,speed=speed}
  end
  local view=pass and C._ordinary705 and foamView708(V3,t,h)
  -- Decrease the remaining logical budget even for culled effects. The
  -- admission order at the cap must be independent of camera direction.
  local waveState=max(0,tonumber(C._liquidWave) or 0)
  local waterDetail=max(.25,min(1,settingScalar("waterWeatherDetailScale",.80)))
  -- Resolve once for this synchronous pass. Keep the per-point shoreline
  -- fetch live, and retain the separate 0.25 floor for spray intensity.
  local detail=max(.35,waterDetail)
  local windNow=0
  local WC=req("WorldClimate");if WC and type(WC.peek)=="function" then local ok,q=hostTry(WC.peek);if ok and q then windNow=max(0,min(1,tonumber(q.wind) or 0)) end end
  for _,b in ipairs(renderBodies(CW)) do
    if n>=cap-120 then break end
    local ice=max(0,min(1,tonumber(b.ice) or 0));local motion=motionFactorForBody(b)
    if (waveState>.18 or b.kind=="RIVER" or (tonumber(b.rapidness) or 0)>.35)
        and not b.loadBearing and not b.presentationFrozen and ice<=ICE_MOTION_EPS and motion>0 and b.cells and #b.cells>0 then
      local bodyH=(heights and heights[b]) or (C._usingPhysicalSurface and physicalWaveHeightForBody(b) or h)
      local surfaceEntry=(entries and entries[b]) or surfaceEntryForBody(b,V3)
      if pass then
        pass.datum=-2+effectiveTide(b)
        pass.base,pass.gain=fetchScale707(b.waveKind or b.kind)
      end
      local foamCache=foamCandidatesForBody(b,surfaceEntry,CW,packed)

      -- Persistent open-water whitecaps. Candidate identity is static; its
      -- position is an analytic crest-following track. Roughness controls how
      -- many tracks are admitted, while crest height/curvature continuously
      -- scale each ribbon rather than switching a square on/off.
      if waveState>0.24 and bodyH>0.8 then
        local rough=min(1,waveState);local density=0.11+0.38*rough
        local white=foamCache.white
        for i=1,#white,packed and 2 or 1 do
          if n>=cap-180 then break end
          local candidate=white[i]
          if (packed and white[i+1] or candidate.gate)<density then
            local c=packed and candidate or candidate.cell
            local x,z,strength,q,life,raw,pinch,seed,seed2,tx,tz,cxv,czv=whitecapTrackAt(b,Water,t,c,rough,true,pass)
            if strength>0.012 then
              local half=(1.65+1.45*rough)*(0.82+0.28*seed2)
              local deep=0.34+0.34*rough
              local hidden=view and hiddenFoam708(view,x,z,pass.datum,bodyH)
              if hidden then cap=cap-24
              else n=foamRibbon(rows,n,b,Water,bodyH,t,x,z,cxv,czv,half,deep,strength,floor(seed*100000),0.09,detail,pass) end
              C._whitecapQuads=C._whitecapQuads+1

              local crestGate=0.80-0.14*rough
              local pinchGate=0.014-0.007*rough
              local curlStrength=strength*smooth01((raw-(crestGate+0.055))/0.11)*smooth01((pinch-(pinchGate+0.002))/0.024)
              if waveState>0.44 and seed2>0.36 and curlStrength>0.035 and n<cap-72 then
                local rise=0.56+1.00*rough;local reach=0.74+1.02*rough
                if hidden then cap=cap-18
                else n=foamCurlLip(rows,n,b,Water,bodyH,t,x,z,cxv,czv,tx,tz,half*.88,rise,reach,curlStrength,detail,pass) end
                C._curlQuads=C._curlQuads+1
              end
            end
          end
        end
      end

      -- River whitewater is now a moving tapered streak, not a stationary
      -- rectangle. Each streak advects downstream, shrinks to zero, then
      -- restarts invisibly; no cycle boundary can visibly teleport it.
      if (b.kind=="RIVER" or (tonumber(b.rapidness) or 0)>0.35) and n<cap-120 then
        local fx,fz=tonumber(b.flowX) or 0,tonumber(b.flowZ) or 0;local fl=sqrt(fx*fx+fz*fz)
        if fl<0.5 then fx,fz=travelX,travelZ else fx,fz=fx/fl,fz/fl end
        local sx,sz=-fz,fx;local rapid=max(0.35,min(1,tonumber(b.rapidness) or 0.6))
        local rapids=foamCache.rapids
        local cellSize=tonumber(b.cellSize) or 16
        for i=1,#rapids,packed and 4 or 1 do
          if n>=cap-48 then break end
          local gx,gz,seed,sideSeed
          if packed then gx,gz,seed,sideSeed=rapids[i],rapids[i+1],rapids[i+2],rapids[i+3]
          else
            local candidate=rapids[i]
            gx,gz,seed,sideSeed=candidate.gx,candidate.gz,candidate.seed,candidate.sideSeed
          end
          local period=1.10+0.48*seed
          local q,life,cycle=trackPhase(t,period,seed)
          local cycleA=hash(gx*79+cycle*103+17,gz*37+cycle*61+5)
          local cycleB=hash(gx*29+cycle*71+13,gz*83+cycle*43+19)
          local along=(q-0.5)*(5.0+3.0*rapid)+(cycleA-0.5)*0.9
          local side=(sideSeed-0.5)*2.6+(cycleB-0.5)*1.1
          local x,z=gx*cellSize+cellSize*.5+fx*along+sx*side,gz*cellSize+cellSize*.5+fz*along+sz*side
          -- The pulse is bounded by [.62*life, life]. A hidden streak
          -- above the lower threshold consumes the same budget whatever
          -- its height. Sample borderline tracks to preserve admission.
          local hidden=view and hiddenFoam708(view,x,z,pass.datum,bodyH)
          local pulse
          if view and life<=.012 then pulse=0
          elseif hidden and life*.62>.012 then pulse=life
          else pulse=life*(0.62+0.38*smooth01((waveRawAtT(Water,x,z,t,pass)-0.38)/0.44)) end
          if pulse>0.012 then
            local len=2.5+3.1*rapid;local wid=0.36+0.62*rapid
            if hidden then cap=cap-24
            else n=foamRibbon(rows,n,b,Water,bodyH,t,x,z,fx,fz,len,wid,pulse,floor(seed*100000)+71,0.10,detail,pass) end
            C._rapidQuads=C._rapidQuads+1
          end
        end
      end

      -- Shore break follows stable coastline segments. Static edge admission
      -- replaces the old half-second-bucket random re-roll that literally moved foam
      -- to a different segment every two seconds. Each admitted breaker pulses
      -- smoothly and slides slightly along its own edge.
      local e=surfaceEntry
      if e and e.edges and waveState>0.18 and n<cap-120 then
        local shores=foamCache.shores
        for i=1,#shores,packed and 5 or 1 do
          if n>=cap-48 then break end
          local edge,ei,seg,static,period
          if packed then edge,ei,seg,static,period=shores[i],shores[i+1],shores[i+2],shores[i+3],shores[i+4]
          else
            local candidate=shores[i]
            edge,ei,seg,static,period=candidate.edge,candidate.ei,candidate.seg,candidate.static,candidate.period
          end
          local x0,z0,x1,z1,nx,nz=edge[1],edge[2],edge[3],edge[4],edge[5],edge[6]
          local ex,ez=x1-x0,z1-z0;local el=sqrt(ex*ex+ez*ez);if el>0 then ex,ez=ex/el,ez/el end
          local impact=max(0,-(travelX*nx+travelZ*nz));local chance=0.08+0.30*min(1,waveState)*(0.30+0.70*impact)
          if static<chance then
            local q,life,cycle=trackPhase(t,period,static)
            if life>0.012 then
              local cycleShift=(hash(ei*97+cycle*73+seg*17,(tonumber(b.id) or 0)*31+cycle*41)-0.5)*1.1
              local mid=4+seg*8+(q-0.5)*1.8+cycleShift;local cx=x0+ex*mid;local cz=z0+ez*mid
              local half=2.5+1.1*impact;local inward=0.48+0.72*impact
              -- Long axis follows the coast; ribbon thickness points inward.
              local hidden=view and hiddenFoam708(view,cx,cz,pass.datum,bodyH)
              if hidden then cap=cap-24
              else n=foamRibbon(rows,n,b,Water,bodyH,t,cx+nx*inward*.55,cz+nz*inward*.55,ex,ez,half,inward*.55,life,floor(static*100000)+ei,0.075,detail,pass) end
              C._shoreFoamQuads=C._shoreFoamQuads+1
              -- Spray/mist only appears on energetic lake/sea breakers. It
              -- grows/shrinks with the same persistent breaker lifetime and
              -- requires wind, so it never becomes a constant shoreline fog.
              if mn<=mistCap-12 and (b.kind=="SEA" or b.kind=="LAKE") and waveState>.36 and windNow>.15 then
                local mistStrength=life*min(1,(waveState-.28)*1.45)*min(1,.30+windNow*.85)*(0.45+0.55*impact)*waterDetail
                if mistStrength>.035 and hash(ei*61+seg*19,(tonumber(b.id) or 0)*43+7)<(.20+.34*mistStrength) then
                  if hidden then mistCap=mistCap-6
                  else
                    local mh=(.48+1.18*mistStrength);local mw=half*(.55+.48*mistStrength)
                    local my=waterYAtT(b,Water,bodyH,t,cx,cz,detail,pass)+.10
                    local ox,oz=nx*(.10+.32*mistStrength),nz*(.10+.32*mistStrength)
                    local ax,az=cx-ex*mw+ox,cz-ez*mw+oz;local bx,bz=cx+ex*mw+ox,cz+ez*mw+oz
                    mn=foamQuadCoords(mistRows,mn,ax,my,az,bx,my,bz,bx,my+mh,bz,ax,my+mh,az)
                  end
                  C._shoreMistQuads=C._shoreMistQuads+1
                end
              end
            end
          end
        end
      end
    end
  end
  C._foamSkipped708,C._mistSkipped708=18000-cap,3600-mistCap
  if cap<18000 or mistCap<3600 then C._foamView708=view end
  -- Native mesh uploads have an explicit live range. Keep the small
  -- high-water row buffer during turns, and release it on invalidation.
  if not (view and type(C.foamMesh)=="userdata") then
    for i=#rows,n+1,-1 do rows[i]=nil end
  end
  if n>0 then
    local mesh=ensureFoamMesh(V3,18000);local tex=mesh and imageFrom("foam")
    if not (mesh and tex and mesh.setVertices) then
      C._foamCount=0;C._mistCount=0;C._whitecapQuads,C._curlQuads,C._rapidQuads,C._shoreFoamQuads,C._shoreMistQuads=0,0,0,0,0;return
    end
    local ok=false;local stream=C._foamStream
    if stream and stream.meshObject and stream:meshObject()==mesh then
      local uploaded,mode=stream:upload(rows,n)
      if uploaded then mesh=uploaded;C.foamMesh=uploaded;C._foamUploadMode=mode;ok=true end
    end
    if not ok then
      ok=submitted678(mesh.setVertices,mesh,rows,1,n);C._foamUploadMode="table"
      if ok and mesh.setDrawRange then ok=submitted678(mesh.setDrawRange,mesh,1,n) end
    end
    if ok then C._foamCount=n;C._foamTexture=tex
    else
      C._foamCount,C._foamTexture=0,nil
      C._whitecapQuads,C._curlQuads,C._rapidQuads,C._shoreFoamQuads=0,0,0,0
    end
  else C._foamCount=0 end
  for i=#mistRows,mn+1,-1 do mistRows[i]=nil end
  -- Wait for an actual breaker before allocating the spray mesh and texture.
  -- Keep mesh ownership between bursts, but never replay a stale draw range.
  C._mistCount,C._mistTexture=0,nil
  if mn>0 then
    local mistMesh=ensureMistMesh(V3,3600)
    local mistTex=mistMesh and imageFrom("mist")
    if mistTex and mistMesh.setVertices then
      local ok=submitted678(mistMesh.setVertices,mistMesh,mistRows,1,mn)
      if ok and mistMesh.setDrawRange then ok=submitted678(mistMesh.setDrawRange,mistMesh,1,mn) end
      if ok then C._mistCount,C._mistTexture=mn,mistTex end
    end
    if C._mistCount==0 then C._shoreMistQuads=0 end
  end
end

function C.physicalSurfaceStats()
  local bodies,verts,indices=0,0,0
  for _,e in pairs(C._surfaceEntries) do bodies=bodies+1;verts=verts+(e.vertexCount or 0);indices=indices+(e.indexCount or 0) end
  return {active=C._usingPhysicalSurface==true,bodies=bodies,vertices=verts,indices=indices,foamVertices=C._foamCount or 0,waveHeight=C.currentWaveHeight or 0,
    whitecaps=C._whitecapQuads or 0,curls=C._curlQuads or 0,rapids=C._rapidQuads or 0,shoreFoam=C._shoreFoamQuads or 0,shoreMist=C._shoreMistQuads or 0,mistVertices=C._mistCount or 0,iceMeltRows=#(C._iceMeltDraws or {})}
end
function C.playerBob(state,motionScale)
  if C._enabled==false then C._bobValue=0;C._bobLast=nil;return 0 end
  -- OFF is immediate, with no lingering interpolation or camera lift.
  -- Invalid/older callers keep the original full-wave behavior.
  local scale=tonumber(motionScale)
  if scale==nil then scale=1 end
  scale=max(0,min(1,scale))
  if scale==0 then C._bobValue=0;C._bobLast=nil;return 0 end
  local p=state and state.player
  -- Gen1 player carries surfing; Gen2 stores the native surf / surf_pika
  -- mode on the world. Both must use the same sampled wave and smoothing.
  local nativeSurf=state and (state.playerState=="surf" or state.playerState=="surf_pika")
  if not (p and (p.surfing or nativeSurf)) then
    C._bobValue=0;C._bobLast=nil;return 0
  end
  local x=tonumber(p.px or p.x);local z=tonumber(p.py or p.y or p.z)
  if not (x and z) then return 0 end
  x,z=x+8,z+8
  -- Ride the actual rendered crest. The cap is below the roughest 8.5px
  -- peak-to-trough sea so first-person heave is readable without being violent.
  local target=max(-4.0,min(4.0,C.waveDisplacementAt(x,z,true)*0.90))*scale
  local now=love and love.timer and love.timer.getTime and love.timer.getTime() or nil
  if not now then C._bobValue=target;return target end
  if C._bobLast==nil then C._bobLast=now;C._bobValue=target;return target end
  local dt=max(0,min(0.12,now-C._bobLast));C._bobLast=now
  local a=1-exp(-dt*8.5);C._bobValue=C._bobValue+(target-C._bobValue)*a
  return C._bobValue
end

-- Returns (replacementLiquidDraws, owns). owns=true with an empty list means
-- all visible water is frozen and the caller must NOT resurrect host tile water.
local function trimDraws(list,n)
  for i=#list,n+1,-1 do list[i]=nil end
end
local function drawRow(list,n,mesh,texture,model,body,stage)
  n=n+1
  local r=list[n]
  if not r then r={};list[n]=r end
  r[1],r[2],r[3],r[4],r[5]=mesh,texture,model,body,stage
  return n,r
end
local function reflectiveTranslation(row,Mat4,y,reuse)
  local m=row and row[3]
  -- Voxel Realism's Water.draw sends the matrix uniform on every draw, so a
  -- stable row-major table can safely be updated in place. Restrict this
  -- zero-GC fast path to the structured host whose relief contract we proved;
  -- unknown Mat4/userdata hosts continue through their own translate().
  if reuse and type(m)=="table" and #m>=16 then
    m[8]=y
    return m
  end
  return Mat4.translate(0,y,0)
end
function C.prepare(original)
  if C._enabled==false then return nil,false end
  -- Stable private-module handles retain 8.1.32's zero-GC hot-path win.
  local CW=C._CW or req("ConnectedWater");local bodies=renderBodies(CW)
  if not (CW and CW.observed and (#bodies>0 or CW.outerSea)) then return nil,false end
  local V3=C._V3 or req("Voxel3D");local Mat4=C._Mat4 or req("Mat4");if not (V3 and Mat4) then return nil,false end
  local waterTex=imageFrom("water") or (original and original[1] and original[1][2])
  if not waterTex then return nil,false end
  -- Liquid scenes need no solid-ice noise generation or upload. Resolve on
  -- first use in this pass so a later quality change still refreshes the key.
  local iceTex
  local function solidIceTexture()
    if not iceTex then iceTex=imageFrom("ice") or waterTex end
    return iceTex
  end
  local Water=C._Water or req("Water");if Water then applyWaterDynamics(Water,CW) end
  C._CW,C._V3,C._Mat4,C._Water=CW,V3,Mat4,Water
  local waveH=tonumber(C.currentWaveHeight) or 0;local waveT=waveTimeValue(Water)

  -- One coherent mode per frame. Authored/finite void water and the 8.1.38
  -- outer sea all use the same wave clock. If true physical geometry cannot be
  -- maintained, ordinary bodies retain the proven reflective-relief fallback;
  -- the far sea stays a coarse flat reflective mesh rather than inventing
  -- gameplay water or exposing the host cyan underlay as a second material.
  local physical=C._centeredRelief and Water and love and love.graphics and love.graphics.newMesh and true or false
  local physicalEntries,physicalHeights={},{}
  local hSum,hArea=0,0
  -- Build the outer geometry first so each inner perimeter uses the ACTUAL
  -- outer stations, including connected-map additions, on its first frame.
  local outerEntry,outerH=nil,0
  if CW.outerSea then
    outerEntry=outerSeaEntry(CW.outerSea,V3)
    if not outerEntry then return nil,false end
    outerH=physicalWaveHeightForBody(CW.outerSea)
  end
  if physical then
    for _,b in ipairs(bodies) do
      if not b.loadBearing then
        local bh=physicalWaveHeightForBody(b);local e=surfaceEntryForBody(b,V3)
        if not (e and updatePhysicalSurface(e,Water,bh,waveT,b,outerEntry,CW.outerSea,outerH)) then physical=false;break end
        physicalEntries[b],physicalHeights[b]=e,bh
        hSum=hSum+bh*(tonumber(b.area) or 1);hArea=hArea+(tonumber(b.area) or 1)
      end
    end
  end
  if outerEntry and Water then
    if physical then
      if not updateOuterSea(outerEntry,Water,outerH,waveT) then return nil,false end
    else
      -- Restore a previously displaced hot-reload mesh for host-relief mode.
      updateOuterSea(outerEntry,Water,0,waveT)
    end
  end

  C._usingPhysicalSurface=physical
  if physical and hArea>0 then C.currentWaveHeight=hSum/hArea;waveH=C.currentWaveHeight end
  if Water and C._centeredRelief then
    -- Some hosts bake relief height into their shader. Others send it
    -- as a uniform but still bake the train vectors into the normals.
    -- Preserve ownership invalidation on fallback and recovery so native
    -- relief cannot stack with our displaced mesh.
    local reliefMode=physical and "weather-fx" or "host"
    local changed=C._hostReliefMode~=reliefMode
    C._hostReliefMode=reliefMode
    Water.WAVE_HEIGHT=physical and 0 or waveH
    if changed and type(Water.invalidate)=="function" then hostTry(Water.invalidate) end
  end

  local liquid,outer,void,ice,skin,melt,shore,pond,beds=C._liquidDraws,C._outerDraws,C._voidDraws,C._iceDraws,C._skinDraws,C._iceMeltDraws,C._shoreDraws,C._pondDraws,C._pondBedDraws
  local outerIce=C._outerIceDraws
  local banks=C._shoreBodies678 or {};C._shoreBodies678=banks
  local nl,no,nv,ni,ns,nm,nsh,np,nbed=0,0,0,0,0,0,0,0,0
  -- Shared once per frame: do not query celestial/settings separately for every
  -- lake cell/body. These values only control optical meltwater presentation.
  local meltSun,iceDetailScale
  local function addMelt(body,mesh,dy,authorityBody)
    if iceDetailScale==nil then
      meltSun=iceMeltSunlight()
      iceDetailScale=max(0,min(1,settingScalar("iceSurfaceDetailScale",.75)))
    end
    local owner=authorityBody or body
    local amount=iceSurfaceMeltFactor(owner,meltSun,iceDetailScale)
    if amount<=.025 or not mesh then return end
    local stage=max(1,min(ICE_MELT_STAGES,floor(amount*ICE_MELT_STAGES+.5)))
    local tex=iceMeltTextureForStage(stage)
    if tex then nm=drawRow(melt,nm,mesh,tex,Mat4.translate(0,tonumber(dy) or .068,0),body,stage) end
  end
  local pondCapable=Water and type(Water.begin)=="function" and type(Water.draw)=="function" and type(Water.finish)=="function"
    and type(V3.endWater)=="function" and love and love.graphics and type(love.graphics.setColor)=="function"
  -- Synthetic/older callers retain their small-school contract; only
  -- populations authored at MAP ENTRY receive the expanded live budget.
  local activeFishBudget=(CW and CW._fishPopulationMap) and MAX_POND_FISH or 24
  local fishBudget=activeFishBudget
  local edgeFishRows=C._edgeFishDraws or {};C._edgeFishDraws=edgeFishRows;trimDraws(edgeFishRows,0)
  -- Reserve up to six collision-safe fish in the closest camera-visible
  -- *real* connected water body BEFORE the shared 24-fish pond budget.
  -- Original implementation only admitted synthetic edge/apron water, even
  -- while the player stood over thousands of valid cartridge SEA cells.
  -- The view is read only to choose a one-time world-space spawn; swimming
  -- positions are persistent and NEVER attached to subsequent camera turns.
  local edgeReserve=0
  C._edgeSpawnBody,C._edgeSpawnCandidates,C._edgeSpawnVisibleCandidates=nil,nil,nil
  if pondCapable then
    local nearestScore,nearestKey=math.huge,nil
    for _,body in ipairs(bodies) do
      if isOpenFishWaterBody(body) then
        local nearby=openWaterFishCandidates(body,CW)
        if #nearby>0 then
          local front=(body.fishPopulation and {}) or projectedWaterCandidates(nearby,V3)
          local spawn=body.fishPopulation and nearby or (#front>0 and front or nearby)
          local score=spawn[1].dist2 + ((body.fishPopulation or #front>0) and 0 or 210*210)
              + (body.hostWater and 256 or 0)
          local stableKey=tostring(body.signature or body.id or "")
          if score<nearestScore or (score==nearestScore and (not nearestKey or stableKey<nearestKey)) then
            nearestScore,nearestKey=score,stableKey
            C._edgeSpawnBody,C._edgeSpawnCandidates=body,nearby
            C._edgeSpawnVisibleCandidates=#front>0 and front or nil
            edgeReserve=min(body.fishPopulation and MAX_EDGE_FISH or 6,#spawn)
          end
        end
      end
    end
  end

  -- The complete VOID ocean is drawn first and occupies no gameplay cells. Its
  -- large mesh has a root-apron hole plus exact loaded-map holes, so it cannot
  -- double-paint the finite 96px replacement or authored terrain/water.
  if outerEntry then
    -- When the apron freezes, the far sea must leave the liquid pass too.
    -- The very same geometry moves into the ice pass, maintaining both the
    -- 96px seam and host-undelay replacement without a second water material.
    if CW.outerSea.presentationFrozen then
      ni=drawRow(ice,ni,outerEntry.iceMesh,solidIceTexture(),nil,CW.outerSea)
      addMelt(CW.outerSea,outerEntry.iceMesh,.068,CW.outerSea)
      local r=outerIce[1] or {};outerIce[1]=r
      for j=1,7 do r[j]=ice[ni][j] end
      for i=#outerIce,2,-1 do outerIce[i]=nil end
    else
      for i=#outerIce,1,-1 do outerIce[i]=nil end
      local y=effectiveTide(CW.outerSea)
      no=drawRow(outer,no,outerEntry.mesh,waterTex,Mat4.translate(0,y,0),CW.outerSea)
      -- Early ice is present both on finite void water and the 32K horizon.
      local f=max(0,min(.899,tonumber(CW.outerSea.ice) or 0))
      if f>.035 then
        local stage=iceStageForBand(f,3)
        local st=stage and iceTextureForStage(stage)
        if stage and st then ns=drawRow(skin,ns,outerEntry.mesh,st,Mat4.translate(0,.045,0),CW.outerSea,stage) end
      end
    end
  else
    for i=#outerIce,1,-1 do outerIce[i]=nil end
  end

  for _,b in ipairs(bodies) do
    if b.loadBearing or (b.visualOnly and b.presentationFrozen) then
      local iceMesh=meshForBody(b,V3,192,"iceBlock");if not iceMesh then return nil,false end
      ni=drawRow(ice,ni,iceMesh,solidIceTexture(),nil,b)
      -- Meltwater puddles can form on a still-solid sheet. Use a top-only mesh
      -- so the water film never paints the vertical ice perimeter.
      local meltMesh=meshForBody(b,V3,192,"iceMelt")
      addMelt(b,meltMesh,.070,b)
    else
      local liquidMesh=(physical and physicalEntries[b] and physicalEntries[b].mesh) or meshForBody(b,V3,32,"water")
      if not liquidMesh then return nil,false end
      local bodyWaveH=(physical and physicalHeights[b]) or waveH
      local centreDrop=C._centeredRelief and bodyWaveH*0.5 or 0
      local y=effectiveTide(b)-centreDrop

      if pondCapable and isLivingPond(b) then
        -- Ponds deliberately skip the host's opaque curved-water prepass. They
        -- are drawn later through the same reflective Water shader with alpha,
        -- after their shallow bed and fish have entered the real scene depth.
        local row;np,row=drawRow(pond,np,liquidMesh,waterTex,Mat4.translate(0,y,0),b)
        row[6]=pondAlpha(b)
        local fc=min(max(0,fishBudget-edgeReserve),pondFishCount(b),b.fishPopulation and #b.fishPopulation or MAX_POND_FISH)
        row[7]=fc;fishBudget=fishBudget-fc
        local bm=meshForPondBed(b,V3);local bt=imageFrom("pondBed")
        if not (bm and bt) then return nil,false end
        nbed=drawRow(beds,nbed,bm,bt,nil,b)
      else
        local nextIndex=nl+1;local existing=liquid[nextIndex]
        local model=reflectiveTranslation(existing,Mat4,y,C._centeredRelief)
        local row
        nl,row=drawRow(liquid,nl,liquidMesh,waterTex,model,b)
        -- Keep a non-owning view of just synthetic VOID water. This lets the
        -- shared bridge draw Weather FX void water even on a voxel host that
        -- does not expose VoxelScene.drawWater, without redrawing authored
        -- lakes/rivers or creating gameplay authority outside the map.
        if b.visualOnly and b.voidWater then
          nv=nv+1;local vr=void[nv] or {};void[nv]=vr
          for j=1,7 do vr[j]=row[j] end
        end
        -- Natural SEA/LAKE/RIVER water and finite void both take this same
        -- existing reflective row, not a second overlay or a camera sprite.
        if pondCapable and not b.outerSea and b==C._edgeSpawnBody then
          local fc=min(fishBudget,edgeReserve)
          if fc>0 then
            local er=edgeFishRows[1] or {};edgeFishRows[1]=er
            for j=1,6 do er[j]=row[j] end
            er[7]=fc;fishBudget=fishBudget-fc
          end
        end
      end

      -- The reflective host surface remains continuous below, but exactly the
      -- still-load-bearing authored cells form separate depth-tested floating
      -- ice slabs; already-open cells expose liquid navigation channels.
      if not b.visualOnly and b.iceCells and #b.iceCells>0 and #b.iceCells<#(b.cells or {}) then
        local fragment=b._fragmentDesc
        if not fragment or fragment._generation~=b._iceEpoch then
          fragment={signature=b.signature..'|thawFragment|'..tostring(b._iceEpoch or 0),
            cells=b.iceCells,rects=nil,cellSize=16,_thawFragmentParent=b,
            ice=b.ice,loadBearing=true,kind=b.kind,_generation=b._iceEpoch}
          local set,used={},{}
          for _,c in ipairs(b.iceCells) do set[tostring(c.gx)..':'..tostring(c.gz)]=true end
          local rects={}
          for _,c in ipairs(b.iceCells) do
            local x,z=c.gx,c.gz;local k=tostring(x)..':'..tostring(z)
            if not used[k] then
              local ex=x
              while set[tostring(ex+1)..':'..tostring(z)] and not used[tostring(ex+1)..':'..tostring(z)] do ex=ex+1 end
              local ez=z
              while true do
                local nz=ez+1;local ok=true
                for xx=x,ex do local kk=tostring(xx)..':'..tostring(nz);if not set[kk] or used[kk] then ok=false;break end end
                if not ok then break end
                ez=nz
              end
              for zz=z,ez do for xx=x,ex do used[tostring(xx)..':'..tostring(zz)]=true end end
              rects[#rects+1]={x0=x*16,z0=z*16,x1=(ex+1)*16,z1=(ez+1)*16}
            end
          end
          fragment.rects=rects;b._fragmentDesc=fragment
        end
        local iceMesh=meshForBody(fragment,V3,192,'iceBlock')
        if not iceMesh then return nil,false end
        ni=drawRow(ice,ni,iceMesh,solidIceTexture(),nil,fragment)
        local meltMesh=meshForBody(fragment,V3,192,'iceMeltFragment')
        addMelt(fragment,meltMesh,.070,b)
      end
      -- Once a cell drops below load-bearing it is already Surf-open, but it
      -- does not visually vanish in one frame. Keep a thin, increasingly broken
      -- skin for several local thaw stages. Water remains authoritative below
      -- it, so genuine Surf threads BETWEEN irregular surviving solid chunks.
      if not b.visualOnly and b.thawCells and #b.thawCells>0 then
        local epoch=b._thawVisualEpoch or 0
        local vf=b._thawVisualDesc
        if not vf or vf._generation~=epoch then
          local set,used={},{}
          for _,c in ipairs(b.thawCells) do set[tostring(c.gx)..':'..tostring(c.gz)]=true end
          local rects={}
          for _,c in ipairs(b.thawCells) do
            local x,z=c.gx,c.gz;local k=tostring(x)..':'..tostring(z)
            if not used[k] then
              local ex=x
              while set[tostring(ex+1)..':'..tostring(z)] and not used[tostring(ex+1)..':'..tostring(z)] do ex=ex+1 end
              local ez=z
              while true do
                local nz=ez+1;local ok=true
                for xx=x,ex do local kk=tostring(xx)..':'..tostring(nz);if not set[kk] or used[kk] then ok=false;break end end
                if not ok then break end
                ez=nz
              end
              for zz=z,ez do for xx=x,ex do used[tostring(xx)..':'..tostring(zz)]=true end end
              rects[#rects+1]={x0=x*16,z0=z*16,x1=(ex+1)*16,z1=(ez+1)*16}
            end
          end
          vf={signature=b.signature..'|thawSkin|'..tostring(epoch),cells=b.thawCells,rects=rects,cellSize=16,
            _thawSkinParent=b,ice=b.thawVisualIce or 0,kind=b.kind,_generation=epoch}
          b._thawVisualDesc=vf
        end
        local winterPartial=tostring(b.winterThawMode or '')=='partial'
        local localIce=max(0,min(1,(tonumber(b.thawVisualIce) or 0)/max(.001,tonumber(CW.LOAD_BEARING) or .90)))
        -- Surf-open broken ice is capped below full visual coverage so the
        -- navigable water cracks remain legible even early in breakup.
        local coverage=.08+.58*smooth01(localIce)
        local stage=max(1,min(ICE_SKIN_STAGES,floor(coverage*ICE_SKIN_STAGES+.5)))
        -- Winter partial thaw uses geometry, not a repeated square alpha tile,
        -- to hide the authoritative cell perimeter. Each real open cell keeps
        -- its exact collision state while a world-stable irregular ice rim
        -- leaves a rounded/jagged reflective-water pool visible in the centre.
        local skinMesh=winterPartial and meshForPartialThawRim(vf,V3,stage)
          or meshForBody(vf,V3,192,'thawSkin')
        local skinTex=winterPartial and solidIceTexture() or iceTextureForStage(stage)
        if skinMesh and skinTex then
          if winterPartial then
            -- Calm winter melt pools are holes within one continuous ice sheet.
            -- Draw the visual-only rim through the same solid-ice path, flush
            -- with the surviving thaw fragment. Alpha/bobbing here exposes the
            -- authoritative 16x16 cell as a square patch, which defeats the
            -- irregular pool silhouette even though collision is correct.
            ni=drawRow(ice,ni,skinMesh,skinTex,nil,vf,stage)
          else
            -- Non-winter/general breakup can keep detached skin animation.
            local sink=(1-localIce)*.055
            local animT=love and love.timer and love.timer.getTime and love.timer.getTime() or 0
            local bob=sin(animT*1.55+(epoch%17)*.37)*.010*(.25+.75*(1-localIce))
            ns=drawRow(skin,ns,skinMesh,skinTex,Mat4.translate(0,effectiveTide(b)+.055-sink+bob,0),vf,stage)
          end
        end
      end
      if C._centeredRelief and waveH>0.5 then nsh=nsh+1;banks[nsh]=b end
      local f=max(0,min(0.899,tonumber(b.ice) or 0))
      if f>0.035 and not ((tonumber(b.openWaterFraction) or 0)>0 and (tonumber(b.openWaterFraction) or 0)<1) then
        local growth=iceGrowthBands(b,V3)
        if growth then
          for band=1,3 do
            local stage=iceStageForBand(f,band)
            if stage and growth[band] then
              local skinTex=iceTextureForStage(stage)
              if skinTex then ns=drawRow(skin,ns,growth[band],skinTex,
                Mat4.translate(0,effectiveTide(b)+0.045,0),b,stage) end
            end
          end
        else
          -- Hosts without cartridge cell topology keep the original coherent
          -- rectangle renderer rather than inventing shoreline ownership.
          local stage=iceStageForBand(f,3)
          local skinTex=stage and iceTextureForStage(stage)
          local skinMesh=meshForBody(b,V3,192,'ice')
          if skinTex and skinMesh then ns=drawRow(skin,ns,skinMesh,skinTex,
            Mat4.translate(0,effectiveTide(b)+0.045,0),b,stage) end
        end
      end
    end
  end
  trimDraws(liquid,nl);trimDraws(outer,no);trimDraws(void,nv);trimDraws(ice,ni);trimDraws(skin,ns);trimDraws(melt,nm);trimDraws(pond,np);trimDraws(beds,nbed)
  C._pondBodyCount=np
  C._edgeFishCount=edgeFishRows[1] and (edgeFishRows[1][7] or 0) or 0
  if C._edgeFishCount==0 then C._edgeFishVisible=0 end
  C._pondFishCount=activeFishBudget-fishBudget-C._edgeFishCount
  C._foamView708=nil
  C._foamSkipped708,C._mistSkipped708=0,0
  if physical then buildFoamRows(CW,Water,V3,waveT,waveH,
    C._ordinary705 and physicalEntries,C._ordinary705 and physicalHeights)
  else
    C._foamCount,C._mistCount,C._mistTexture=0,0,nil
    C._whitecapQuads,C._curlQuads,C._rapidQuads,C._shoreFoamQuads,C._shoreMistQuads=0,0,0,0,0
  end
  -- Each observed-map topology produces a new set of physical shoreline
  -- meshes. They used to remain cached forever until mod unload; traversing
  -- many connected maps kept every obsolete GPU coastline resident. Retire
  -- only after a COMPLETE successful prepare, never mid-build/fail-open, and
  -- preserve the separately tracked world-space fish identities.
  if physical then
    local active={}
    for _,e in pairs(physicalEntries) do active[e]=true end
    for key,e in pairs(C._surfaceEntries) do
      if not active[e] then
        if e.mesh and e.mesh.release then hostTry(e.mesh.release,e.mesh) end
        C._surfaceEntries[key]=nil
      end
    end
  end
  trimSurfacePool710(physical and physicalEntries)
  trimDraws(banks,nsh)
  local seals=shoreline678(banks,V3,physical and physicalEntries)
  local draws=0
  if seals then
    for _,m in ipairs(seals.meshes) do draws=drawRow(shore,draws,m,waterTex,nil,nil) end
  end
  trimDraws(shore,draws)
  return liquid,true
end

local function ensureRippleMesh(V3,cap)
  local stream=dynamicStream("_rippleStream",V3,cap,256)
  if stream and stream.meshObject then local m=stream:meshObject();if m then C.rippleMesh=m;return m end end
  if C.rippleMesh then return C.rippleMesh end
  if not (love and love.graphics and love.graphics.newMesh and V3 and V3.FORMAT) then return nil end
  local ok,m=hostTry(love.graphics.newMesh,V3.FORMAT,cap,"triangles","stream")
  if ok then C.rippleMesh=m end;return C.rippleMesh
end
local function pushRow(rows,n,x,y,z,u,v)
  n=n+1;local r=rows[n];if not r then r={};rows[n]=r end
  r[1],r[2],r[3],r[4],r[5],r[6]=x,y,z,u,v,1
  return n
end
-- Unit-circle topology is invariant. The old path recomputed 48 sin/cos
-- calls per visible ripple every frame even though only center/radius change.
-- Precompute the exact same i/12*TAU samples once; emitted world vertices, UVs
-- and ordering remain bit-identical to the authored formula.
local RIPPLE_SEG=12
local RIPPLE_UNIT={}
for i=0,RIPPLE_SEG do local a=i/RIPPLE_SEG*TAU;RIPPLE_UNIT[i]={cos(a),sin(a)} end
function C._buildRippleRows(rings,keepRows)
  local rows=C._rippleRows;local n=0;local seg=RIPPLE_SEG
  for _,r in ipairs(rings or {}) do
    local b=r.body
    if b and not b.loadBearing then
      local t=min(1,(r.age or 0)/max(.001,r.life or 1));local rad=.42+t*(2.75+1.45*(r.strength or 0));local wid=.18+.14*(1-t)
      local y=(C.visualSurfaceYAt(r.x,r.z,true) or (-2+(tonumber(b.tide) or 0)))+0.055
      for i=0,seg-1 do
        local p0,p1=RIPPLE_UNIT[i],RIPPLE_UNIT[i+1]
        local c0,s0,c1,s1=p0[1],p0[2],p1[1],p1[2]
        local x0,z0=r.x+c0*rad,r.z+s0*rad;local x1,z1=r.x+c1*rad,r.z+s1*rad
        local q0x,q0z=r.x+c0*(rad+wid),r.z+s0*(rad+wid);local q1x,q1z=r.x+c1*(rad+wid),r.z+s1*(rad+wid)
        n=pushRow(rows,n,x0,y,z0,0,0);n=pushRow(rows,n,q0x,y,q0z,1,0);n=pushRow(rows,n,q1x,y,q1z,1,1)
        n=pushRow(rows,n,x0,y,z0,0,0);n=pushRow(rows,n,q1x,y,q1z,1,1);n=pushRow(rows,n,x1,y,z1,0,1)
      end
    end
  end
  -- The uploader consumes only the live prefix. A storm can lose and
  -- replace several rings per frame, each with 72 rows. Bound the spare
  -- rows to the rain budget and keep the public helper exact by default.
  local keep=keepRows and max(n,64*seg*6) or n
  for i=#rows,keep+1,-1 do rows[i]=nil end
  return rows,n
end

local function drawRipples(CW,V3)
  local rings=CW and CW.rippleState and CW.rippleState() or nil;if not rings or #rings==0 then return end
  local rows,n=C._buildRippleRows(rings,C._ordinary705)
  if n>0 then
    -- The simulation allows 64 simultaneous rings. The old 48-ring
    -- fallback silently refused the whole draw during heavy rain.
    local mesh=ensureRippleMesh(V3,64*RIPPLE_SEG*6);local tex=mesh and imageFrom("ripple");if not (mesh and tex) then return end
    local ok=false;local stream=C._rippleStream
    if stream and stream.meshObject and stream:meshObject()==mesh then
      local uploaded,mode=stream:upload(rows,n)
      if uploaded then mesh=uploaded;C.rippleMesh=uploaded;C._rippleUploadMode=mode;ok=true end
    end
    if not ok then
      ok=submitted678(mesh.setVertices,mesh,rows,1,n);C._rippleUploadMode="table"
      if ok and mesh.setDrawRange then ok=submitted678(mesh.setDrawRange,mesh,1,n) end
    end
    if ok then C._drawDetail682(mesh,tex,nil,V3) end
  end
end

function C.dynamicStreamStats()
  return {rippleMode=C._rippleUploadMode or "none",foamMode=C._foamUploadMode or "none",
    rippleBinary=C._rippleUploadMode=="binary",foamBinary=C._foamUploadMode=="binary"}
end

local function setDrawAlpha(a)
  if not (love and love.graphics and love.graphics.setColor) then return end
  love.graphics.setColor(1,1,1,max(0,min(1,tonumber(a) or 1)))
end
local function restoreDrawColor(old)
  if not (love and love.graphics and love.graphics.setColor) then return end
  if old then love.graphics.setColor(old[1],old[2],old[3],old[4]) else love.graphics.setColor(1,1,1,1) end
end
local function currentDrawColor()
  if love and love.graphics and love.graphics.getColor then local ok,r,g,b,a=hostTry(love.graphics.getColor);if ok then return {r,g,b,a} end end
end
-- 8.5.5 finite-edge optics, pass 1/2: WATER DEPTH IS NOT WATER COLOUR.
-- The supported host curves its water: it draws all water through V3.draw()
-- before the reflective shader, for nearest-water depth ordering. If that
-- prepass writes opaque COLOUR, any fish drawn underwater disappears forever.
-- Keep its depth writes and the host's ONE shared reflective water transaction,
-- but colour-mask only its water meshes in the prepass. Restore immediately
-- after every mesh, including errors; never mask the cast's player/cloud draw.
-- The selected finite edge fish water then receives the same host Water shader
-- with an alpha blend, like authored ponds, WITHOUT a separate material/pass.
-- Deliberately opt out if this host cannot preserve the colour mask: do not
-- risk blind water rendering or persistently hook third-party functions.
-- Downward-looking underwater visibility is an optical property of the SAME
-- reflective host water surface; it never spawns/repositions fish or replaces
-- water with a second, differently tinted material. The host publishes
-- `descent = sin(downward angle)` for original/35/third/FPV cameras.
-- Begin seeing into the water at 27 degrees below horizontal; make the
-- diagonal-down 35 degree view meaningfully transparent, and reach 77% scene
-- transmission by 58 degrees. The original reflective RGB/wave material is
-- preserved: reducing its alpha removes the green-looking opaque surface
-- rather than recolouring the fish or hiding the water from grazing views.
-- Keep a 23% surface contribution when looking straight down for ripples,
-- sky highlights and the perception of a water boundary.
local FISH_REVEAL_BEGIN=sin(27*pi/180)
local FISH_REVEAL_FULL=sin(58*pi/180)
local MAX_FISH_TRANSMISSION=0.77
local function fishViewTransmission(V3)
  local d=V3 and tonumber(V3.descent)
  -- Unknown/invalid camera look must NEVER make water accidentally clear.
  if not d or d~=d then return 0 end
  -- Profiled fish still look like indistinct dark patches at the ordinary
  -- 35-degree Surf pitch if only 17% of the authentic underwater scene shows.
  -- Lift *transmission*, not the fish towards the camera: a continuous,
  -- monotone curve with unchanged reflective onset (27 deg), ceiling (58 deg)
  -- and shared near/far material. The depth-tested real seabed must still be
  -- submitted this frame before this optical path can expose any sky/void.
  local gaze=smooth01((max(0,min(1,d))-FISH_REVEAL_BEGIN)/(FISH_REVEAL_FULL-FISH_REVEAL_BEGIN))
  return MAX_FISH_TRANSMISSION*gaze^.57
end
C._fishViewFactorForCamera=fishViewTransmission
function C.drawTransmissiveWater(drawFn,rows)
  -- These report THIS attempted water pass. A declined transaction must not
  -- replay yesterday's blend counts as proof of today's GPU submission.
  C._opticalWaterPrepass,C._opticalWaterBlend=0,0
  -- Water clarity belongs to the actual underwater world, not to whether the
  -- 16-fish GPU selection happened to contain a fish this frame. The previous
  -- fish-only gate made the same map flicker opaque as schools swam behind the
  -- camera, despite an intact world-locked marine floor being available.
  local floorReady=C._marineFloorReady==true and fishViewTransmission(C._V3)>.01
  -- Fish geometry must not bypass a failed depth backdrop for a real open sea.
  -- Legacy hosts which call this optional API without our marine prepass keep
  -- their existing fish-water contract; normal prepared 8.5.5 seas require
  -- the floor to have actually rendered on THIS pass. Otherwise the same
  -- near/outer reflective shader reveals orange sky/clear colour behind fish.
  if C._marineFloorRequired and not floorReady then return false end
  if type(drawFn)~="function" or C._enabled==false
      or ((C._edgeFishVisible or 0)<=0 and not floorReady) then return false end
  local fishRow=C._edgeFishDraws and C._edgeFishDraws[1]
  local V3,Water=C._V3,C._Water
  local gfx=love and love.graphics
  if not (V3 and Water and gfx and (floorReady or (fishRow and fishRow[1]))
      and type(V3.draw)=="function" and type(Water.draw)=="function"
      and type(gfx.getColor)=="function" and type(gfx.setColor)=="function") then return false end
  local waterMeshes,eligible={},floorReady
  for _,row in ipairs(rows or {}) do
    if row and row[1] then
      waterMeshes[row[1]]=true
      if fishRow and row[1]==fishRow[1] then eligible=true end
    end
  end
  if not eligible then return false end
  local curved=(tonumber(V3.curveK) or 0)>0
  local oldR,oldG,oldB,oldA=nil,nil,nil,nil
  if curved then
    if type(gfx.getColorMask)~="function" or type(gfx.setColorMask)~="function" then return false end
    local ok,r,g,b,a=hostTry(gfx.getColorMask)
    if not ok then return false end
    oldR,oldG,oldB,oldA=r,g,b,a
    -- Verify a reversible capability before allowing any host draw to start.
    if not hostTry(gfx.setColorMask,oldR,oldG,oldB,oldA) then return false end
  end
  -- Shader alpha is only effective if the host has a compositing blend
  -- mode. Some water hosts enter the pass in REPLACE mode for their opaque
  -- reflective ocean. Snapshot and restore the exact RGB/alpha mode, rather
  -- than letting a fish-bearing water draw change all subsequent graphics.
  -- An unsupported blend API cannot safely authorize the optical branch.
  if type(gfx.getBlendMode)~="function" or type(gfx.setBlendMode)~="function" then return false end
  local modeOK,priorBlend,priorAlpha=hostTry(gfx.getBlendMode)
  if not (modeOK and type(priorBlend)=="string") then return false end
  if not hostTry(gfx.setBlendMode,priorBlend,priorAlpha) then return false end
  local priorColorOK,entryR,entryG,entryB,entryA=hostTry(gfx.getColor)
  if not priorColorOK then return false end
  local originalSceneDraw,originalWaterDraw=V3.draw,Water.draw
  local transmission=fishViewTransmission(V3)
  local surfaceAlpha=1-transmission
  -- The near/far reflective ocean is ONE optical surface. Blending only the
  -- fish-owning mesh creates a sharp opaque/translucent boundary even when its
  -- geometric seam is welded and the host shader family is identical. Apply
  -- the same camera-gaze transmission to every member of the host's combined
  -- water transaction. This changes no fish placement, water RGB, wave phase,
  -- shader selection, ice pass or authored pond transaction.
  local masked,blended=0,0
  if curved then
    V3.draw=function(mesh,...)
      if not waterMeshes[mesh] then return originalSceneDraw(mesh,...) end
      local r,g,b,a=gfx.getColorMask()
      gfx.setColorMask(false,false,false,false)
      local result={pcall(originalSceneDraw,mesh,...)}
      gfx.setColorMask(r,g,b,a)
      if not result[1] then error(result[2],0) end
      masked=masked+1
      return (table.unpack or unpack)(result,2)
    end
  end
  Water.draw=function(mesh,...)
    if not waterMeshes[mesh] then return originalWaterDraw(mesh,...) end
    local r,g,b,a=gfx.getColor()
    local blendOK,oldBlend,oldAlpha=hostTry(gfx.getBlendMode)
    if not blendOK then error("fish water blend mode unavailable",0) end
    if transmission>0 then
      local setOK=hostTry(gfx.setBlendMode,"alpha","alphamultiply")
      if not setOK then error("shared water alpha blending unavailable",0) end
    end
    -- Shader output alpha multiplies love.graphics colour alpha. Retain the
    -- host's own world/menu fade rather than letting fish water ignore it.
    -- Public Battle Art Water.begin resets draw colour to opaque white.
    -- The fade we must respect belongs to the *entry* graphics state,
    -- captured before the host's shader setup, not the reset water draw.
    -- Preserve EACH host water mesh's material RGB. Uniform transmission
    -- across the shared water pass avoids adjacent opaque/blended oceans.
    gfx.setColor(r,g,b,max(0,min(1,tonumber(entryA) or 1))*surfaceAlpha)
    local result={pcall(originalWaterDraw,mesh,...)}
    -- Restore on BOTH success and failure; never leak state into NPCs, snow,
    -- cloud reflection, later sky passes, or the host's next water body.
    gfx.setColor(r,g,b,a)
    local restored=hostTry(gfx.setBlendMode,oldBlend,oldAlpha)
    if not restored then error("fish water blend restore failed",0) end
    if not result[1] then error(result[2],0) end
    blended=blended+1
    return (table.unpack or unpack)(result,2)
  end
  local ok,result=pcall(drawFn)
  V3.draw,Water.draw=originalSceneDraw,originalWaterDraw
  if curved then gfx.setColorMask(oldR,oldG,oldB,oldA) end
  -- Water.begin may setColor(1,1,1,1) for its own shader; the entire Weather
  -- FX transaction restores the pre-water state, including host fade alpha.
  if not hostTry(gfx.setColor,entryR,entryG,entryB,entryA) then
    error("water transaction colour restore failed",0)
  end
  -- Host draw callbacks can themselves alter graphics state, even if the
  -- selected water mesh did not finish drawing. Leave the whole transaction
  -- at the exact blend state recorded before installing temporary hooks.
  if not hostTry(gfx.setBlendMode,priorBlend,priorAlpha) then
    error("water transaction blend restore failed",0)
  end
  C._opticalWaterPrepass=masked;C._opticalWaterBlend=blended
  C._fishViewTransmission=transmission
  -- Count indicates submitted water geometry only, NOT optically identifiable
  -- fish in an actual rendered framebuffer. Native visual proof is separate.
  if not ok then error(result,0) end
  return true,result
end

-- Gen1 1.11.2 has a real SKY_ONLY variant with no scene textures.
-- Other public builds need a frame and depth copy even at SKY. Probe the
-- generator once per implementation without creating a GPU program.
local function needsSkyCopy681(caps,V3,Water)
  if not (caps and caps.publicBattleArtWater) then return false end
  if caps.id~="BATTLE_ART_VOXEL_FORK" or type(V3.endWater)~="function"
      or type(Water._source)~="function" then return true end
  if C._skySource681~=Water._source or C._skyBegin681~=Water.begin then
    local ok,src=pcall(Water._source,false,true)
    C._skySource681,C._skyBegin681=Water._source,Water.begin
    C._directSky681=ok and type(src)=="string"
      and src:find("#define SKY_ONLY 1",1,true)~=nil
      and src:find("#ifndef SKY_ONLY",1,true)~=nil
  end
  return not C._directSky681
end
local waterCtx={curve={0,0,0},screen={0,0}}
local function waterContext(V3,reflect,depth)
  local w,h=0,0;if type(V3.size)=="function" then local ok,a,b=hostTry(V3.size);if ok then w,h=a or 0,b or 0 end end
  local curve,screen=waterCtx.curve,waterCtx.screen
  curve[1],curve[2],curve[3]=V3.curveX or 0,V3.curveZ or 0,V3.curveK or 0
  screen[1],screen[2]=w,h
  waterCtx.reflect,waterCtx.depth,waterCtx.vp,waterCtx.eye=reflect,depth,V3.vp,V3.eye
  waterCtx.cell,waterCtx.fov,waterCtx.skyEdge=V3.cell,V3.fovY,V3.skyEdge
  waterCtx.grid=false;waterCtx.lookFlat,waterCtx.descent=V3.lookFlat,V3.descent
  return waterCtx
end
-- Ponds obey the SAME view-angle contract as open-water fish. `row[6]`
-- remains their authored maximum transparency, never a permanently translucent
-- water material when a player looks straight over the pond.
local function pondViewAlpha(row,V3)
  local authored=max(0,min(1,tonumber(row[6]) or .5))
  return 1-(1-authored)*(fishViewTransmission(V3)/MAX_FISH_TRANSMISSION)
end
C._pondViewAlpha=pondViewAlpha
local function drawPondRows(rows,Water,entryAlpha)
  local old=currentDrawColor()
  local fade=max(0,min(1,tonumber(entryAlpha) or 1))
  local ok,err=pcall(function()
    for _,d in ipairs(rows or {}) do setDrawAlpha(pondViewAlpha(d,C._V3)*fade);Water.draw(d[1],d[2],d[3]) end
  end)
  restoreDrawColor(old)
  if not ok then error(err,0) end
end

-- The dedicated material is eligible only at these private mesh call sites.
-- Reflective liquid, actors and terrain retain their original paths.
function C._drawDetail682(mesh,tex,model,renderer)
  local material=V.waterMaterial682
  if material and material:draw(mesh,tex,model) then return true end
  return (renderer or C._V3).draw(mesh,tex,model)
end
function C._batch682(fn,...)
  local material=V.waterMaterial682
  if material and material.batch then return material:batch(fn,...) end
  return fn(...)
end

-- SIMPLE uses the same untagged vertices and opaque procedural texture as
-- the shoreline seals. A first draw through the general terrain shader can
-- compile another expensive variant for this mesh layout. Submit the joined
-- sea through our existing material, with one binding for all private rows.
-- Check ownership BEFORE binding so a mixed list never sends a host mesh
-- through the private shader. Keep pond alpha separate from the ocean.
function C._simpleSurface686(rows,pondFade)
  local V3=C._V3
  local own=V.waterMaterial682 and C.waterTexture and
    (rows==C._outerDraws or rows==C._liquidDraws or rows==C._pondDraws or
      (rows==C._combinedDraws and C._combinedOwn686))
  if own then
    for _,d in ipairs(rows) do
      if not d[4] or d[2]~=C.waterTexture then own=false;break end
    end
  end
  local draw=own and C._drawDetail682 or V3.draw
  for _,d in ipairs(rows) do
    if pondFade then setDrawAlpha(pondViewAlpha(d,V3)*pondFade) end
    if draw(d[1],d[2],d[3])==false then return false end
  end
  return true
end

local function drawPondUnderwater(V3,Water)
  -- A failed GPU update may leave the prior frame's fish vertices resident.
  -- No pond optics or diagnostic may claim those fish were submitted now.
  local function failed() C._pondFishVisible=0;return false end
  local bedTex=imageFrom("pondBed")
  if not bedTex then return failed() end
  for _,d in ipairs(C._pondBedDraws or {}) do
    if not submitted678(C._drawDetail682,d[1],d[2] or bedTex,d[3]) then return failed() end
  end
  local mesh=ensureFishMesh(V3);local tex=imageFrom("fish")
  if not (mesh and tex) then return failed() end
  local n=buildFishRows(Water,waveTimeValue(Water),"pond")
  if n>0 then
    if not submitted678(mesh.setVertices,mesh,C._fishRows,1,n) then return failed() end
    if type(mesh.setDrawRange)=="function" and not submitted678(mesh.setDrawRange,mesh,1,n) then return failed() end
    if not submitted678(C._drawDetail682,mesh,tex,nil) then return failed() end
  end
  return true
end

-- Draw authored POND surfaces through the same reflective host Water shader but
-- deliberately without VoxelScene's opaque curved-water depth prepass. The bed
-- and tiny fish are already depth-tested world geometry below the surface, so
-- alpha blending exposes them naturally while terrain/buildings remain opaque.
-- Return false on any host capability failure; DramalessAtmos immediately
-- forwards these rows through the ordinary host water function as a safe opaque
-- fallback rather than leaving a missing pond.
function C.drawPonds(cast,mode)
  if C._enabled==false or #(C._pondDraws or {})==0 then return true end
  local V3,Water=C._V3,C._Water;if not (V3 and Water and type(Water.begin)=="function" and type(Water.draw)=="function" and type(Water.finish)=="function") then return false end
  -- Both the underwater GPU pass and the host's Water.begin may reset
  -- graphics colour. Keep the incoming fade before either touches it.
  local entering=currentDrawColor()
  local entryAlpha=entering and entering[4] or 1
  if not C._batch682(drawPondUnderwater,V3,Water) then
    if entering then restoreDrawColor(entering) end
    return false
  end
  mode=tostring(mode or "full")
  local enabled=true;if type(Water.enabled)=="function" then local ok,v=hostTry(Water.enabled);enabled=ok and v~=false end
  local done=false
  if mode=="simple" then
    local ok,drawn=hostTry(C._batch682,C._simpleSurface686,C._pondDraws,entryAlpha)
    restoreDrawColor(entering)
    return ok and drawn
  end
  if enabled and mode=="full" and type(V3.depthReadable)=="function" and type(V3.beginWater)=="function" and type(V3.endWater)=="function" then
    local okDepth,depthOK=hostTry(V3.depthReadable)
    if okDepth and depthOK then
      local okBegin,mirror,depth=hostTry(V3.beginWater,cast)
      if okBegin and mirror and depth then
        local okShader,active=hostTry(Water.begin,waterContext(V3,mirror,depth),false)
        if okShader and active then
          local okDraw=hostTry(drawPondRows,C._pondDraws,Water,entryAlpha)
          local okFinish=hostTry(Water.finish)
          done=okDraw and okFinish
        end
      end
      if not hostTry(V3.endWater) then done=false end
    end
  end
  if enabled and not done then
    -- The public Battle Art Gen2 2.1.1 Water.begin(ctx) requires readable
    -- reflect AND depth even when invoked with skyOnly=true. A nil-texture
    -- call formerly sent living ponds straight to a flat scene fallback.
    -- Legacy Nexus accepts zero-copy SKY and keeps its original contract.
    local CW=C._CW or req("ConnectedWater")
    local caps=nil
    if CW and type(CW.voxelWaterHost)=="function" then
      local ok,info=hostTry(CW.voxelWaterHost);if ok then caps=info end
    end
    local needsCopy=needsSkyCopy681(caps,V3,Water)
    local reflect,depth=nil,nil
    local mayBegin=true
    local copied=false
    if needsCopy then
      mayBegin=type(V3.depthReadable)=="function" and type(V3.beginWater)=="function" and type(V3.endWater)=="function"
      if mayBegin then
        local ok,readable=hostTry(V3.depthReadable)
        mayBegin=ok and readable==true
      end
      if mayBegin then
        copied=true -- even a failed beginWater may change the target/depth
        local ok,frame,readDepth=hostTry(V3.beginWater,nil)
        reflect,depth=frame,readDepth
        mayBegin=ok and frame~=nil and readDepth~=nil
      end
    end
    if mayBegin then
      local okShader,active=hostTry(Water.begin,waterContext(V3,reflect,depth),true)
      if okShader and active then
        local okDraw=hostTry(drawPondRows,C._pondDraws,Water,entryAlpha)
        local okFinish=hostTry(Water.finish)
        done=okDraw and okFinish
      end
    end
    if (copied or not needsCopy) and type(V3.endWater)=="function" then
      local okEnd=hostTry(V3.endWater)
      if not okEnd then done=false end
    end
  end
  if not done then
    -- Last-resort translucent scene-shader fallback. If this itself fails the
    -- caller will use the host's ordinary opaque water path.
    local old=currentDrawColor();local ok=hostTry(function()
      for _,d in ipairs(C._pondDraws) do setDrawAlpha(pondViewAlpha(d,V3)*entryAlpha);V3.draw(d[1],d[2],d[3]) end
    end);restoreDrawColor(old);done=ok
  end
  if entering then restoreDrawColor(entering) end
  return done
end

-- Open-ocean fish need actual underwater scenery: the joined water pass
-- deliberately becomes transparent when looking down, and an absent seabed
-- otherwise exposes the sky-coloured VOID/scene clear buffer (orange sunsets).
-- A depth-tested world floor at -14 is shared by authored water and connected
-- finite/outer ocean, with no collision, no per-camera reallocation and no
-- extra water/material transaction. Match the SAME liquid lists to avoid a
-- new near/far colour boundary, and never add a bed under frozen water.
local function drawMarineFloor(V3)
  if not (V3 and type(V3.draw)=="function" and type(V3.FORMAT)=="table") then return false end
  if not (fishViewTransmission(V3)>.01) then return false end
  local Mat4=req("Mat4")
  if not (Mat4 and type(Mat4.translate)=="function" and love and love.graphics
      and type(love.graphics.newMesh)=="function") then return false end
  local rows=C._liquidDraws or {};local outer=C._outerDraws or {}
  local bodies,keys,rects={},{},0
  local function collect(draws)
    for _,d in ipairs(draws) do
      local b=d[4]
      if b and not b.loadBearing and not b.presentationFrozen and b.rects and #b.rects>0 then
        rects=rects+#b.rects
        if rects>2048 then return false end -- bounded phone mesh and CPU setup
        bodies[#bodies+1]=b
        keys[#keys+1]=tostring(b.signature)..":"..#b.rects
      end
    end
    return true
  end
  if not collect(rows) or not collect(outer) then return false end
  local hasNear=rects>0
  local hasOuter=#outer>0
  -- A far-only ocean has no authored/apron rects. Do not require (or create)
  -- a near mesh before drawing its existing static hole-masked ocean floor.
  if not hasNear and not hasOuter then return false end
  -- ONE near world mesh/ONE near draw, not 20+ GPU calls for connected map water.
  -- Identity depends on actual water topology, NEVER on player or camera.
  local epoch=C._CW and C._CW._topologyKey or ""
  local key=tostring(epoch).."|"..table.concat(keys,"|")
  local cached=C._marineFloorCache
  if hasNear and (not cached or cached.key~=key) then
    local verts={}
    local function v(x,z,u,w) verts[#verts+1]={x,-14,z,u,w,1} end
    for _,b in ipairs(bodies) do
      for _,r in ipairs(b.rects) do
        local x0,x1,z0,z1=r.x0,r.x1,r.z0,r.z1
        if not (x0 and x1 and z0 and z1) then return false end
        -- Reuse the far static outer-ocean UV period (192 world units).
        -- Its iceMesh was built at x/192,z/192 and is also the marine bed;
        -- x/32 here made a sixfold silt/pebble-frequency pop at the seam.
        -- Both regions now sample the SAME world-locked material scale.
        local u0,u1,v0,v1=x0/192,x1/192,z0/192,z1/192
        v(x0,z0,u0,v0);v(x1,z0,u1,v0);v(x1,z1,u1,v1)
        v(x0,z0,u0,v0);v(x1,z1,u1,v1);v(x0,z1,u0,v1)
      end
    end
    local ok,m=hostTry(love.graphics.newMesh,V3.FORMAT,verts,"triangles","static")
    if not (ok and m) then return false end
    local old=C._marineFloorCache
    C._marineFloorCache={key=key,mesh=m,rects=rects}
    if old and old.mesh and type(old.mesh.release)=="function" then hostTry(old.mesh.release,old.mesh) end
    cached=C._marineFloorCache
  end
  local tex=imageFrom("marineBed")
  if not tex then return false end
  -- The finite/authored rectangles stop at the VOID apron. The true distant
  -- ocean is hole-masked by Battle Art's existing static outer ice mesh and
  -- has NO `rects`, so the near marine floor cannot cover it. Reuse the exact
  -- static hole-masked geometry for its *underwater* background, translated
  -- from its known original y=-2 to y=-14. Never use the animated outer mesh:
  -- it would move this backdrop with the waves and split near/far optics.
  -- Zero extra GPU geometry/CPU vertex rebuilds; at most one extra draw pass.
  if #outer>0 then
    local far=C._outerEntry
    if not (far and far.iceMesh) then return false end
    local farOK,farDrawn=hostTry(C._drawDetail682,far.iceMesh,tex,Mat4.translate(0,-12,0))
    if not farOK or farDrawn==false then return false end
  end
  -- Positions in the existing near mesh are already absolute world y=-14.
  -- Do not move with camera, ocean tide or fish position; no new collision.
  -- In far-only scenes cached may belong to a PREVIOUS nearby map: never draw
  -- that stale mesh, and never require a zero-vertex newMesh allocation.
  if not hasNear then return hasOuter end
  local ok,drawn=hostTry(C._drawDetail682,cached.mesh,tex,nil)
  -- Some renderers report a declined GPU submission as `false` rather than
  -- raising. `hostTry` alone only means the call did not throw; only a real
  -- submission (nil or true) may authorize transparent host-water optics.
  return ok and drawn~=false
end

-- Fish in the near, finite VOID apron use the same triangles and texture as
-- ponds. Their geometry is submitted BEFORE the reflective liquid water pass;
-- the 32K outer ocean is deliberately excluded from this underwater pass.
function C.drawEdgeFish()
  -- This call is the single underwater pass immediately preceding the ONE
  -- reflective water transaction, even when no fish are submitted. Keeping
  -- seabed rendering independent of the current fish selection prevents a
  -- camera turn / seasonal fish suppression from exposing the sky-clear buffer
  -- through otherwise transmissive real water. Refresh the flag every pass:
  -- it must never authorize transparency after a GPU failure or scene change.
  C._marineFloorReady=false
  -- Own this eligibility per real underwater pass, not per past fish count.
  -- Pond beds use their separate shallow-water path, so the standard shared
  -- marine pass requires a successful seafloor only for real liquid rows.
  C._marineFloorRequired=C._enabled~=false and
    (#(C._liquidDraws or {})>0 or #(C._outerDraws or {})>0)
  if C._enabled==false then C._edgeFishVisible=0;return true end
  local V3=C._V3;local Water=C._Water
  if not (V3 and Water) then C._edgeFishVisible=0;return false end
  C._marineFloorReady=drawMarineFloor(V3)==true
  if #(C._edgeFishDraws or {})==0 then C._edgeFishVisible=0;return true end
  -- A fish count built on an earlier frame must never authorize a later water
  -- transparency transaction when the current GPU mesh or draw failed.
  -- Geometry planned/built/submitted and optically visible pixels are distinct.
  local function noSubmission() C._edgeFishVisible=0;return false end
  local mesh=ensureFishMesh(V3);local tex=imageFrom("fish")
  if not (mesh and tex) then return noSubmission() end
  local n=buildFishRows(Water,waveTimeValue(Water),"edge")
  if n==0 then C._edgeFishVisible=0;return true end
  -- The marine floor was submitted before choosing these fish; both passes
  -- retain real world depth and the exact existing reflective water mesh.
  if not submitted678(mesh.setVertices,mesh,C._fishRows,1,n) then return noSubmission() end
  if type(mesh.setDrawRange)=="function" and not submitted678(mesh.setDrawRange,mesh,1,n) then
    return noSubmission() -- the GPU may otherwise draw stale vertices from last frame
  end
  -- hostTry reports *call success* first and the actual draw result second.
  -- A renderer can refuse a GPU submission with `false` without throwing;
  -- don't leave yesterday's fish count marked visible in that case.
  local okDraw,submitted=hostTry(C._drawDetail682,mesh,tex,nil)
  if not okDraw or submitted==false then return noSubmission() end
  return true
end
function C.edgeFishStats() return {planned=C._edgeFishCount or 0,visible=C._edgeFishVisible or 0,limit=MAX_EDGE_FISH,outerSea=0} end
function C.pondDraws() return C._pondDraws end
function C.outerDraws() return C._outerDraws end
function C.outerIceDraws() return C._outerIceDraws end
-- Reuse one draw-list and one reflective material transaction for both the
-- near/border and outer ocean. Two independent Water.begin calls produce a
-- visible FULL-vs-SKY seam and duplicate the host reflection pass.
function C.combinedWaterDraws(near)
  local combined=C._combinedDraws or {};C._combinedDraws=combined
  C._combinedOwn686=near==nil or near==C._liquidDraws
  local n=0
  for _,d in ipairs(C._outerDraws or {}) do n=n+1;combined[n]=d end
  for _,d in ipairs(near or {}) do n=n+1;combined[n]=d end
  for i=#combined,n+1,-1 do combined[i]=nil end
  return combined
end

-- Legacy optional fast API for hosts which explicitly call it. The 8.5.5
-- ordinary drawWater bridge uses combinedWaterDraws(), NOT this independent
-- far-ocean pass, because a separate material caused the edge/ocean seam.
-- The old 8.1.45 path sent this mesh through the ordinary scene shader. That avoided the second
-- beginWater/framebuffer copy, but it also discarded the near water's Fresnel,
-- reflected sky/sun/moon and wave-normal material, producing an obvious
-- bright-blue -> dark-teal seam at the 96px handoff.
--
-- Use the host's SKY-only water shader instead. This is the SAME optical water
-- material used by the full pass (base art, day tint, Fresnel, sky ramp,
-- sun/moon body reflection and the exact live wave-normal phase), but by design
-- it needs neither the frame/depth copy nor the screen-space reflection march.
-- Weather FX already owns physical displacement and has centered host relief at
-- zero, so this adds no second geometric surface. The finite 96px handoff and
-- every authored lake/river remain on the normal FULL reflective `repl` path.
local function drawRowsSimple(rows)
  local V3=C._V3
  if not (V3 and type(V3.draw)=="function" and rows and #rows>0) then return false end
  local ok,drawn=hostTry(C._batch682,C._simpleSurface686,rows)
  return ok and drawn
end

-- Draw Weather FX physical rows through the host's lightweight SKY-only water
-- material. `prepass=true` reproduces Voxel Nexus' curved-water depth prepass
-- for near/authored water. The huge synthetic outer ocean intentionally skips
-- that redundant geometry prepass: it has no nearer water body to self-occlude
-- and this is the LOD that removes the expensive distant-ocean workload.
local function drawRowsSky(rows,prepass)
  if C._enabled==false or #(rows or {})==0 then return false end
  local V3,Water=C._V3,C._Water
  if not (V3 and Water and type(Water.begin)=="function" and type(Water.draw)=="function" and type(Water.finish)=="function") then return false end
  local enabled=true
  if type(Water.enabled)=="function" then local ok,v=hostTry(Water.enabled);enabled=ok and v~=false end
  if not enabled then return drawRowsSimple(rows) end
  if prepass and (tonumber(V3.curveK) or 0)>0 and type(V3.draw)=="function" then
    local ok=hostTry(function() for _,d in ipairs(rows) do V3.draw(d[1],d[2],d[3]) end end)
    if not ok then return false end
  end
  -- Battle Art Gen2 2.1.1's real Water.begin(ctx) rejects nil
  -- reflect/depth even on its SKY rung. Older Voxel Nexus' separate
  -- begin(ctx, skyOnly) accepts nil textures and avoids the mirror copy.
  -- Respect the observed host contract rather than assuming one mocked
  -- SKY API works for both. A failed copy must restore the canvas/depth
  -- through endWater and let the caller fall back to its original pass.
  local CW=C._CW or req("ConnectedWater")
  local caps=nil
  if CW and type(CW.voxelWaterHost)=="function" then
    local ok,info=hostTry(CW.voxelWaterHost)
    if ok then caps=info end
  end
  local needsCopy=needsSkyCopy681(caps,V3,Water)
  local reflect,depth=nil,nil
  if needsCopy then
    if type(V3.beginWater)~="function" or type(V3.endWater)~="function" then return false end
    if type(V3.depthReadable)=="function" then
      local ok,readable=hostTry(V3.depthReadable)
      if not ok or readable==false then return false end
    end
    local ok,frame,readDepth=hostTry(V3.beginWater,nil)
    if not ok or not (frame and readDepth) then
      hostTry(V3.endWater)
      return false
    end
    reflect,depth=frame,readDepth
  end
  local ctx=waterContext(V3,reflect,depth)
  local Grid=req("VoxelGrid")
  if Grid and type(Grid.enabled)=="function" then local ok,v=hostTry(Grid.enabled);if ok then ctx.grid=v and true or false end end
  local okBegin,active=hostTry(Water.begin,ctx,true)
  if not (okBegin and active) then
    if type(V3.endWater)=="function" then hostTry(V3.endWater) end
    return false
  end
  local n=0
  local okDraw=hostTry(function()
    for _,d in ipairs(rows) do Water.draw(d[1],d[2],d[3]);n=n+1 end
  end)
  local finishOK=hostTry(Water.finish)
  local restoreOK=true
  if type(V3.endWater)=="function" then restoreOK=hostTry(V3.endWater) end
  return okDraw and finishOK and restoreOK and n>0
end

function C.drawRowsSimple(rows) return drawRowsSimple(rows) end
function C.drawRowsSky(rows,prepass) return drawRowsSky(rows,prepass~=false) end

function C.drawOuterFast(mode)
  if C._enabled==false or #(C._outerDraws or {})==0 then return false end
  mode=tostring(mode or "sky")
  local ok
  if mode=="simple" then ok=drawRowsSimple(C._outerDraws)
  else ok=drawRowsSky(C._outerDraws,false) end
  if ok then
    C._outerFastDraws=(C._outerFastDraws or 0)+1
    if mode~="simple" then C._outerSkyDraws=(C._outerSkyDraws or 0)+1 end
    return true
  end
  return false
end

function C.drawStandaloneVoid(cast)
  if C._enabled==false then return false end
  local CW=C._CW or req("ConnectedWater")
  if not (CW and CW.observed and CW.outerSea) then return false end
  if not C._V3 then local _,owned=C.prepare(nil);if not owned then return false end end
  local V3=C._V3
  if not V3 then return false end
  local n=0
  -- Draw against the live scene depth. The normal host drawWater wrapper is the
  -- reflective first-class path; this compatibility seam is intentionally
  -- simpler so a renderer without drawWater still gets the SAME physical wave
  -- meshes without risking a late mirror pass over already-drawn actors.
  local ok=hostTry(function()
    for _,d in ipairs(C._outerDraws or {}) do V3.draw(d[1],d[2],d[3]);n=n+1 end
    for _,d in ipairs(C._voidDraws or {}) do V3.draw(d[1],d[2],d[3]);n=n+1 end
    -- Compatibility hosts without a water seam must still paint frozen void
    -- water, not reveal their old cyan underlay under an empty liquid list.
    for _,d in ipairs(C._skinDraws or {}) do
      if d[4] and d[4].voidWater then V3.draw(d[1],d[2],d[3]);n=n+1 end
    end
    for _,d in ipairs(C._iceDraws or {}) do
      if d[4] and d[4].voidWater then V3.draw(d[1],d[2],d[3]);n=n+1 end
    end
    for _,d in ipairs(C._iceMeltDraws or {}) do
      if d[4] and d[4].voidWater then V3.draw(d[1],d[2],d[3]);n=n+1 end
    end
  end)
  return ok and n>0
end
function C.voidDraws() return C._voidDraws end
function C.hasVoidWater()
  local CW=C._CW or req("ConnectedWater")
  return C._enabled~=false and CW and CW.observed and CW.outerSea~=nil
end

function C.pondStats() return {bodies=C._pondBodyCount or 0,fish=C._pondFishCount or 0,visibleFish=C._pondFishVisible or 0,maxFish=MAX_POND_FISH} end
function C.outerSeaStats()
  local e=C._outerEntry;return {active=e~=nil,range=(C._CW and C._CW.outerSea and C._CW.outerSea.range) or 0,vertices=e and e.vertexCount or 0,indices=e and e.indexCount or 0,dynamicVertices=e and e.dynamicCount or 0,fastDraws=C._outerFastDraws or 0,skyDraws=C._outerSkyDraws or 0,
    cached=C._retiredOuterEntry~=nil,cacheHits=C._outerCacheHits or 0,
    cacheMisses=C._outerCacheMisses or 0,cacheEvictions=C._outerCacheEvictions or 0}
end

local function drawAlphaIceRows(rows,V3)
  if not rows or #rows==0 then return true end
  local gfx=love and love.graphics
  if not (gfx and type(V3.draw)=="function" and type(gfx.getBlendMode)=="function" and type(gfx.setBlendMode)=="function") then
    for _,d in ipairs(rows) do C._drawDetail682(d[1],d[2],d[3],V3) end
    return true
  end
  local okB,bm,ba=hostTry(gfx.getBlendMode)
  local okD,dm,dw=true,nil,nil;if type(gfx.getDepthMode)=="function" then okD,dm,dw=hostTry(gfx.getDepthMode) end
  local okC,cr,cg,cb,ca=true,1,1,1,1;if type(gfx.getColor)=="function" then okC,cr,cg,cb,ca=hostTry(gfx.getColor) end
  if not okB then return false end
  hostTry(gfx.setBlendMode,"alpha","alphamultiply")
  if type(gfx.setDepthMode)=="function" then hostTry(gfx.setDepthMode,"lequal",false) end
  if type(gfx.setColor)=="function" then hostTry(gfx.setColor,1,1,1,1) end
  local ok=hostTry(function() for _,d in ipairs(rows) do C._drawDetail682(d[1],d[2],d[3],V3) end end)
  if okC and type(gfx.setColor)=="function" then hostTry(gfx.setColor,cr,cg,cb,ca) end
  if okD and dm and type(gfx.setDepthMode)=="function" then hostTry(gfx.setDepthMode,dm,dw) end
  hostTry(gfx.setBlendMode,bm,ba)
  return ok
end
C._drawAlphaIceRows=drawAlphaIceRows

function C._afterDetails682()
  if C._enabled==false then return end
  local V3,CW=C._V3,C._CW;if not (V3 and CW) then return end
  -- A narrow below-datum perimeter seal closes the space exposed when a true
  -- trough falls below the cartridge's -2 shoreline wall. It never covers
  -- land and never participates in collision; it exists only behind the bank.
  for _,d in ipairs(C._shoreDraws) do C._drawDetail682(d[1],d[2],d[3]) end
  -- A preflight can precede a different eye or a camera change. If
  -- the draw transform changed, rebuild without view rejection, once.
  local q=C._foamView708
  if q then
    local m=V3.vp
    local same=type(m)=="table" and q.k==V3.curveK and q.x==V3.curveX and q.z==V3.curveZ
    if same then for i=1,16 do if m[i]~=q[i] then same=false;break end end end
    if not same then buildFoamRows(CW,C._Water,V3,q.t,q.h) end
  end
  -- Whitecaps, curling crest lips, rapids and shore break are genuine 3D
  -- geometry slightly above the sampled wave surface, depth-tested with the
  -- world instead of painted onto the screen.
  if C._foamCount and C._foamCount>0 and C.foamMesh and C._foamTexture then C._drawDetail682(C.foamMesh,C._foamTexture,nil) end
  if C._mistCount and C._mistCount>0 and C.mistMesh and C._mistTexture then C._drawDetail682(C.mistMesh,C._mistTexture,nil) end
  -- Thin freezing skin remains above the live reflective water until the body
  -- becomes load-bearing. This exposes the progressive thermodynamics visually
  -- instead of hiding 0-89% freeze and then popping to one opaque sheet.
  drawAlphaIceRows(C._skinDraws,V3)
  -- Load-bearing ice is wave-free, depth-tested world geometry. Large-scale UVs,
  -- translucent clear/frost variation, trapped-air flecks and branching fractures
  -- keep it reading as frozen water rather than a pale tiled floor.
  for _,d in ipairs(C._iceDraws) do C._drawDetail682(d[1],d[2],d[3],V3) end
  -- Shallow liquid melt pools sit ABOVE solid ice. Genuine holes are not drawn
  -- by this overlay: they come from ConnectedWater's authoritative open cells.
  drawAlphaIceRows(C._iceMeltDraws,V3)
  drawRipples(CW,V3)
end

function C.drawAfterWater()
  return C._batch682(C._afterDetails682)
end

-- Live ownership handoff used by WATER STYLE. Disabling first restores every
-- host Water tuning value we touched, then leaves the native draw list entirely
-- alone. Re-enabling does not reuse stale host-specific geometry/uniform state;
-- the next prepare() rebuilds from the currently observed connected bodies.
function C.setEnabled(enabled)
  enabled=enabled~=false
  if C._enabled==enabled then return false end
  if not enabled then
    C.invalidate()
    C._enabled=false
  else
    C._enabled=true
  end
  return true
end
function C.enabled() return C._enabled~=false end

-- Ordinary transitions between two observed wet regions need fresh
-- geometry and fish ownership, but the live wave program is independent
-- of mesh identity. Keep the original dynamics snapshot for a later
-- disable/unload. Dry maps, legacy hosts and backend changes retire fully.
local mapOnly703,roomOnly710={},{}
function C.changeMap703(cw)
  -- Tiny interior decorative ponds can have cells without a water pass.
  local map=cw and cw._state and cw._state.map
  local indoor=map and map.def and cw._outdoorMapDef and not cw._outdoorMapDef(map.def)
  if not indoor and C._enabled~=false and cw and cw==C._CW and cw.observed and
     (#renderBodies(cw)>0 or cw.outerSea) and C._centeredRelief and
     C._origDynamics and C._Water and C._Water==req("Water") and
     C._V3 and C._V3==req("Voxel3D") then
    return C.invalidate(mapOnly703)
  end
  local caps=cw and cw._voxelWaterHost
  -- Restore host values and retire every GPU object immediately, including
  -- for indoor gameplay water with no visible surface. Retain only bounded
  -- numeric layouts and detached scratch rows at a doorway. A genuinely dry
  -- outdoor map clears these, as do a disable, module unload or host change.
  local keep=cw and cw.observed and caps and caps.publicBattleArtWater and C._enabled~=false
    and (indoor or #renderBodies(cw)>0 or cw.outerSea)
    and (not C._Water or (C._ordinary705 and C._Water==req("Water") and C._V3==req("Voxel3D")))
  local layouts=keep and C._layouts705 or nil
  local sector=keep and (C._roomSector705 or (indoor and C.lastSector)) or nil
  local room=keep and C._roomRows710 or nil
  C.invalidate(keep and indoor and roomOnly710 or nil)
  C._layouts705,C._roomSector705=layouts,sector
  if indoor then
    C._roomRows710,C._rowPool707=C._rowPool707 or room,nil
  else
    C._rowPool707=room
  end
end
function C.invalidate(reason)
  C._foamView708=nil
  C._foamSkipped708,C._mistSkipped708=0,0
  local retain=reason==mapOnly703
  local reuse=(retain or reason==roomOnly710) and C._ordinary705 and {}
  C._roomRows710=nil
  if not retain and C._foamPlanes708 then C._foamRows,C._foamPlanes708={},nil end
  if not retain then C._layouts705,C._roomSector705,C._ordinary705=nil,nil,nil end
  C._edgeSpawnBody,C._edgeSpawnCandidates,C._edgeSpawnVisibleCandidates=nil,nil,nil
  -- Restore the host's own water tuning before discarding our renderer state.
  -- This matters for hot unload/reload: Weather FX must never leave Voxel
  -- Realism with our prevailing-wind wave train after the mod is gone.
  local Water=C._Water or req("Water");local q=C._origDynamics
  if not retain and Water and q then
    Water.WAVE_TRAINS=Water.WAVE_TRAINS or {}
    for i,t in ipairs(q.trains or {}) do Water.WAVE_TRAINS[i]=copy4(t) end
    for i=#(q.trains or {})+1,#Water.WAVE_TRAINS do Water.WAVE_TRAINS[i]=nil end
    if q.height~=nil or q.plain703 then Water.WAVE_HEIGHT=q.height end
    Water.WAVE_SWELL=q.swell and copy4(q.swell) or nil
    Water.WAVE_BEND=q.bend and copy4(q.bend) or nil
    if q.fps~=nil then Water.WAVE_FPS=q.fps end
    if q.pixels~=nil then Water.WAVE_PIXELS_PER_STEP=q.pixels end
    if q.slope~=nil then Water.WAVE_SLOPE=q.slope end
    if q.slopeLean~=nil then Water.WAVE_SLOPE_LEAN=q.slopeLean end
    -- Structured backends may have supplied no defaults for these fields.
    -- Restore that absence too after an ordinary weather scene hands back.
    if C._centeredRelief and q.plain703 then
      Water.WAVE_FPS,Water.WAVE_PIXELS_PER_STEP=q.fps,q.pixels
      Water.WAVE_SLOPE,Water.WAVE_SLOPE_LEAN=q.slope,q.slopeLean
    end
    if Water.invalidate then hostTry(Water.invalidate) end
  end
  if C._marineFloorCache and C._marineFloorCache.mesh and C._marineFloorCache.mesh.release then
    hostTry(C._marineFloorCache.mesh.release,C._marineFloorCache.mesh)
  end
  releaseShore678(C._shoreBatch678);C._shoreBatch678,C._shoreBodies678=nil,nil
  C._marineFloorCache=nil;C._marineFloorReady=false;C._marineFloorRequired=false
  if not retain then
    C._origDynamics=nil;C._Water=nil;C._CW=nil;C._V3=nil;C._Mat4=nil;C._centeredRelief=nil
    C.lastSector,C.lastWaveBucket,C._hostReliefMode=nil,nil,nil
  end
  C.currentWaveHeight=0;C._liquidWave=nil;C._bobValue=0;C._bobLast=nil;C._usingPhysicalSurface=false
  for _,q in pairs(C.meshes) do if q.mesh and q.mesh.release then hostTry(q.mesh.release,q.mesh) end end;C.meshes={}
  if C._iceGrowthCache and C._iceGrowthCache.entries then
    for _,group in pairs(C._iceGrowthCache.entries) do
      for _,m in pairs(group) do if m.release then hostTry(m.release,m) end end
    end
  end
  C._iceGrowthCache=nil
  local budget=32768
  for _,e in pairs(C._surfaceEntries or {}) do
    if e.mesh and e.mesh.release then
      local ok,released=hostTry(e.mesh.release,e.mesh)
      if reuse and ok and released~=false and type(e.mesh)=="userdata" and e.cells705
          and e.rows and #e.rows>0 and #e.rows<=budget then
        reuse[#reuse+1]=e.rows
        budget=budget-#e.rows
      end
    end
  end
  if reuse and retain and C._rowPool707 then
    for _,batch in ipairs(C._rowPool707) do
      if #batch<=budget then reuse[#reuse+1]=batch;budget=budget-#batch end
    end
  end
  C._rowPool707=reuse and reuse[1] and reuse or nil
  C._surfaceEntries={}
  -- The old handoff emptied the single-return cache just before every
  -- possible hit. Only retain native ocean resources on compatible outdoor
  -- handoffs. The new root must pass every geometry check before adoption.
  local sea=retain and C._ordinary705 and C._CW and C._CW.outerSea
  local settings=sea and req("Settings")
  local style=settings and settings.weatherStyle and settings.weatherStyle()
  local active,spare=C._outerEntry,C._retiredOuterEntry
  if sea and sea.outerSea and (style=="2d" or style=="3d")
      and C._CW._voxelWaterHost and C._CW._voxelWaterHost.publicBattleArtWater
      and active and type(active.mesh)=="userdata" and (active.vertexCount or math.huge)<=RETIRED_OUTER_MAX_VERTICES then
    local topology=C._CW._topologyKey
    local range=min(OUTER_SEA_RANGE,tonumber(sea.range) or OUTER_SEA_RANGE)
    local cx,cz=tonumber(sea.cx) or 0,tonumber(sea.cz) or 0
    if sameOuterGeometry(active,sea,topology,range,cx,cz) then
      active.lastH,active.lastT=nil,nil
    elseif sameOuterGeometry(spare,sea,topology,range,cx,cz) then
      C._outerEntry,C._retiredOuterEntry=spare,active
      spare.lastH,spare.lastT=nil,nil
      C._outerCacheHits=(C._outerCacheHits or 0)+1
    else
      C._outerEntry=nil
      retireOuterEntry(active)
    end
  else
    releaseOuterEntry(active);C._outerEntry=nil
    releaseOuterEntry(spare);C._retiredOuterEntry=nil
  end
  if C._rippleStream and C._rippleStream.release then hostTry(C._rippleStream.release,C._rippleStream);C.rippleMesh=nil
  elseif C.rippleMesh and C.rippleMesh.release then hostTry(C.rippleMesh.release,C.rippleMesh) end
  C._rippleStream=nil;C._rippleStreamUnavailable=nil;C.rippleMesh=nil;C._rippleUploadMode=nil
  if not retain then C._rippleRows={} end
  -- The foam mesh contains no body identity. A compatible wet-to-wet
  -- handoff may reuse its storage, never its count or draw permission.
  local keepFoam=retain and C._ordinary705 and C._foamPlanes708
    and type(C.foamMesh)=="userdata" and C._CW and C._CW._voxelWaterHost
    and C._CW._voxelWaterHost.publicBattleArtWater
  if not keepFoam then
    if C._sharedRows709 then
      C._foamRows,C._mistRows={},{}
      C._foamPlanes708,C._sharedRows709=nil,nil
    end
    if C._foamStream and C._foamStream.release then hostTry(C._foamStream.release,C._foamStream)
    elseif C.foamMesh and C.foamMesh.release then hostTry(C.foamMesh.release,C.foamMesh) end
    C._foamStream=nil;C._foamStreamUnavailable=nil;C.foamMesh=nil
  end
  C._foamUploadMode=nil;C._foamCount=0;C._foamTexture=nil
  if C.mistMesh and C.mistMesh.release then hostTry(C.mistMesh.release,C.mistMesh) end
  C.mistMesh,C._mistCount,C._mistTexture,C._shoreMistQuads=nil,0,nil,0
  if C.fishMesh and C.fishMesh.release then hostTry(C.fishMesh.release,C.fishMesh) end;C.fishMesh=nil
  C._whitecapQuads,C._curlQuads,C._rapidQuads,C._shoreFoamQuads=0,0,0,0
  -- Keep only bounded, weather-independent small detail textures.
  -- Release ice stages and atmosphere-coloured surfaces on every change.
  for k in pairs(C._textureSlots or {}) do
    if not retain or k=="waterTexture" or k:sub(1,3)=="ice" then
      local t=C[k];if t and t.release then hostTry(t.release,t) end
      C[k]=nil;C[k.."Size"]=nil;C._textureSlots[k]=nil
    end
  end
  C._waveKernel=nil
  C._skySource681,C._skyBegin681,C._directSky681=nil,nil,nil
  C._pondFishCount,C._pondBodyCount,C._pondFishVisible=0,0,0
  C._edgeFishCount,C._edgeFishVisible=0,0
  C._opticalWaterPrepass,C._opticalWaterBlend=0,0
  C._fishState,C._fishFrame={},0
  C._activeFishBirths,C._activeFishBirthsMap,C._activeFishBirthsCount=nil,nil,nil
  C._outerFastDraws=0
  C._combinedDraws,C._combinedOwn686=nil,nil
  C._iceDraws,C._outerIceDraws,C._skinDraws,C._iceMeltDraws,C._liquidDraws,C._outerDraws,C._voidDraws,C._shoreDraws,C._pondDraws,C._pondBedDraws={},{},{},{},{},{},{},{},{},{},{}
  C._fishRows={};C._edgeFishDraws={}
  C._edgeRows678,C._pondRows678,C._fishShape678,C._fishPointScratch=nil,nil,nil,nil
end
C._waveSampleAtT=waveSampleAtT
C._motionFactorForBody=motionFactorForBody
C._effectiveTide=effectiveTide
-- The hydrosphere is root-owned, while this renderer is in the private voxel
-- namespace. Register once across that boundary; a map observed earlier is
-- seeded immediately and later map entries reuse this callback.
local okFishAuthority,fishAuthority=pcall(V.require,'ConnectedWater')
if okFishAuthority and fishAuthority and type(fishAuthority.setFishSeeder)=='function' then
  fishAuthority.setFishSeeder(C.seedMapFish)
end
return C
