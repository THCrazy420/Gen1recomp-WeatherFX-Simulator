-- WorldCelestialLighting — terrain-conforming cloud shadows from real 3D clouds.
--
-- Clouds already live in persistent world coordinates. This pass projects a
-- bounded set of soft shadow tiles from those cloud centres onto actual voxel
-- terrain using the same celestial light shear as the host shadow rig. The
-- camera is never used to choose shadow positions; it only views them.

local V = ...
local L = { _drawn=0, _patches=0, _shadowStrength=nil, _targetStrength=0,
  _shadowSource="none", _sunKX=nil, _sunKZ=nil, _lastKX=0, _lastKZ=0 }
local floor,max,min,exp,sqrt,abs = math.floor,math.max,math.min,math.exp,math.sqrt,math.abs
local function clamp01(v) return max(0,min(1,tonumber(v) or 0)) end
local TILE=16

local FMT={{"VertexPosition","float",3},{"VertexColor","float",4},{"ShadowLocal","float",2}}
local shader,mesh,cap=nil,nil,0
local verts,pool={},{}

local function root(name) local ok,m=pcall(V.require,name); if ok then return m end end
local function dims(map)
  if not map then return 0,0 end
  local w,h=tonumber(map.widthCells),tonumber(map.heightCells)
  if (not w or w<=0) and map.def then local q=tonumber(map.def.width); if q then w=q*2 end end
  if (not h or h<=0) and map.def then local q=tonumber(map.def.height); if q then h=q*2 end end
  return max(0,floor(w or 0)),max(0,floor(h or 0))
end
-- S671. Reuse local terrain cells only for the current set of explicitly
-- revisioned maps. Unversioned and changed maps always re-read live heights.
local currentHeights={}
local function regions(map,neighbors)
  local out={frontHits={},tileBudget=384}
  local active=setmetatable({},{__mode="k"})
  local scene=root("VoxelScene")
  local function add(m,ox,oz)
    local w,h=dims(m)
    if m and w>0 and h>0 then
      local revision=m.revision or m._revision
      local query=scene and scene.groundAt
      local versioned=query and (type(revision)=='number' or type(revision)=='string')
      local saved=currentHeights[m]
      -- Keep allocation for unversioned maps, never their sample validity.
      -- Distinct placements of the same live map retain separate queries.
      if not versioned and active[m] then saved=nil end
      if not saved or saved.query~=query or saved.revision~=revision or
         saved.w~=w or saved.h~=h or saved.count>=4096 then
        saved={query=query,revision=revision,w=w,h=h,count=0,data={}}
        if not versioned then saved.stamps={};saved.frame=0 end
      end
      if saved.stamps then saved.frame=saved.frame+1 end
      if query then active[m]=saved end
      out[#out+1]={map=m,ox=ox or 0,oz=oz or 0,w=w,h=h,heights=saved.data,scene=scene,
        saved=saved,index=#out+1,stamps=saved.stamps,frame=saved.frame}
    end
  end
  add(map,0,0)
  for _,nb in ipairs(neighbors or {}) do if nb and nb.map then add(nb.map,nb.ox or 0,nb.oy or nb.oz or 0) end end
  currentHeights=active
  return out
end
-- A cloud casts a *footprint*, not a point. Previously the whole footprint
-- vanished the moment its centre crossed a connected-map boundary, even while
-- most of the shadow still covered the terrain. Keep the world-space centre
-- fixed; use the closest valid ground cell only to sample terrain height.
local function regionFor(rs,x,z,hx,hz)
  local closest,best,bx,bz=nil,math.huge,nil,nil
  local radius=max(0,tonumber(hx) or 0,tonumber(hz) or 0)
  for i=1,#rs do local r=rs[i]
    local xmin,xmax=r.ox,r.ox+r.w*TILE
    local zmin,zmax=r.oz,r.oz+r.h*TILE
    local dx=max(xmin-x,0,x-xmax);local dz=max(zmin-z,0,z-zmax)
    local ds=dx*dx+dz*dz
    if ds<best then
      closest,best=r,ds
      bx=max(0,min(r.w-1,floor((x-r.ox)/TILE)))
      bz=max(0,min(r.h-1,floor((z-r.oz)/TILE)))
    end
    if ds==0 then break end
  end
  if closest and best <= radius*radius then return closest,bx,bz end
end
-- Each frame shares one cell cache between selection, transitions and
-- geometry. Invalid host samples never enter the cache.
local function groundHeight(r,cx,cz)
  local key=cz*r.w+cx
  local cache=r.heights
  if cache and (not r.stamps or r.stamps[key]==r.frame) and cache[key]~=nil then return cache[key] end
  local VS=r.scene or root("VoxelScene")
  local y=0
  if r.map and VS and VS.groundAt then
    local ok,value=pcall(VS.groundAt,r.map,cx,cz)
    if not ok or type(value)~="number" or value~=value or abs(value)>=1e9 then return nil end
    y=value
  end
  if cache then
    if r.saved and cache[key]==nil then r.saved.count=r.saved.count+1 end
    cache[key]=y
    if r.stamps then r.stamps[key]=r.frame end
  end
  return y
end
-- x,z already contain the shear down to Y=0. Only the projected footprint
-- may move. Clamping is strictly for local terrain *queries*. A shadow may
-- straddle a map boundary even with its centre outside both maps.
local function project(c,rs,x,z,hx,hz,kx,kz,selectOnly)
  if not (c._frontCloud==true or c._s559Owner) then
    local r,i,j=regionFor(rs,x,z,hx,hz)
    if not r then return nil end
    if selectOnly then return x,z end
    return x,z,(groundHeight(r,i,j) or 0)+.10
  end
  kx,kz=tonumber(kx) or 0,tonumber(kz) or 0
  local cy=tonumber(c.cy) or 0
  if kx==0 and kz==0 then
    local hit,i,j=regionFor(rs,x,z,hx,hz)
    local y=hit and groundHeight(hit,i,j)
    if y and y<cy then return x,z,y+.10,y,y end
    return nil
  end
  local bestX,bestZ,bestY,previous,low,high
  -- Reject maps outside the swept footprint before querying terrain.
  -- These perpendicular and forward bounds permit negative elevations.
  local ax,az=abs(kx),abs(kz)
  local reach=max(hx,hz)*sqrt(kx*kx+kz*kz)
  local originX,originZ=x-kx*cy,z-kz*cy
  -- A high neighbouring map may receive a footprint whose Y=0 projection
  -- misses every map. Seed from each map, then reselect the actual receiver
  -- after shear. Accept only a self-consistent hit below the caster. At a
  -- step with multiple hits, sunlight reaches the highest one first.
  for n=1,#rs do
    local r=rs[n]
    local wx,wz=r.w*TILE*.5,r.h*TILE*.5
    local dx,dz=r.ox+wx-originX,r.oz+wz-originZ
    local y
    if abs(dx*kz-dz*kx)<=wx*az+wz*ax+reach and dx*kx+dz*kz>=-wx*ax-wz*az-reach then
      local i=max(0,min(r.w-1,floor((x-r.ox)/TILE)))
      local j=max(0,min(r.h-1,floor((z-r.oz)/TILE)))
      y=groundHeight(r,i,j)
    end
    for attempt=1,4 do
      if not y or y>=cy or y==bestY then break end
      -- Adjacent maps frequently have the same elevation. One pass over
      -- the complete region list already tested this starting height.
      if attempt==1 and y==previous then break end
      if attempt==1 then previous=y end
      local px,pz=x-kx*y,z-kz*y
      local hit,a,b=regionFor(rs,px,pz,hx,hz)
      if not hit then break end
      local at=groundHeight(hit,a,b)
      if at and at<cy then
        low,high=min(low or at,at),max(high or at,at)
      end
      if at==y then
        if not bestY or y>bestY then bestX,bestZ,bestY=px,pz,y end
        break
      end
      -- No valid card is preferable to a floating card over a cliff.
      y=at
    end
  end
  if bestY then return bestX,bestZ,bestY+.10,low,high end
  -- A cliff can have two receiving flanks even when the centre ray
  -- alternates between heights. Supply an anchor only for selection.
  if low and high>low then
    local middle=.5*(low+high)
    return x-kx*middle,z-kz*middle,nil,low,high
  end
end
-- A bounded set of staging vertices is shared by all frames. Only the
-- active prefix is uploaded, including when terrain becomes flat again.
local function vertex(n,x,y,z,a,u,v)
  local t=pool[n]
  if not t then t={0,0,0,.09,.10,.13,0,0,0};pool[n]=t end
  t[1],t[2],t[3],t[7],t[8],t[9]=x,y,z,a,u,v
  verts[n]=t
end
local function push(x,y,z,hx,hz,a,angle)
  local n=#verts
  local ca,sa=math.cos(tonumber(angle) or 0),math.sin(tonumber(angle) or 0)
  local function v(lx,lz)
    -- Keep the light-space footprint in world coordinates, but provide local
    -- normalized coordinates so each card becomes a smooth penumbra, not a
    -- hard rectangular shadow that suddenly switches at its straight edge.
    local px=x+lx*ca+lz*sa; local pz=z-lx*sa+lz*ca
    n=n+1;vertex(n,px,y,pz,a,lx/hx,lz/hz)
  end
  v(-hx,-hz); v(hx,-hz); v(hx,hz)
  v(-hx,-hz); v(hx,hz); v(-hx,hz)
end
-- S671. Split a compact penumbra at terrain steps. Every horizontal run
-- samples the original ellipse projected down to that run's own height.
-- Interpolate local coordinates continuously, never stretch the ellipse to
-- fill the run. The same shader and depth test paint all runs in one draw.
local function strip(x,z,hx,hz,a,ca,sa,y,x0,z0,x1,z1)
  local n=#verts
  local function point(px,pz)
    local dx,dz=px-x,pz-z
    n=n+1
    vertex(n,px,y+.10,pz,a,(dx*ca-dz*sa)/hx,(dx*sa+dz*ca)/hz)
  end
  point(x0,z0);point(x1,z0);point(x1,z1)
  point(x0,z0);point(x1,z1);point(x0,z1)
end

local function stepped(rs,cy,x,z,hx,hz,kx,kz,alpha,angle,px,pz,low,high)
  if not low or rs.tileBudget<=0 or max(hx,hz)>80 or hx*hz>4608 then return false end
  local ca,sa=math.cos(angle),math.sin(angle)
  local rx=sqrt((ca*hx)^2+(sa*hz)^2)
  local rz=sqrt((ca*hz)^2+(sa*hx)^2)
  if high==low then
    -- A stable centre can still cover a cliff. Inspect the leading and
    -- trailing ground and the neighbouring maps under the bounding box.
    local ox,oz=0,0
    if abs(kx)>=abs(kz) then ox=rx else oz=rz end
    for side=-1,1,2 do
      local r,i,j=regionFor(rs,px+side*ox,pz+side*oz,0,0)
      local h=r and groundHeight(r,i,j)
      if h and h<cy then low,high=min(low,h),max(high,h) end
    end
    for _,r in ipairs(rs) do
      local u,v=px-r.ox,pz-r.oz
      if u>=-rx and v>=-rz and u<r.w*TILE+rx and v<r.h*TILE+rz and
         (u<0 or v<0 or u>=r.w*TILE or v>=r.h*TILE) then
        local h=groundHeight(r,max(0,min(r.w-1,floor(u/TILE))),max(0,min(r.h-1,floor(v/TILE))))
        if h and h<cy then low,high=min(low,h),max(high,h) end
      end
    end
    if high==low then return false end
  end

  -- Expand once more if an intermediate terrace exposes a different
  -- height. Commit only complete bounded footprints. Large areas keep the
  -- established centre receiver and never receive partial strip geometry.
  for pass=1,3 do
    local ax,bx=x-max(kx*high,kx*low)-rx,x-min(kx*high,kx*low)+rx
    local az,bz=z-max(kz*high,kz*low)-rz,z-min(kz*high,kz*low)+rz
    local ranges,total={},0
    for _,r in ipairs(rs) do
      local i0,i1=max(0,floor((ax-r.ox)/TILE)),min(r.w-1,math.ceil((bx-r.ox)/TILE)-1)
      local j0,j1=max(0,floor((az-r.oz)/TILE)),min(r.h-1,math.ceil((bz-r.oz)/TILE)-1)
      if i0<=i1 and j0<=j1 then
        total=total+(i1-i0+1)*(j1-j0+1)
        if total>min(96,rs.tileBudget) then return false end
        ranges[#ranges+1]={r,i0,i1,j0,j1}
      end
    end
    local lo,hi=low,high
    for _,span in ipairs(ranges) do
      local r=span[1]
      for j=span[4],span[5] do for i=span[2],span[3] do
        local h=groundHeight(r,i,j)
        if h and h<cy then lo,hi=min(lo,h),max(hi,h) end
      end end
    end
    if lo==low and hi==high then
      local base=#verts
      for _,span in ipairs(ranges) do
        local r=span[1]
        for j=span[4],span[5] do
          local z0=r.oz+j*TILE
          local start,prev
          for i=span[2],span[3]+1 do
            local h=i<=span[3] and groundHeight(r,i,j) or nil
            if h and h>=cy then h=nil end
            if h and #rs>1 and regionFor(rs,r.ox+(i+.5)*TILE,z0+.5*TILE,0,0)~=r then h=nil end
            if h~=prev then
              if prev then
                local cx,cz=x-kx*prev,z-kz*prev
                local x0,x1=max(start,cx-rx),min(r.ox+i*TILE,cx+rx)
                local a,b=max(z0,cz-rz),min(z0+TILE,cz+rz)
                if x1>x0 and b>a then strip(cx,cz,hx,hz,alpha,ca,sa,prev,x0,a,x1,b) end
              end
              start,prev=r.ox+i*TILE,h
            end
          end
        end
      end
      rs.tileBudget=rs.tileBudget-total
      return true,#verts>base
    end
    low,high=lo,hi
  end
  return false
end

local function receive(c,rs,x,z,hx,hz,kx,kz,alpha,angle)
  if alpha<=.002 then return end
  local px,pz,y,low,high=project(c,rs,x,z,hx,hz,kx,kz)
  if not px then return end
  local split,painted=stepped(rs,tonumber(c.cy) or 0,x,z,hx,hz,kx,kz,alpha,angle,px,pz,low,high)
  if not split and y then push(px,y,pz,hx,hz,alpha,angle);painted=true end
  if painted then L._patches=L._patches+1 end
end

local function ensureShader()
  if shader then return shader end
  if not (love and love.graphics and love.graphics.newShader) then return nil end
  local ok,s=pcall(love.graphics.newShader,[[
    varying vec4 vColor;
    varying vec2 vShadowLocal;
#ifdef VERTEX
    uniform mat4 vp; attribute vec2 ShadowLocal;
    vec4 position(mat4 transform_projection, vec4 vertex_position){
      vColor=VertexColor; vShadowLocal=ShadowLocal; return vp*vertex_position;
    }
#endif
#ifdef PIXEL
    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc){
      float r=length(vShadowLocal);
      float penumbra=1.0-smoothstep(0.53,1.0,r);
      return vec4(vColor.rgb,vColor.a*penumbra)*color;
    }
#endif
  ]]); if ok then shader=s end; return shader
end
-- Cloud-shadow opacity comes from the same descriptor optical depth/family as
-- celestial extinction.  Thin high ice should barely mark the ground, broken
-- cumulus should make readable moving shade, and deep precipitating decks/storm
-- towers should carry the strongest localized shadow.  Coverage/geometry still
-- comes from the persistent cloud itself; this is only a bounded light weight.
function L.shadowOpticalWeight(c)
  c=c or {}
  local od=max(0,min(1,tonumber(c.opticalDepth) or .34))
  local family=tostring(c.family or c.cloudType or c.layerName or ''):lower()
  local fm=1
  if family=='cirrus' then fm=.18
  elseif family=='cirrostratus' then fm=.30
  elseif family=='cirrocumulus' then fm=.34
  elseif family=='altostratus' then fm=.62
  elseif family=='stratus' then fm=.58
  elseif family=='stratocumulus' then fm=.78
  elseif family=='nimbostratus' then fm=1.02
  elseif family=='cumulonimbus' then fm=1.10 end
  return max(.08,min(1.15,(.20+.92*od)*fm))
end

-- The projected cloud shadow is a modulation of the SAME receiver sunlight
-- published to weather/terrain surfaces. A weather-preset patch scalar must
-- not independently turn every cloud shadow on or off while clouds remain in
-- world space. Cloud existence, extinction and birth remain per descriptor.
-- The host sun/moon rig owns direction and its low-horizon fade.
function L.shadowTarget(st,ws,rigAlpha)
  if not (type(st)=="table" and type(st.mainLight)=="table" and st.mainLight.kind=="sun") then return 0 end
  -- S166: the regional CelestialEngine.sunLight is *already* cloud-dimmed.
  -- Using it as a second cap on the correctly computed ground receiver would
  -- reintroduce the attenuation we removed upstream. For the PRIVATE unified
  -- receiver only, use the raw astronomical Sun as a hard energy bound.
  local unified=type(ws)=="table" and ws.receiverOpticalUnified==true
  local raw=unified and type(st.sim)=="table" and type(st.sim.sun)=="table"
    and tonumber(st.sim.sun.intensity) or nil
  local sun=clamp01(raw or st.sunLight)
  if sun<=0 then return 0 end
  local receiver=sun
  if type(ws)=="table" and tonumber(ws.receiverSunIntensity) then
    receiver=clamp01(ws.receiverSunIntensity)
    if not unified then
      -- Historical coverage modulation preserved byte-for-byte on the OFF path.
      local cover=clamp01(ws.cloudShadowFactor or 0)
      receiver=receiver*(.85+.15*cover)
    end
  end
  receiver=min(sun,receiver)
  local rig=clamp01(rigAlpha)
  local gate=clamp01((rig-.012)/.18)
  gate=gate*gate*(3-2*gate)
  return clamp01(receiver*gate)
end
-- Test counterpart of the inexpensive native-shader penumbra curve.
function L.shadowPenumbra(u,v)
  local r=sqrt((tonumber(u) or 0)^2+(tonumber(v) or 0)^2)
  local t=clamp01((r-.53)/.47)
  return 1-t*t*(3-2*t)
end

function L.advanceShadowStrength(target,dt)
  target=clamp01(target)
  dt=max(0,min(tonumber(dt) or (1/60),.25))
  if L._shadowStrength==nil then L._shadowStrength=target end
  -- Weather/cloud optical changes should not flash full-frame shade on and
  -- off. Sun and world-lighting state themselves remain authoritative; this
  -- merely eases the inexpensive projected cloud penumbra over ~0.5 s.
  local f=1-exp(-dt/.48)
  L._shadowStrength=L._shadowStrength+(target-L._shadowStrength)*f
  L._targetStrength=target
  return L._shadowStrength
end

-- V360 Pass367: ground-shadow recipients cannot be selected by the order of
-- transient cloud rendering descriptors. Prefer world footprints that overlap
-- CURRENT terrain, then use stable physical cloud identity as a tie-breaker.
-- This intentionally does not key shadows to camera yaw, pitch, screen pixels
-- or a new weather controller. Bounded selection avoids extra draw work.
local shadowCandidateScratch={}
local shadowSelectedScratch={}
local function shadowIdentity(c)
  local owner=c._s559Owner
  if c._frontCloud~=true and type(owner)=='table' and owner.id then
    return 's:'..tostring(owner.id)..':'..tostring(owner.seed or '')
  end
  -- V360: the same visual puff/genome key may appear in TWO StormCells with
  -- identical seeds. Always prefix the physical owner before the puff key.
  if c._frontVolumeOwnerKey~=nil and c._frontPuffKey~=nil then
    return 'f:'..tostring(c._frontVolumeOwnerKey)..':'..tostring(c._frontPuffKey)
  end
  if c._frontPuffKey~=nil then return 'f:'..tostring(c._frontPuffKey) end
  if c._frontVolumeOwnerKey~=nil then
    return 'v:'..tostring(c._frontVolumeOwnerKey)..':'..tostring(c._frontCompositeLayer or '')
      ..':'..tostring(c.ix or '')..':'..tostring(c.iz or '')
  end
  return 'a:'..tostring(c.ix or '')..':'..tostring(c.iz or '')
    ..':'..tostring(c.genomeFormationSeed or 0)
end
local function shadowFootprint(c,kx,kz)
  local cy=tonumber(c.cy) or 0
  local sx=(tonumber(c.cx) or 0)+kx*cy
  local sz=(tonumber(c.cz) or 0)+kz*cy
  local bx=max(TILE,min(132,tonumber(c._bodySx) or (tonumber(c.spanX) or 50)*1.22))
  local bz=max(TILE,min(106,tonumber(c._bodySz) or (tonumber(c.spanZ) or 36)*1.18))
  return sx,sz,bx,bz
end
-- S5 EXPERIMENT / research gate. Front storm volumes use a physical world
-- macro field with kilometer-scale offsets. The ordinary cloud shadow selector
-- clips its coarse _bodySx/_bodySz to 132/106 world units, so front owners
-- whose true material reaches the map can be falsely excluded BEFORE their
-- full-size cloud shadow cards are considered. Reuse only the EXISTING author-
-- keyed macro cards from CinematicAtmos; keep the ordinary 2D/3D cloud path
-- unchanged. No player/camera coordinates or new weather/Director owner.
local function frontMacroIntersectsGround(c,rs,kx,kz)
  if rs.frontHits and rs.frontHits[c] then return true end
  local C=root('CinematicAtmos')
  if not (C and type(C._cloudShadowMacro)=='function') then
    local x,z,bx,bz=shadowFootprint(c,kx,kz)
    return project(c,rs,x,z,bx*2,bz*2,kx,kz,true) ~= nil
  end
  local ok=pcall(C._cloudShadowMacro,c)
  if not ok then return false end
  local macro=c._shadowMacro
  local count=math.min(5,tonumber(c._shadowMacroN) or 0)
  if type(macro)~='table' or count<1 then
    local x,z,bx,bz=shadowFootprint(c,kx,kz)
    return project(c,rs,x,z,bx*2,bz*2,kx,kz,true) ~= nil
  end
  local sx,sz=shadowFootprint(c,kx,kz)
  -- S7: _cloudShadowMacro stores WORLD offsets. Puff geometry does not
  -- rotate them by c.angle, so a Fronts shadow must not do it either.
  for j=1,count do
    local q=macro[j]
    if type(q)=='table' then
      local ox,oz=tonumber(q[1]) or 0,tonumber(q[2]) or 0
      local px,pz=sx+ox,sz+oz
      local hx=max(TILE,tonumber(q[3]) or TILE)
      local hz=max(TILE,tonumber(q[4]) or TILE)
      local x,z=project(c,rs,px,pz,hx,hz,kx,kz,true)
      if x then
        if rs.frontHits then rs.frontHits[c]={x,z} end
        return true
      end
    end
  end
  return false
end

-- Exactly the physical-intersection predicate used by S5 selector, exposed for
-- independent synthetic/real-source QA. No side effects beyond cached macro.
L._frontMacroIntersectsGroundForTest=frontMacroIntersectsGround

-- Pop only as many ranks as required. The heap preserves the existing
-- strength-first, stable physical identity ordering without sorting all
-- visible and remote casters every draw.
local function higher(a,b)
  if a.score~=b.score then return a.score>b.score end
  return a.key<b.key
end
local function sift(queue,i,n)
  local entry=queue[i]
  while i*2<=n do
    local child=i*2
    if child<n and higher(queue[child+1],queue[child]) then child=child+1 end
    if not higher(queue[child],entry) then break end
    queue[i]=queue[child]
    i=child
  end
  queue[i]=entry
end

function L.pickCloudShadowCandidates(clouds,rs,kx,kz,limit)
  local queue,count=shadowCandidateScratch,0
  for i=#shadowSelectedScratch,1,-1 do shadowSelectedScratch[i]=nil end
  limit=max(0,floor(tonumber(limit) or 18))
  if limit==0 then return shadowSelectedScratch end
  kx,kz=tonumber(kx) or 0,tonumber(kz) or 0
  -- Rank using only optical and geometry inputs. Test terrain in that same
  -- order until the limit is filled. Lower ranks never displace a valid hit.
  for _,c in ipairs(clouds or {}) do
    if type(c)=='table' then
      local a=clamp01(c.fadeAlpha==nil and 1 or c.fadeAlpha)
      local x,z,bx,bz=shadowFootprint(c,tonumber(kx) or 0,tonumber(kz) or 0)
      local valid=a>.001 and x==x and z==z and abs(x)<1e9 and abs(z)<1e9
      if valid then
        local optical=L.shadowOpticalWeight(c)
        local strength=a*optical
        -- Coarse optical priority is physical, not presentation order. Prefer
        -- substantial cloud shadow bodies over remote tiny ice wisps. First 18
        -- was otherwise able to hide EVERY relevant cloud when lists churned.
        local score=floor((strength*(0.55+0.45*min(1,(bx*bz)/4500)))*4096+0.5)
        count=count+1
        local record=queue[count] or {}
        record.cloud,record.key,record.score=c,shadowIdentity(c),score
        queue[count]=record
      end
    end
  end
  for i=#queue,count+1,-1 do queue[i]=nil end
  for i=floor(count/2),1,-1 do sift(queue,i,count) end
  while count>0 do
    local c=queue[1].cloud
    queue[1],queue[count]=queue[count],queue[1]
    count=count-1
    if count>1 then sift(queue,1,count) end
    local x,z,bx,bz=shadowFootprint(c,kx,kz)
    local hit=(c._frontCloud==true and frontMacroIntersectsGround(c,rs or {},kx,kz))
      or (c._frontCloud~=true and project(c,rs or {},x,z,bx*2,bz*2,kx,kz,true))
    if hit then
      shadowSelectedScratch[#shadowSelectedScratch+1]=c
      if #shadowSelectedScratch>=limit then break end
    end
  end
  for i=1,#queue do queue[i].cloud=nil end
  return shadowSelectedScratch
end

-- V361 Pass369: source order is now stable, but top-18 score crossings are
-- still hard switches. Keep the same 18 PRIMARY world-footprint candidates;
-- blend a maximum of TWO still-present outgoing owners for a brief interval.
-- This is a renderer-only optical handoff, not a second cloud/Director owner.
-- The state is keyed by persistent physical identity, never camera coordinates.
local shadowDrawMemory={}
local shadowDrawInitialized=false
local shadowDrawScratch={}
function L.resetCloudShadowDrawContinuity()
  currentHeights={}
  for k in pairs(shadowDrawMemory) do shadowDrawMemory[k]=nil end
  for i=#shadowDrawScratch,1,-1 do shadowDrawScratch[i]=nil end
  shadowDrawInitialized=false
  L._shadowOutgoing=0;L._shadowSelectionKeys=''
end
function L.transitionCloudShadowDraw(selected,clouds,rs,kx,kz,dt)
  for i=#shadowDrawScratch,1,-1 do shadowDrawScratch[i]=nil end
  dt=tonumber(dt) or (1/60)
  if dt<0 then L.resetCloudShadowDrawContinuity();dt=0 end
  dt=max(0,min(.25,dt))
  -- Time-domain transition uses the SAME bounded renderer frame delta as the
  -- sun penumbra. No frame-count or wall-time assumptions, no camera input.
  local ease=1-exp(-dt/.38)
  local active,live,selectedSet={},{},{}
  for _,c in ipairs(selected or {}) do selectedSet[c]=true end
  local function updateProjectedPosition(m,c)
    local x,z,bx,bz=shadowFootprint(c,kx,kz)
    local hit=rs and rs.frontHits and rs.frontHits[c]
    if hit then x,z=hit[1],hit[2]
    elseif c._frontCloud==true or c._s559Owner then
      local px,pz=project(c,rs or {},x,z,bx*2,bz*2,kx,kz,true)
      if px then x,z=px,pz end
    end
    -- A persistent cloud ID should advect, not teleport its cast shadow. A
    -- huge world jump or solar shear discontinuity restarts presentation at
    -- low opacity instead of moving a fully dark patch instantaneously.
    local allowed=max(128,bx*2,bz*2)
    local jumped=m.x~=nil and ((x-m.x)*(x-m.x)+(z-m.z)*(z-m.z)>allowed*allowed)
    m.x,m.z=x,z
    return jumped
  end
  for i=1,#(clouds or {}) do
    local c=clouds[i]
    if type(c)=='table' and not selectedSet[c] then
      local k=shadowIdentity(c)
      if shadowDrawMemory[k] then
        local x,z,bx,bz=shadowFootprint(c,kx,kz)
        local valid=clamp01(c.fadeAlpha==nil and 1 or c.fadeAlpha)>.001
          and x==x and z==z and abs(x)<1e9 and abs(z)<1e9
        local stillInRegion=valid and ((c._frontCloud==true)
          and frontMacroIntersectsGround(c,rs or {},kx,kz)
          or ((c._frontCloud~=true) and project(c,rs or {},x,z,bx*2,bz*2,kx,kz,true)))
        if stillInRegion then live[k]=c end
      end
    end
  end
  for i=1,#(selected or {}) do
    local c=selected[i]
    if type(c)=='table' then
      local k=shadowIdentity(c)
      if not active[k] then
        active[k]=true
        local m=shadowDrawMemory[k]
        if not m then m={weight=shadowDrawInitialized and 0 or 1} end
        if updateProjectedPosition(m,c) then m.weight=0 end
        m.cloud=c;m.weight=m.weight+(1-m.weight)*ease
        shadowDrawMemory[k]=m
        shadowDrawScratch[#shadowDrawScratch+1]={cloud=c,weight=m.weight,key=k}
      end
    end
  end
  local departed={}
  for k,m in pairs(shadowDrawMemory) do
    if not active[k] then
      if live[k] then
        if updateProjectedPosition(m,live[k]) then
          shadowDrawMemory[k]=nil
        else
          m.cloud=live[k]
          m.weight=m.weight*(1-ease)
          if m.weight>.018 then departed[#departed+1]={cloud=m.cloud,weight=m.weight,key=k}
          else shadowDrawMemory[k]=nil end
        end
      else shadowDrawMemory[k]=nil end
    end
  end
  table.sort(departed,function(a,b)
    if a.weight~=b.weight then return a.weight>b.weight end
    return a.key<b.key
  end)
  for i=1,min(2,#departed) do shadowDrawScratch[#shadowDrawScratch+1]=departed[i] end
  -- Hard cap resource lifetime even when dozens of near-tied candidates swap.
  for i=3,#departed do shadowDrawMemory[departed[i].key]=nil end
  L._shadowOutgoing=min(2,#departed)
  local keys={}
  for k in pairs(active) do keys[#keys+1]=k end
  table.sort(keys)
  L._shadowSelectionKeys=table.concat(keys,'|')
  shadowDrawInitialized=true
  return shadowDrawScratch
end

-- This terrain mesh is shared with the ordinary patch fallback. Invalidate
-- before ANY overwrite, including a failed attempt or a change of capacity.
local terrain676,work676=nil,{}
local function upload()
  terrain676=nil
  local n=#verts; if n<3 then return nil end
  if not mesh or cap<n then
    local nextCap=floor(n*1.35)+48
    local ok,m=pcall(love.graphics.newMesh,FMT,nextCap,"triangles","stream")
    if not ok or not m then return nil end
    if mesh and mesh.release then pcall(mesh.release,mesh) end
    mesh,cap=m,nextCap
  end
  local ok=pcall(mesh.setVertices,mesh,verts,1,n)
  if not ok then return nil end
  if not pcall(mesh.setDrawRange,mesh,1,n) then return nil end
  return mesh
end

-- S672. At a cliff the same light ray can pass through several terrain
-- elevations. Intersect each visible opaque surface with the descriptor's
-- macro field. The camera supplies the receiver only. Ranking, placement and
-- handoff stay in world space and never read visibility from previous frames.
local depthShader,depthMesh,depthFailure
local beamBody=[[
  vec2 ray=world.xz+world.y*shear;
  float total=0., owner=0.;
  for(int i=0;i<100;i++) {
    if(i>=beamCount) break;
    vec4 b=beams[i];
    // A negative optical depth starts a new physical owner. Overlapping
    // approximations of one body never stack like independent cloud decks.
    if(b.w<0.) {total+=owner;owner=0.;}
    if(world.y>=b.z) continue;
    vec2 d=ray-b.xy;
    vec4 a=axes[i];
    vec2 p=vec2(dot(d,a.xy),dot(d,a.zw));
    float r2=dot(p,p);
    if(r2<1.) owner=max(owner,abs(b.w)*(1.-smoothstep(.53,1.,sqrt(r2))));
  }
  if(total+owner<=0.) discard;
  // Modulate RGB only. Preserve alpha, and reserve the ambient/lunar
  // contribution even for arbitrarily many overlapping casters.
  vec3 gain=vec3(1.-share*(1.-exp(-total-owner)));
  #ifndef LOVE_GAMMA_CORRECT
    gain=linearToGammaPrecise(gain);
  #endif
  return vec4(gain,1.);
}
#endif
]]
local depthSource=[[#pragma language glsl3
#ifdef VERTEX
vec4 position(mat4 transform_projection, vec4 p) { return vec4(p.xy,0.,1.); }
#endif
#ifdef PIXEL
uniform Image sceneDepth;
uniform vec2 imageSize, shear;
uniform mat4 clipToWorld;
uniform vec3 curve;
uniform float sunShare;
uniform int beamCount;
uniform vec4 beams[100], axes[100];
vec4 effect(vec4 color,Image source,vec2 tc,vec2 sc) {
  vec2 uv=(floor(sc)+.5)/imageSize;
  float depth=Texel(sceneDepth,uv).r;
  if (depth>=.9999999) discard;
  vec4 h=clipToWorld*vec4(uv*2.-1.,depth*2.-1.,1.);
  if (!(h.w>1.e-7)) discard;
  vec3 world=h.xyz/h.w;
  vec2 cd=world.xz-curve.xy;
  world.y+=dot(cd,cd)*max(curve.z,0.);
  float share=sunShare;
]]..beamBody
-- A non-readable depth attachment still provides the ordinary hardware
-- depth test. Submit each ground cell once, then evaluate the same optical
-- integral as the scene-depth pass at the interpolated world position.
local terrainShader,terrainFailure
local terrainFragment=[[
#ifdef PIXEL
#ifdef FAR_TEST
uniform Image nearRuns;
uniform vec2 pixels;
#endif
uniform vec2 shear;
uniform vec3 support;
uniform float sunShare;
uniform int beamCount;
uniform vec4 beams[100], axes[100];
vec4 effect(vec4 color,Image source,vec2 tc,vec2 sc) {
#ifdef FAR_TEST
  float run=Texel(nearRuns,(floor(sc)+.5)/pixels).r;
  if(abs(run-runID)>.25) discard;
#endif
  vec3 world=terrainPoint;
  vec2 edge=abs(world.xz-support.xy);
  float fade=1.-smoothstep(support.z-32.,support.z,max(edge.x,edge.y));
  if(fade<=0.) discard;
  float share=sunShare*fade;
]]..beamBody
local terrainSource=[[#pragma language glsl3
varying vec3 terrainPoint;
uniform vec3 curve;
#ifdef VERTEX
uniform mat4 vp;
vec4 position(mat4 transform_projection, vec4 p) {
  terrainPoint=p.xyz;
  vec2 cd=p.xz-curve.xy;
  p.y+=.10-dot(cd,cd)*max(curve.z,0.);
  return vp*p;
}
#endif
]]..terrainFragment
-- TEST266 owns a depth renderbuffer. Never try to sample, clear or write
-- that attachment. Instead bracket each terrain run with two hardware depth
-- tests. First store the ID of an eligible near face in a private R16F colour
-- target. Only that same run may shade, and only when its far face is behind
-- a real receiver. Sky (cleared depth 1) cannot pass the strict far test.
local proof,proofShader,bandShader,proofFailure
local bandVertex=[[
varying vec3 terrainPoint;
flat varying float runID;
uniform vec3 curve;
#ifdef VERTEX
uniform mat4 vp;
attribute vec2 ShadowLocal;
#ifdef FAR_TEST
uniform vec3 viewer;
#endif
vec4 position(mat4 transform_projection, vec4 p) {
  terrainPoint=p.xyz;
  runID=ShadowLocal.x;
  vec2 cd=p.xz-curve.xy;
  p.y+=.10-dot(cd,cd)*max(curve.z,0.);
  vec4 clip=vp*p;
#ifdef FAR_TEST
  // Keep exactly the same coverage. Offset only clip depth, along the
  // view ray. Include recessed water (groundAt returns zero there), bias
  // and curvature interpolation. Bound the allowance at grazing angles.
  vec3 ray=p.xyz-viewer;
  float stepSize=min(2.65/max(abs(ray.y),.001),24./max(length(ray),.001));
  vec4 farPoint=clip+vp*vec4(ray*stepSize,0.);
  float dz=abs(farPoint.z*clip.w/max(farPoint.w,.0001)-clip.z);
  if(abs(vp[0][3])+abs(vp[1][3])+abs(vp[2][3])<.0001) dz=abs(vp[1][2])*2.65;
  if(clip.w>0.) clip.z=min(clip.w,clip.z+dz);
#endif
  return clip;
}
#endif
]]
local proofSource=[[#pragma language glsl3
]]..bandVertex..[[
#ifdef PIXEL
vec4 effect(vec4 color,Image source,vec2 tc,vec2 sc) {
  return vec4(runID,0.,0.,1.);
}
#endif
]]
local bandSource=[[#pragma language glsl3
#define FAR_TEST
]]..bandVertex..terrainFragment
-- An idle shader still holds its sampler. Disconnect the large run-ID
-- attachment while keeping the linked program warm across cloud toggles.
-- A real mark must succeed before this shader can draw again.
local idleRuns723
local function unbindRuns723()
  if not idleRuns723 then
    idleRuns723=love.graphics.newCanvas(1,1,{format='r16f',dpiscale=1,readable=true})
  end
  bandShader:send('nearRuns',idleRuns723)
end
function L.releaseTerrainProof()
  if proof then
    if bandShader and (proofFailure or not pcall(unbindRuns723)) then
      pcall(bandShader.release,bandShader);bandShader=nil
    end
    pcall(proof.release,proof);proof=nil
  end
end
local function guardTerrain(g,v)
  if proofFailure or not (v.canvas and v.depthReadable and not v.depthReadable()) then return end
  local bound=g.getCanvas()
  if type(bound)~='table' or bound[2] then return end
  local c,d=bound[1],bound.depthstencil
  if type(c)=='table' then c=c[1] end
  if type(d)=='table' then d=d[1] end
  if not (c and c==v.canvas() and d and d.isReadable and not d:isReadable() and
     d:getFormat():sub(1,5)=='depth' and c:getMSAA()==0 and d:getMSAA()==0) then return end
  if d:getFormat()=='depth16' then return end -- a narrow band can quantize away
  local m=v.vp
  if (abs(m[13])+abs(m[14])+abs(m[15])>.0001) and not v.eye then return end
  local stencil=g.getStencilTest()
  if stencil and stencil~='always' then return end
  local w,h=c:getPixelDimensions()
  local dw,dh=d:getPixelDimensions()
  if w~=dw or h~=dh or w*h>8388608 then return end
  if not proofShader then proofShader=g.newShader(proofSource) end
  if proof and (proof:getPixelWidth()~=w or proof:getPixelHeight()~=h) then L.releaseTerrainProof() end
  if not bandShader then bandShader=g.newShader(bandSource) end
  if not proof then
    proof=g.newCanvas(w,h,{format='r16f',dpiscale=1,readable=true})
    proof:setFilter('nearest','nearest')
  end
  return {bound=bound,depth=d,size={w,h}}
end
local function markTerrain(g,v,geometry,guard)
  proofShader:send('vp','row',v.vp)
  proofShader:send('curve',{v.curveX or 0,v.curveZ or 0,v.curveK or 0})
  g.setCanvas({proof,depthstencil=guard.depth})
  g.setColorMask(true,true,true,true)
  g.clear(0,0,0,0,false,false)
  g.setBlendMode('replace','premultiplied')
  g.setMeshCullMode('none')
  g.setDepthMode('lequal',false)
  g.setShader(proofShader)
  g.draw(geometry)
end
-- The support window contains the same tile centres until a grid crossing.
-- Retain only region indices and local coordinates. Resolve every sample
-- against the current region objects, including replacement maps of equal size.
local cells={layout={},region={},x={},z={}}
local function locateCells(ix,iz,rs)
  local layout=cells.layout
  local same=cells.ix==ix and cells.iz==iz and cells.count==#rs
  for i=1,#rs do
    local r,n=rs[i],4*i
    if layout[n-3]~=r.ox or layout[n-2]~=r.oz or layout[n-1]~=r.w or layout[n]~=r.h then
      same=false
      layout[n-3],layout[n-2],layout[n-1],layout[n]=r.ox,r.oz,r.w,r.h
    end
  end
  if same then return end
  local at=0
  for j=iz-12,iz+12 do
    for i=ix-12,ix+12 do
      local r,x,z=regionFor(rs,i*TILE+8,j*TILE+8,0,0)
      at=at+1
      cells.region[at],cells.x[at],cells.z[at]=r and r.index or 0,x or 0,z or 0
    end
  end
  cells.ix,cells.iz,cells.count=ix,iz,#rs
end
local function prepareTerrain(g,v,rs)
  -- The support window bounds geometry only. Cloud positions, owner ranking
  -- and solar shear do not depend on the window. A two-cell taper hides its
  -- moving boundary. Native maps and neighbour offsets are cell aligned.
  local fx,fz=v.curveX or rs[1].w*TILE*.5,v.curveZ or rs[1].h*TILE*.5
  local ix,iz=floor(fx/TILE),floor(fz/TILE)
  local curved=(v.curveK or 0)>0
  local cached=terrain676
  local same=cached and cached.ix==ix and cached.iz==iz and cached.curved==curved
  -- Keep the host's usual height sampling and revision policy. In particular,
  -- an unversioned map can change at any time. Only geometry is reusable.
  locateCells(ix,iz,rs)
  local ymin,ymax=math.huge,-math.huge
  for at=1,625 do
    local r=rs[cells.region[at]]
    local h=r and groundHeight(r,cells.x[at],cells.z[at]) or false
    work676[at]=h
    if h then ymin,ymax=min(ymin,h),max(ymax,h) end
    if same and cached.heights[at]~=h then same=false end
  end
  if same then
    L._terrainCount676=cached.count
    return mesh,{fx,fz,12*TILE},ymin,ymax
  end
  local at=0
  for j=iz-12,iz+12 do
    local z=j*TILE
    local start,last
    for i=ix-12,ix+13 do
      local x=i*TILE
      local h
      if i<=ix+12 then
        at=at+1
        h=work676[at] or nil
      end
      -- Curved receivers need their individual tile corners. Flat terrain
      -- can combine consecutive runs, including at connected map seams.
      if h~=last or curved then
        if last then
          local n=#verts
          local id=n/6+1 -- 1..625 is exact in R16F
          vertex(n+1,start,last,z,1,id,0);vertex(n+2,x,last,z,1,id,0);vertex(n+3,x,last,z+TILE,1,id,0)
          vertex(n+4,start,last,z,1,id,0);vertex(n+5,x,last,z+TILE,1,id,0);vertex(n+6,start,last,z+TILE,1,id,0)
        end
        start,last=x,h
      end
    end
  end
  local m=upload()
  if m then
    L._terrainCount676=#verts
    terrain676={ix=ix,iz=iz,curved=curved,count=#verts,heights=work676}
    work676=cached and cached.heights or {}
  end
  return m,{fx,fz,12*TILE},ymin,ymax
end

local function invert(m)
  -- Invert once per frame in CPU double precision, row-major like host VP.
  local rows={}
  for i=1,4 do
    local r={};rows[i]=r
    for j=1,4 do r[j]=m[4*i-4+j];r[j+4]=i==j and 1 or 0 end
  end
  for i=1,4 do
    local k=i
    for j=i+1,4 do if abs(rows[j][i])>abs(rows[k][i]) then k=j end end
    rows[i],rows[k]=rows[k],rows[i]
    local p=rows[i];local d=p[i]
    if abs(d)<1e-12 then return nil end
    for j=i,8 do p[j]=p[j]/d end
    for j=1,4 do if j~=i then
      local r=rows[j];local f=r[i]
      for a=i,8 do r[a]=r[a]-p[a]*f end
    end end
  end
  local out={}
  for i=1,4 do for j=5,8 do
    local v=rows[i][j];if not (abs(v)<1e15) then return nil end
    out[#out+1]=v
  end end
  return out
end
local function useBeams(ws,selected)
  if not (ws and ws._s662Cloud and #selected>0) then return end
  for i=1,#selected do
    local c=selected[i].cloud
    if not (c._frontCloud==true or c._frontsBackground==true or c._s559Owner) then return end
  end
  return true
end
local function depthContext(v)
  if not v.depthReadable or depthFailure then return end
  -- The bound stencil (if in use) cannot be detached for depth sampling.
  local stencil=love.graphics.getStencilTest and love.graphics.getStencilTest()
  if stencil and stencil~='always' then return end
  local access=root('WetShieldDepth602')
  local ctx=access and access.context and access.context(love.graphics,v)
  if not ctx or ctx.bound[2] then return end
  ctx.inverse=invert(v.vp)
  if ctx.inverse then return ctx end
end
local function prepareDepth(g)
  if not depthShader then depthShader=g.newShader(depthSource) end
  if not depthMesh then
    depthMesh=g.newMesh({{-1,-1,0,0,1,1,1,1},{3,-1,1,0,1,1,1,1},{-1,3,0,1,1,1,1,1}},'triangles','static')
  end
end
-- At most 20 owners with five lobes each. Separate the sorted view from
-- storage so fallback sorting never aliases records or retains clouds.
local records,beamList,beams,axes={},{},{},{}
-- Clip only the final GPU packet. The terrain shader fades to zero outside
-- its support square. Shift that square over the full range of submitted
-- ground heights, including negative terrain. Scene depth has no such bound.
-- Keep the original owner order and mark the first *surviving* beam per owner.
local function beamPackets723(list,support,ymin,ymax,kx,kz)
  local x0,x1,z0,z1
  if support then
    local pad=support[3]+1
    x0=support[1]-pad+min(kx*ymin,kx*ymax)
    x1=support[1]+pad+max(kx*ymin,kx*ymax)
    z0=support[2]-pad+min(kz*ymin,kz*ymax)
    z1=support[2]+pad+max(kz*ymin,kz*ymax)
  end
  table.sort(list,function(a,b)
    if a.owner~=b.owner then return a.owner<b.owner end
    return a.order<b.order
  end)
  local previous,n=nil,0
  for _,q in ipairs(list) do
    local radius=max(q.hx,q.hz)
    if not support or (q.cy>=ymin and q.x+radius>=x0 and q.x-radius<=x1 and q.z+radius>=z0 and q.z-radius<=z1) then
      n=n+1
      local ca,sa=math.cos(q.angle),math.sin(q.angle)
      local tau=-math.log(1-min(.46,q.alpha))
      local b,a=beams[n],axes[n]
      if not b then b,a={},{};beams[n],axes[n]=b,a end
      b[1],b[2],b[3],b[4]=q.x,q.z,q.cy,previous==q.owner and tau or -tau
      a[1],a[2],a[3],a[4]=ca/q.hx,-sa/q.hx,sa/q.hz,ca/q.hz
      previous=q.owner
    end
  end
  return n
end
local function renderDepth(v,ws,ctx,list,kx,kz,strength,rs)
  local g=love.graphics
  local geometry,support,sh,guard,ymin,ymax
  if ctx then
    local ready,why=pcall(prepareDepth,g)
    if not ready then depthFailure=tostring(why);return false,depthFailure end
    geometry,sh=depthMesh,depthShader
  else
    local ready,m,window,lo,hi=pcall(prepareTerrain,g,v,rs)
    if not ready then return false,tostring(m) end
    if not m then return false,'no terrain mesh' end
    geometry,sh,support,ymin,ymax=m,terrainShader,window,lo,hi
    local worked,permit=pcall(guardTerrain,g,v)
    if not worked then
      proofFailure=tostring(permit);L.releaseTerrainProof()
    elseif permit then
      local saved,errorPush=pcall(g.push,'all')
      if not saved then return false,tostring(errorPush) end
      local marked,why=pcall(markTerrain,g,v,m,permit)
      local restored,err=pcall(g.pop)
      if not restored then
        pcall(g.setCanvas,permit.bound)
        return false,tostring(err),true
      end
      if marked then guard,sh=permit,bandShader
      else proofFailure=tostring(why);L.releaseTerrainProof() end
    end
    -- The normal depth24 path uses the band shader. Compile the unguarded
    -- receiver only if a device or a rejected proof pass actually needs it.
    if not sh then
      if terrainFailure then return false,terrainFailure end
      local compiled,result=pcall(g.newShader,terrainSource)
      if not compiled or not result then
        terrainFailure=tostring(result)
        return false,terrainFailure
      end
      terrainShader,sh=result,result
    end
  end
  local count=beamPackets723(list,support,ymin,ymax,kx,kz)
  if count==0 then return true end
  local share=strength/max(1,strength+max(0,tonumber(ws.receiverAmbientIntensity) or 0)
    +max(0,tonumber(ws.receiverMoonIntensity) or 0))
  local pushed,submitted=false,false
  local ok,err=pcall(function()
    if ctx then sh:send('clipToWorld','row',ctx.inverse)
    else sh:send('vp','row',v.vp);sh:send('support',support) end
    if guard then
      sh:send('nearRuns',proof);sh:send('pixels',guard.size)
      sh:send('viewer',v.eye or {0,1,0})
    end
    sh:send('shear',{kx,kz})
    sh:send('curve',{v.curveX or 0,v.curveZ or 0,v.curveK or 0})
    sh:send('sunShare',share)
    sh:send('beams',unpack(beams,1,count));sh:send('axes',unpack(axes,1,count));sh:send('beamCount',count)
    g.push('all');pushed=true
    if ctx then
      g.setCanvas(ctx.colour) -- detach native depth before sampling it
      g.setDepthMode()
      sh:send('sceneDepth',ctx.depth);sh:send('imageSize',ctx.size)
    else g.setDepthMode(guard and 'greater' or 'lequal',false) end
    g.setMeshCullMode('none')
    g.setBlendMode('multiply','premultiplied')
    g.setShader(sh);submitted=true;g.draw(geometry)
  end)
  if pushed then
    local restored,problem=pcall(g.pop)
    if not restored then
      if ctx then pcall(g.setCanvas,ctx.bound) end
      return false,tostring(problem),true
    end
  end
  if not ok then
    if guard and not submitted then
      -- A rejected sampler or blend/depth state cannot touch scene colour
      -- before submission. Retry the S672 receiver with the guard disabled.
      proofFailure=tostring(err);L.releaseTerrainProof()
      for j=#verts,1,-1 do verts[j]=nil end
      return renderDepth(v,ws,nil,list,kx,kz,strength,rs)
    end
    return false,tostring(err),submitted
  end
  L._terrainProof=guard~=nil
  L._sunShare=share
  return true
end

function L.draw(Voxel3D,frame,clouds,map,neighbors)
  L._receiver,L._depthReason,L._sunShare='inactive',nil,0
  L._terrainProof=false
  L._drawn,L._patches=0,0
  for i=#verts,1,-1 do verts[i]=nil end
  if not (Voxel3D and Voxel3D.vp and map and type(clouds)=="table") then return false end
  -- Standard 3D shades the whole sky through observeCloudField. It has
  -- no individual footprints, so skip terrain queries and sorting.
  if clouds._sheet then
    if shadowDrawInitialized or next(currentHeights) then L.resetCloudShadowDrawContinuity() end
    if proof then L.releaseTerrainProof() end
    L._shadowStrength,L._targetStrength,L._shadowSource=nil,0,"none"
    return false
  end
  local E=root("CelestialEngine"); local st=E and E.state and E.state()
  local WL=root("WeatherLightingState")
  local ws=WL and WL.peek and WL.peek() or nil
  local kx,kz,rigAlpha=0,0,0
  if E and E.shadowRig then
    local a,b,c=E.shadowRig()
    kx,kz,rigAlpha=tonumber(a) or 0,tonumber(b) or 0,tonumber(c) or 0
  end
  local isSun=st and st.mainLight and st.mainLight.kind=="sun"
  local target=L.shadowTarget(st,ws,rigAlpha)
  local strength=L.advanceShadowStrength(target,frame and frame.shadowDelta)
  L._shadowSource=isSun and "sun" or (st and st.mainLight and st.mainLight.kind or "none")
  if isSun then
    L._sunKX,L._sunKZ=kx,kz
  elseif L._sunKX~=nil then
    -- During twilight keep the fading solar cloud shade under its OLD solar
    -- shear; never sweep it across the terrain along the moon's opposite ray.
    kx,kz=L._sunKX,L._sunKZ
  end
  L._lastKX,L._lastKZ=kx,kz
  if strength<=.002 then L.releaseTerrainProof();L.resetCloudShadowDrawContinuity();return false end
  local rs=regions(map,neighbors); if #rs==0 then L.resetCloudShadowDrawContinuity();return false end
  local selected=L.pickCloudShadowCandidates(clouds,rs,kx,kz,18)
  local blended=L.transitionCloudShadowDraw(selected,clouds,rs,kx,kz,frame and frame.shadowDelta)
  local list=useBeams(ws,blended) and beamList
  if list then for i=#list,1,-1 do list[i]=nil end end
  local ctx=list and depthContext(Voxel3D)
  if proof and (ctx or not (ws and ws._s662Cloud)) then L.releaseTerrainProof() end
  local slot,owner
  local function offer(c,x,z,hx,hz,fade,optical,slotBlend,factor,angle)
    local cardAlpha=min(.46,strength*fade*optical*slotBlend*factor)
    if not list then
      receive(c,rs,x,z,hx,hz,kx,kz,cardAlpha,angle)
    elseif cardAlpha>0 then
      local i=#list+1
      local q=records[i]
      if not q then q={};records[i]=q end
      q.slot,q.cy,q.x,q.z,q.hx,q.hz=slot,tonumber(c.cy) or 0,x,z,hx,hz
      q.alpha,q.cardAlpha,q.angle,q.owner,q.order=fade*optical*slotBlend*factor,cardAlpha,angle,owner,i
      list[i]=q
    end
  end
  -- The renderer's macro cache is an identity-owned shape description. Build
  -- it for ACTUALLY selected shadows rather than an arbitrary list prefix.
  local C=root("CinematicAtmos")
  for i=1,#blended do
    local c=blended[i].cloud
    local slotBlend=blended[i].weight
    if C and type(C._cloudShadowMacro)=='function' then pcall(C._cloudShadowMacro,c) end
    if list then
      slot=i
      owner=c._frontCloud==true and c._frontVolumeOwnerKey and
        ('front:'..tostring(c._frontVolumeOwnerKey)) or shadowIdentity(c)
    end
    local sx,sz,bodyX,bodyZ=shadowFootprint(c,kx,kz)
    local fade=math.max(0,math.min(1,c.fadeAlpha or 1))
    local optical=L.shadowOpticalWeight(c)
    local angle=tonumber(c.angle) or 0
    local ca,sa=math.cos(angle),math.sin(angle)
    -- V94: use the same compact macro masses prepared from the actual cloud
    -- genome/puff field. Fall back to one broad body only if an older caller did
    -- not provide the macro cache. This adds no render pass and keeps <=5 tiles.
    local macro=c._shadowMacro;local mn=tonumber(c._shadowMacroN) or 0
    if type(macro)=='table' and mn>0 then
      for j=1,math.min(mn,5) do
        local q=macro[j]
        -- Pooled descriptors can transiently carry an old macro count before
        -- their compact cache is rebuilt. Skip a hole instead of faulting the
        -- whole lighting frame. The producer self-heals the cache next query.
        if type(q)=='table' then
          local ox,oz=tonumber(q[1]) or 0,tonumber(q[2]) or 0
          -- S7 Fronts: the renderer's source catalogue positions the puff
          -- at (c.cx+ox,c.cz+oz), not R(-angle)*(ox,oz). Ordinary clouds
          -- retain the previous rotated shadow-card behavior exactly.
          local px,pz
          if c._frontCloud==true then px,pz=sx+ox,sz+oz
          else px,pz=sx+ox*ca+oz*sa,sz-ox*sa+oz*ca end
          local hx=max(TILE,tonumber(q[3]) or bodyX*.45)
          local hz=max(TILE,tonumber(q[4]) or bodyZ*.42)
          local weight=tonumber(q[5]) or 1
          offer(c,px,pz,hx,hz,fade,optical,slotBlend,.12+.16*weight,c._frontCloud==true and 0 or angle)
        end
      end
    else
      local hx,hz=bodyX*.58,bodyZ*.56
      offer(c,sx,sz,hx,hz,fade,optical,slotBlend,.24,angle)
    end
  end
  if list and #list>0 then
    if ctx then
      local ok,reason,submitted=renderDepth(Voxel3D,ws,ctx,list,kx,kz,strength)
      if ok then
        L._receiver,L._patches,L._drawn='scene-depth',#list,3
        return true
      end
      L._depthReason=reason
      if submitted then return false end -- no ambiguous double submission
    end
    local ok,reason,submitted=renderDepth(Voxel3D,ws,nil,list,kx,kz,strength,rs)
    if ok then
      L._receiver,L._patches,L._drawn='terrain-beams',#list,L._terrainCount676
      return true
    end
    L._depthReason=L._depthReason or reason
    if submitted then return false end
    for i=#verts,1,-1 do verts[i]=nil end
    table.sort(list,function(a,b) return a.order<b.order end)
    for _,q in ipairs(list) do
      receive(blended[q.slot].cloud,rs,q.x,q.z,q.hx,q.hz,kx,kz,q.cardAlpha,q.angle)
    end
  end
  L._receiver='terrain'
  local sh=ensureShader(); local m=sh and upload(); if not m then return false end
  local prev; pcall(function() prev={love.graphics.getBlendMode()} end)
  pcall(love.graphics.setBlendMode,"alpha","alphamultiply")
  local began=Voxel3D.beginEffect and Voxel3D.beginEffect(sh)
  if not began then pcall(love.graphics.setShader,sh); pcall(love.graphics.setDepthMode,"lequal",false) end
  if not pcall(sh.send,sh,"vp","row",Voxel3D.vp) then pcall(sh.send,sh,"vp",Voxel3D.vp) end
  pcall(love.graphics.setColor,1,1,1,1); pcall(love.graphics.draw,m)
  if Voxel3D.endEffect then pcall(Voxel3D.endEffect) else pcall(love.graphics.setShader) end
  pcall(love.graphics.setDepthMode,"lequal",true); if prev then pcall(love.graphics.setBlendMode,prev[1],prev[2]) end
  L._drawn=#verts; return true
end
function L.status()
  -- Read-only instrumentation to differentiate projected CLOUD penumbrae
  -- from the independently cached HOST terrain/tree/building shadow map.
  return {patches=L._patches,vertices=L._drawn,cloudShadowStrength=L._shadowStrength or 0,
    terrainProof=L._terrainProof,proofReason=proofFailure,
    receiver=L._receiver,depthReason=L._depthReason or depthFailure,solarShare=L._sunShare,
    cloudShadowTarget=L._targetStrength or 0,lightSource=L._shadowSource,
    solarShearX=L._lastKX,solarShearZ=L._lastKZ,
    shadowOutgoing=L._shadowOutgoing or 0,selectedShadowOwners=L._shadowSelectionKeys or ''}
end
return L
