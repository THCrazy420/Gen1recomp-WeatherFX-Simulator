-- Weather FX 8.1.34: connected flat-world hydrosphere + voxel void-water authority.
--
-- Cartridge water classification stays authoritative for gameplay/shorelines.
-- This module observes the exact visible voxel maps, stitches adjacent water
-- cells across map connections into coherent bodies, drives wind/rain/tide/ice
-- state, and narrowly allows walking only on genuinely load-bearing ice.
-- No mountains, slopes, or orographic assumptions exist here: water is a
-- horizontal flat-world surface whose local character comes from body size,
-- exposure, weather, season and the moon.
local V = ...
local mod = V.mod
local W = {
  TILE=16,
  LOAD_BEARING=0.90,
  THAW_HOLD=0.91,
  -- 8.5.3: any visible ice means the surface is mechanically locked. Wave/tide
  -- motion resumes only after ice reaches zero, then eases in from rest.
  FULLY_THAWED_EPS=1e-6,
  WAVE_RESUME_SECONDS=0.85,
  MAX_RIPPLES=64,
  OBSERVATION_TTL=0.75,
  -- Authored cartridge cells retain independent winter state through map streaming.
  -- Synthetic void and host-only water NEVER acquires walking/Surf authority.
  SPATIAL_ICE_TICK=0.20, SPATIAL_ICE_MAX_CELLS_PER_TICK=16384,
  -- 8.5.5 WIP: thaw is deliberately slower than the older rapid breakup so
  -- lakes spend meaningful time in a mixed, navigable crack/channel state.
  THAW_RATE_SCALE=0.12,
  -- Protect the full player footprint while walking on load-bearing ice. Near a
  -- tile edge this intentionally covers both supporting cells; ice may continue
  -- freezing underfoot, but it cannot melt until the walker has stepped clear.
  OCCUPIED_ICE_RADIUS=0.58,
  -- Non-load-bearing remnants remain optically visible as broken/slushy ice for
  -- several local stages while already-open water channels retain Surf authority.
  THAW_VISUAL_MIN=0.045, THAW_VISUAL_STAGES=32,
  bodies={}, voidBodies={}, hostBodies={}, renderBodies={}, outerSea=nil, bodyByCell={}, bodyByMapCell={}, _voidByCell={}, _hostByTile={}, ripples={}, serial=0, topologySerial=0,
  observed=false, observationAge=1e9, player=nil, playerBody=nil,
  windX=1, windZ=0, windStrength=0, rain=0, snow=0, moonPhase=0, tidePhase=0,
  _hookInstalled=false, _topologyKey=nil, _mapWaterCache=setmetatable({}, {__mode="k"}), _hostTileShape=nil,
  _voxelWaterHost={id="unknown",outerRange=32768,voidRingWorld=96,drawWater=false},
  visualIce=0, visualTemp=6, visualWaveResume=1,
  _cellState={}, _cellStateCount=0, _persistSerial=0, MAX_STORED_CELLS=16384,
  -- Monotonic hydrosphere age survives map invalidation/streaming. Per-cell
  -- thaw stamps use this clock so A->B->A can never restart a melt timer.
  _thermalAge=0, visualThawActive=false, visualThawRate=nil, visualThermalStamp=0,
}

local floor,abs,max,min,sqrt,sin,cos,pi=math.floor,math.abs,math.max,math.min,math.sqrt,math.sin,math.cos,math.pi
local TAU=pi*2
-- These sibling modules are stable for this Weather FX instance. Resolve each
-- lazily and retain successful handles instead of paying protected require
-- overhead every hydrosphere tick. A missing dependency stays nil and is
-- retried later, preserving late-load/fail-open behavior.
local _Settings,_CelestialSim,_TimeOfDay,_WindEngine,_Microclimate,_Types
-- Gen1Recomp owns the player-facing VOID FILL option. Voxel Realism turns the
-- WATER choice into a synthetic 3-block apron around the CURRENT map. Keep this
-- engine handle separate from Weather FX modules so a late host load still
-- retries safely.
local _TileRenderer,_BorderFill,_GameVersion
local function tileRenderer()
  if _TileRenderer then return _TileRenderer end
  local ok,m=pcall(require,"src.render.TileRenderer")
  if ok and m then _TileRenderer=m;return m end
  return nil
end
local function borderFill()
  if _BorderFill then return _BorderFill end
  local ok,m=pcall(require,"src.world.gen2.BorderFill")
  if ok and m then _BorderFill=m;return m end
  return nil
end
local function hostGeneration()
  if _GameVersion==false then return nil end
  if not _GameVersion then
    local ok,m=pcall(require,"src.core.GameVersion")
    if not ok or not m then _GameVersion=false;return nil end
    _GameVersion=m
  end
  local g=_GameVersion and _GameVersion.generation
  if type(g)~="function" then return nil end
  local ok,v=pcall(g)
  return ok and tonumber(v) or nil
end
local function cached(cur,name)
  if cur then return cur end
  local ok,m=pcall(V.require,name);if ok and m then return m end
  return nil
end
local function settingScale(name,default)
  _Settings=cached(_Settings,"Settings")
  local fn=_Settings and _Settings[name]
  if type(fn)=="function" then local ok,v=pcall(fn);if ok and tonumber(v) then return tonumber(v) end end
  return tonumber(default) or 1
end
local function clamp(v,a,b) v=tonumber(v) or 0;if v<a then return a elseif v>b then return b end return v end
local function smooth(t) t=clamp(t,0,1);return t*t*(3-2*t) end
local function mapDims(map)
  if not map then return 0,0 end
  local w,h=tonumber(map.widthCells),tonumber(map.heightCells)
  if (not w or w<=0) and map.def then local q=tonumber(map.def.width);if q and q>0 then w=q*2 end end
  if (not h or h<=0) and map.def then local q=tonumber(map.def.height);if q and q>0 then h=q*2 end end
  return max(0,floor(w or 0)),max(0,floor(h or 0))
end
local function cellKey(x,z) return tostring(x)..":"..tostring(z) end
local function mapIdentity(map)
  if not map then return "nil" end
  local d=map.def
  return tostring(map.id or (d and (d.id or d.name)) or map)
end
local function identityKey(map,cx,cz) return mapIdentity(map)..":"..tostring(cx)..":"..tostring(cz) end
local function worldCell(ox,oz,cx,cz)
  -- Gen1Recomp neighbour offsets are exact world pixels. Round rather than
  -- truncating so negative connected maps stitch at the same seam as positive.
  local gx=floor(((tonumber(ox) or 0)+cx*W.TILE)/W.TILE + 0.5)
  local gz=floor(((tonumber(oz) or 0)+cz*W.TILE)/W.TILE + 0.5)
  return gx,gz
end

local function greedyRects(cells,tileSize)
  tileSize=tonumber(tileSize) or W.TILE
  local mask={};local n=0
  for _,c in ipairs(cells) do mask[cellKey(c.gx,c.gz)]=true end
  local used={};local rows={}
  for _,c in ipairs(cells) do rows[c.gz]=rows[c.gz] or {};rows[c.gz][#rows[c.gz]+1]=c.gx end
  local zs={};for z in pairs(rows) do zs[#zs+1]=z end;table.sort(zs)
  for _,z in ipairs(zs) do table.sort(rows[z]) end
  local out={}
  for _,z in ipairs(zs) do
    for _,x in ipairs(rows[z]) do
      local k=cellKey(x,z)
      if mask[k] and not used[k] then
        local x1=x
        while mask[cellKey(x1+1,z)] and not used[cellKey(x1+1,z)] do x1=x1+1 end
        local z1=z
        while true do
          local nz=z1+1;local ok=true
          for xx=x,x1 do local kk=cellKey(xx,nz);if not mask[kk] or used[kk] then ok=false;break end end
          if not ok then break end
          z1=nz
        end
        for zz=z,z1 do for xx=x,x1 do used[cellKey(xx,zz)]=true end end
        out[#out+1]={x0=x*tileSize,z0=z*tileSize,x1=(x1+1)*tileSize,z1=(z1+1)*tileSize,cells=(x1-x+1)*(z1-z+1)}
        n=n+1
      end
    end
  end
  return out
end
W._greedyRects=greedyRects

-- voidWaterCells emits unique cells in ascending (z,x) order, even when
-- neighbors cut holes out of the ring. Consume spans directly in that same
-- order. No sort, second mask, or string keys for probing adjacent cells.
local function apronRects707(cells)
  local rows,out={},{}
  for _,c in ipairs(cells) do
    local row=rows[c.gz]
    if not row then row={};rows[c.gz]=row end
    row[c.gx]=true
  end
  for _,c in ipairs(cells) do
    local x,z=c.gx,c.gz
    local row=rows[z]
    if row[x] then
      local x1,z1=x,z
      while row[x1+1] do x1=x1+1 end
      while rows[z1+1] do
        local nextRow=rows[z1+1]
        local full=true
        for j=x,x1 do if not nextRow[j] then full=false;break end end
        if not full then break end
        z1=z1+1
      end
      for zz=z,z1 do
        local used=rows[zz]
        for xx=x,x1 do used[xx]=nil end
      end
      out[#out+1]={x0=x*W.TILE,z0=z*W.TILE,x1=(x1+1)*W.TILE,z1=(z1+1)*W.TILE,cells=(x1-x+1)*(z1-z+1)}
    end
  end
  return out
end

local function classifyBody704(count,touchesBoundary,minx,maxx,minz,maxz,perimeter)
  local w=max(1,maxx-minx+1);local d=max(1,maxz-minz+1);local short=min(w,d);local long=max(w,d)
  local area=max(1,count);local fill=area/(w*d);local aspect=long/max(1,short)
  local kind
  if aspect>=2.35 and short<=4 and area>=6 then kind="RIVER"
  elseif touchesBoundary and area>=64 and short>=4 then kind="SEA"
  elseif area>=24 or short>=4 then kind="LAKE"
  else kind="POND" end
  local flowX,flowZ=0,0
  if kind=="RIVER" then if w>=d then flowX=1 else flowZ=1 end end
  local rapidness=0
  if kind=="RIVER" then rapidness=clamp(0.34+(aspect-2.0)*0.12+(4-short)*0.12+(1-fill)*0.18,0.35,1) end
  return {kind=kind,widthCells=w,depthCells=d,aspect=aspect,fill=fill,perimeter=perimeter,flowX=flowX,flowZ=flowZ,rapidness=rapidness,
    minGX=minx,maxGX=maxx,minGZ=minz,maxGZ=maxz}
end
local function bodyMorphology(cells,touchesBoundary)
  local minx,maxx,minz,maxz=1e9,-1e9,1e9,-1e9
  local set={}
  for _,c in ipairs(cells) do
    minx,maxx=min(minx,c.gx),max(maxx,c.gx);minz,maxz=min(minz,c.gz),max(maxz,c.gz)
    set[cellKey(c.gx,c.gz)]=true
  end
  local perimeter=0
  for _,c in ipairs(cells) do
    if not set[cellKey(c.gx-1,c.gz)] then perimeter=perimeter+1 end
    if not set[cellKey(c.gx+1,c.gz)] then perimeter=perimeter+1 end
    if not set[cellKey(c.gx,c.gz-1)] then perimeter=perimeter+1 end
    if not set[cellKey(c.gx,c.gz+1)] then perimeter=perimeter+1 end
  end
  return classifyBody704(#cells,touchesBoundary,minx,maxx,minz,maxz,perimeter)
end
W._bodyMorphology=bodyMorphology

-- Use one temporary row-major grid for all cold geometry work on a dense
-- cartridge body. A one-cell nil border allows four-way probes, including
-- on seams at negative world coordinates. We return the same public string
-- keys, rectangle order and shoreline distances as the general builder.
local function mappedBody704(cells,boundary)
  if #cells<48 then return end
  local minx,maxx,minz,maxz=1e9,-1e9,1e9,-1e9
  for _,c in ipairs(cells) do
    minx,maxx=min(minx,c.gx),max(maxx,c.gx)
    minz,maxz=min(minz,c.gz),max(maxz,c.gz)
  end
  local w,h=maxx-minx+1,maxz-minz+1
  if w*h>32768 or w*h>#cells*5 then return end
  local stride=w+2
  local grid={}
  for z=1,h do
    for i=z*stride+1,z*stride+w do grid[i]=false end
  end
  -- false denotes unvisited land, zero denotes water.
  for _,c in ipairs(cells) do grid[(c.gz-minz+1)*stride+c.gx-minx+1]=0 end
  local perimeter=0
  for _,c in ipairs(cells) do
    local k=(c.gz-minz+1)*stride+c.gx-minx+1
    if not grid[k-1] then perimeter=perimeter+1 end
    if not grid[k+1] then perimeter=perimeter+1 end
    if not grid[k-stride] then perimeter=perimeter+1 end
    if not grid[k+stride] then perimeter=perimeter+1 end
  end
  local morph=classifyBody704(#cells,boundary,minx,maxx,minz,maxz,perimeter)
  local land,dist=0,nil
  if (morph.kind=='SEA' or morph.kind=='LAKE') and w>=3 and h>=3 and w*h-#cells>=8 then
    local offsets={-1,1,-stride,stride}
    local queue={}
    for z=2,h-1 do for i=z*stride+2,z*stride+w-1 do
      if grid[i]==false then
        local count,head,touches=1,1,false
        grid[i]=-1;queue[1]=i
        while head<=count do
          local k=queue[head];head=head+1
          for d=1,4 do
            local n=k+offsets[d]
            if grid[n]==false then
              grid[n]=-1;count=count+1;queue[count]=n
            elseif grid[n]==nil then touches=true end
          end
        end
        if not touches and count>=8 then
          land=land+count
          for j=1,count do grid[queue[j]]=-2 end
        end
      end
    end end
    if land>0 then
      -- Flood only through water. Bias the distance by one so unvisited
      -- water remains a distinct state until all shorelines are seeded.
      local count,head=0,1
      for _,c in ipairs(cells) do
        local i=(c.gz-minz+1)*stride+c.gx-minx+1
        if grid[i-1]==-2 or grid[i+1]==-2 or grid[i-stride]==-2 or grid[i+stride]==-2 then
          grid[i]=1;count=count+1;queue[count]=i
        end
      end
      while head<=count do
        local k=queue[head];head=head+1
        for d=1,4 do
          local n=k+offsets[d]
          if grid[n]==0 then grid[n]=grid[k]+1;count=count+1;queue[count]=n end
        end
      end
      dist={}
      for _,c in ipairs(cells) do
        local depth=grid[(c.gz-minz+1)*stride+c.gx-minx+1]
        if depth>0 then dist[cellKey(c.gx,c.gz)]=depth-1 end
      end
    end
    -- Clear land labels for the greedy rectangle pass.
    for z=1,h do for i=z*stride+1,z*stride+w do
      if grid[i] and grid[i]<0 then grid[i]=false end
    end end
  end
  local rects={}
  for z=1,h do for x=1,w do
    local k=z*stride+x
    if grid[k] then
      local nx,nz=x,z
      while grid[z*stride+nx+1] do nx=nx+1 end
      while nz<h do
        local row=(nz+1)*stride
        local full=true
        for j=row+x,row+nx do if not grid[j] then full=false;break end end
        if not full then break end
        nz=nz+1
      end
      for zz=z,nz do for j=zz*stride+x,zz*stride+nx do grid[j]=false end end
      rects[#rects+1]={x0=(minx+x-1)*W.TILE,z0=(minz+z-1)*W.TILE,
        x1=(minx+nx)*W.TILE,z1=(minz+nz)*W.TILE,cells=(nx-x+1)*(nz-z+1)}
    end
  end end
  return {morph=morph,rects=rects,dist=dist,land=land}
end

local function compileBodyInvariants(b,layout)
  if not b then return nil end
  local area=max(1,tonumber(b.area) or 1)
  local sizeScale=clamp((sqrt(area)-1)/10,0,1)
  local kind=tostring(b.kind or "POND")
  b._inertia=clamp(0.45+sqrt(area)*0.11,0.55,3.2)
  b._sizeScale=sizeScale
  b._tideScale=(0.05+0.95*sizeScale)*(b.touchesBoundary and 1 or 0.35+0.45*sizeScale)
  b._calm=(kind=="SEA" and (0.42+0.22*sizeScale)) or (kind=="LAKE" and (0.34+0.20*sizeScale))
    or (kind=="RIVER" and (0.22+0.10*sizeScale)) or (0.14+0.12*sizeScale)
  b._windGain=(kind=="SEA" and 1.05) or (kind=="LAKE" and 0.92) or (kind=="RIVER" and 0.62) or 0.42
  b._exposure=b.touchesBoundary and 1 or (0.55+0.45*sizeScale)
  -- Broad fetch/open-water scale. This deliberately follows the connected
  -- body's OUTER extent rather than every tiny internal land hole, so a 2-3
  -- tile dock/platform cannot calm an otherwise open sea.
  b._fetchNear=(kind=="SEA" and 2.0) or (kind=="LAKE" and 1.5) or 1.0
  b._fetchFull=(kind=="SEA" and max(5,min(14,sqrt(area)*.34))) or
    (kind=="LAKE" and max(3,min(9,sqrt(area)*.26))) or
    (kind=="RIVER" and max(2,min(5,sqrt(area)*.18))) or 2

  -- Broad fetch must distinguish a tiny offshore platform from genuine land.
  -- The old 8.5.6 draft ignored every internal hole so a large island could
  -- leave ocean-scale swell touching its beach. Compile only ENCLOSED land
  -- components here: 1-7 cells remain dock/rock/platform-scale and affect local
  -- foam only; >=8 cells become a substantial island coastline for broad fetch.
  -- Outer shoreline remains the cheap bounding-distance path below. This is a
  -- topology-time calculation, never a per-frame flood fill.
  if layout then
    b._fetchIslandDist=layout.dist
    b._fetchIslandLandCells=layout.land
    return b
  end
  b._fetchIslandDist=nil;b._fetchIslandLandCells=0
  if (kind=="SEA" or kind=="LAKE") and b.cells and #b.cells>0 and b.minGX and b.maxGX and b.minGZ and b.maxGZ then
    local minx,maxx,minz,maxz=b.minGX,b.maxGX,b.minGZ,b.maxGZ
    local bw,bh=maxx-minx+1,maxz-minz+1
    -- Protect pathological/synthetic giant rectangles; they retain the proven
    -- outer-fetch behavior instead of allocating a huge temporary topology grid.
    if bw>=3 and bh>=3 and bw*bh<=32768 then
      local water,seen={},{}
      for _,c in ipairs(b.cells) do water[cellKey(c.gx,c.gz)]=true end
      local island={}
      for z=minz+1,maxz-1 do for x=minx+1,maxx-1 do
        local start=cellKey(x,z)
        if not water[start] and not seen[start] then
          local qx,qz={x},{z};local head=1;seen[start]=true;local comp={};local touches=false
          while qx[head] do
            local cx,cz=qx[head],qz[head];head=head+1;comp[#comp+1]={cx,cz}
            if cx<=minx or cx>=maxx or cz<=minz or cz>=maxz then touches=true end
            local n={{cx-1,cz},{cx+1,cz},{cx,cz-1},{cx,cz+1}}
            for i=1,4 do local nx,nz=n[i][1],n[i][2]
              if nx>=minx and nx<=maxx and nz>=minz and nz<=maxz then
                local k=cellKey(nx,nz)
                if not water[k] and not seen[k] then seen[k]=true;qx[#qx+1]=nx;qz[#qz+1]=nz end
              end
            end
          end
          if not touches and #comp>=8 then
            for _,c in ipairs(comp) do island[cellKey(c[1],c[2])]=true end
            b._fetchIslandLandCells=b._fetchIslandLandCells+#comp
          end
        end
      end end
      if b._fetchIslandLandCells>0 then
        -- Multi-source water-cell distance to substantial internal land. This
        -- is cached per body so every wave vertex samples O(1), not O(island).
        local dist,queue={},{};local head=1
        for _,c in ipairs(b.cells) do
          local x,z=c.gx,c.gz;local adjacent=island[cellKey(x-1,z)] or island[cellKey(x+1,z)] or island[cellKey(x,z-1)] or island[cellKey(x,z+1)]
          if adjacent then local k=cellKey(x,z);dist[k]=0;queue[#queue+1]={x,z} end
        end
        while queue[head] do
          local c=queue[head];head=head+1;local x,z=c[1],c[2];local d0=dist[cellKey(x,z)] or 0
          local n={{x-1,z},{x+1,z},{x,z-1},{x,z+1}}
          for i=1,4 do local nx,nz=n[i][1],n[i][2];local k=cellKey(nx,nz)
            if water[k] and dist[k]==nil then dist[k]=d0+1;queue[#queue+1]={nx,nz} end
          end
        end
        b._fetchIslandDist=dist
      end
    end
  end
  return b
end
W._compileBodyInvariants=compileBodyInvariants

-- Common curve for live lookups and the stationary vertex batch below.
local function fetchCurve710(d,near,span,river)
  local q=smooth((d-near)/span)
  if river then q=q*.28 end
  return clamp(q,0,1)
end

-- 0 near substantial outer shoreline -> 1 in genuinely open water. Internal
-- holes/platforms are intentionally ignored; local shore foam still reacts to
-- them, but they do not collapse the large-scale wind/wave fetch.
function W.openWaterFactorAt(x,z,b)
  b=b or W.bodyAt(x,z)
  if not b then return 0 end
  if b._fetchFull==nil then compileBodyInvariants(b) end
  local kind=tostring(b.kind or "POND")
  if kind=="POND" then return 0 end
  local minx,maxx,minz,maxz=tonumber(b.minGX),tonumber(b.maxGX),tonumber(b.minGZ),tonumber(b.maxGZ)
  if not (minx and maxx and minz and maxz) then
    -- Older/restored bodies may predate the morphology bounds; derive once.
    minx,maxx,minz,maxz=1e9,-1e9,1e9,-1e9
    for _,c in ipairs(b.cells or {}) do
      local gx,gz=tonumber(c.gx),tonumber(c.gz)
      if gx and gz then minx=min(minx,gx);maxx=max(maxx,gx);minz=min(minz,gz);maxz=max(maxz,gz) end
    end
    if minx==1e9 then return 0 end
    b.minGX,b.maxGX,b.minGZ,b.maxGZ=minx,maxx,minz,maxz
  end
  local gx=(tonumber(x) or 0)/W.TILE-.5;local gz=(tonumber(z) or 0)/W.TILE-.5
  local d=min(gx-minx,maxx-gx,gz-minz,maxz-gz)
  -- Large enclosed islands calm their nearby lee/shore exactly like meaningful
  -- land; tiny 1-7-cell platforms never enter this distance field.
  local islandDist=b._fetchIslandDist
  if islandDist then
    local cx,cz=floor(gx+.5),floor(gz+.5);local di=islandDist[cellKey(cx,cz)]
    if di~=nil then d=min(d,tonumber(di) or d) end
  end
  local a=tonumber(b._fetchNear) or 1.5;local full=max(a+.25,tonumber(b._fetchFull) or 5)
  -- Narrow rivers never become oceanic just because their bounding rectangle is
  -- long; broad lakes/seas can reach the full fetch envelope.
  return fetchCurve710(d,a,full-a,kind=="RIVER")
end


-- Only batch the built-in pure sampler. A modded callback may depend on
-- the per-vertex order, fail on an individual point or change the spectrum.
-- Hoist invariant bounds for ordinary shorelines. Keep islands and older
-- bodies with missing bounds on the full sampler. No sample survives entry.
local nativeFetch706=W.openWaterFactorAt
function W.isNativeFetch707() return W.openWaterFactorAt==nativeFetch706 end
function W.fillFetch706(b,coords,values,base,gain,detail)
  if W.openWaterFactorAt~=nativeFetch706 then return false end
  if b and not b._fetchIslandDist and b._fetchFull~=nil and not getmetatable(b) then
    local x0,x1,z0,z1=tonumber(b.minGX),tonumber(b.maxGX),tonumber(b.minGZ),tonumber(b.maxGZ)
    if x0 and x1 and z0 and z1 then
      local near=tonumber(b._fetchNear) or 1.5
      local span=max(near+.25,tonumber(b._fetchFull) or 5)-near
      local tile,kind=W.TILE,tostring(b.kind or "POND")
      local river=kind=="RIVER"
      if kind=="POND" then
        for i=1,#coords/2 do values[i]=base end
      else
        for i=1,#coords/2 do
          local x,z=coords[i*2-1]/tile-.5,coords[i*2]/tile-.5
          local d=min(x-x0,x1-x,z-z0,z1-z)
          local q=fetchCurve710(d,near,span,river)
          values[i]=base+(gain*q)*detail
        end
      end
      return true
    end
  end
  for i=1,#coords/2 do
    local q=nativeFetch706(coords[i*2-1],coords[i*2],b)
    values[i]=base+(gain*q)*detail
  end
  return true
end

local function signature(cells)
  local keys={};for i,c in ipairs(cells) do keys[i]=c.identity or cellKey(c.gx,c.gz) end;table.sort(keys)
  return table.concat(keys,"|")
end
local function mapRevision(map)
  return tostring(map and (map.revision or map._revision or map.serial or map.version) or "")
end
-- S703. Cache only map-local classification, never bodies, water levels,
-- player state, meshes or live maps. A Cut/block edit can happen without
-- a revision bump on Gen1, so compare the exact layout at every new seam.
-- A return to the same ordered set of regions has the same connected
-- components. Keep only immutable shape data and indices into the unsorted
-- local-cell order. Never hold a map, fish, wave state, or a mesh here.
local atlas703,layouts703,observation707={},{},nil
local function layout703(regions,n)
  if n<24 or n>8192 or #regions>16 then return end
  for _,r in ipairs(regions) do
    if not (r.atlas and r.atlas.cells) then return end
  end
  for i,q in ipairs(layouts703) do
    local hit=q.n==n and #q.inputs==#regions
    if hit then
      for j,r in ipairs(regions) do
        local old=q.inputs[j]
        if old.token~=r.atlas.token or old.x~=r.ox or old.z~=r.oz then hit=false;break end
      end
    end
    if hit then
      table.remove(layouts703,i)
      table.insert(layouts703,1,q)
      return q.groups
    end
  end
  local q={n=n,inputs={},groups={}}
  for i,r in ipairs(regions) do
    q.inputs[i]={token=r.atlas.token,x=r.ox,z=r.oz}
  end
  return nil,q
end
local function saveLayout703(q)
  if #q.groups>256 then return end
  local total=q.n
  for i,old in ipairs(layouts703) do
    total=total+old.n
    if i>=3 or total>16384 then
      for j=#layouts703,i,-1 do layouts703[j]=nil end
      break
    end
  end
  table.insert(layouts703,1,q)
end
local function sameSet703(a,b)
  for k,v in pairs(a) do if b[k]~=v then return false end end
  for k,v in pairs(b) do if a[k]~=v then return false end end
  return true
end
local function copySet703(t)
  local out={}
  for k,v in pairs(t) do out[k]=v end
  return out
end
local function region703(map,w,h,rev)
  local d,ts=map.def,map.tileset
  if not (d and d.blocks and ts and ts.blocks and map.id and map.waterTiles and map.walkable
      and d.width and d.height and w==2*d.width and h==2*d.height and w*h<=16384
      and type(map.tileAt)=="function" and type(map.cellTile)=="function") then return end
  local n=d.width*d.height
  local blocks=d.blocks
  for i,q in ipairs(atlas703) do
    if q.id==map.id then
      table.remove(atlas703,i)
      if q.ts==ts.blocks and q.w==w and q.h==h and q.rev==rev and q.border==d.borderBlock
        and q.tile==map.tileAt and q.cell==map.cellTile and q.block==map.blockAt
        and q.water==map.isWaterCell and q.walk==map.isWalkableCell
        and sameSet703(map.waterTiles,q.waterTiles) and sameSet703(map.walkable,q.walkable) then
        local same=true
        for j=1,n do
          if q.blocks[j]~=blocks[j] then same=false;break end
        end
        if same then
          -- Also detect a replaced or edited tileset block, including borders.
          for id,tiles in pairs(q.patterns) do
            local now=ts.blocks[id+1]
            if not now then same=false;break end
            for k=1,16 do if tiles[k]~=now[k] then same=false;break end end
            if not same then break end
          end
        end
        if same then table.insert(atlas703,1,q);return q end
      end
      break
    end
  end
  local q={token={},id=map.id,ts=ts.blocks,w=w,h=h,rev=rev,border=d.borderBlock,blocks={},patterns={},
    tile=map.tileAt,cell=map.cellTile,block=map.blockAt,water=map.isWaterCell,walk=map.isWalkableCell,
    waterTiles=copySet703(map.waterTiles),walkable=copySet703(map.walkable)}
  for j=1,n+1 do
    local id=blocks[j]
    if j<=n then q.blocks[j]=id else id=d.borderBlock end
    if type(id)~="number" or not ts.blocks[id+1] then return end
    if not q.patterns[id] then
      local tiles={};q.patterns[id]=tiles
      for k=1,16 do tiles[k]=ts.blocks[id+1][k] end
    end
  end
  -- Bound both retained maps and total authored cells for handhelds.
  local count=w*h
  for i=1,#atlas703 do
    local entry=atlas703[i]
    count=count+entry.w*entry.h
    if i>=12 or count>24576 then
      for j=#atlas703,i,-1 do atlas703[j]=nil end
      break
    end
  end
  table.insert(atlas703,1,q)
  return q
end
local function cachedWaterCells(map,r)
  local w,h=mapDims(map);local rev=mapRevision(map);local q=W._mapWaterCache[map]
  local entry=r and region703(map,w,h,rev)
  if entry then
    r.atlas=entry
    if entry.cells then return entry.cells,w,h,true end
  elseif q and q.w==w and q.h==h and q.rev==rev then return q.cells,w,h end
  local cells={}
  if map and type(map.isWaterCell)=="function" then
    local good=true
    for cx=0,w-1 do for cz=0,h-1 do
      local ok,v=pcall(map.isWaterCell,map,cx,cz)
      if ok and v==true then cells[#cells+1]={cx=cx,cz=cz} elseif not ok then good=false end
    end end
    if entry and good then
      for _,c in ipairs(cells) do c.identity=identityKey(map,c.cx,c.cz) end
      entry.cells=cells
    end
  end
  if not entry then W._mapWaterCache[map]={cells=cells,w=w,h=h,rev=rev} end
  return cells,w,h
end
-- Re-entering a streamed shoreline alternates between local and adjacent
-- coordinates. Keep two dense vectors of the exact world keys per verified
-- region, without retaining any map, cell descriptor or thermal state.
-- The atlas already bounds total source area and rejects edited tiles.
local function regionKeys709(r,cells)
  local a=r.atlas
  if not a or a.cells~=cells or #cells<128 or #cells>8192 then return end
  local x,z=r.ox,r.oz
  local q=a.first709
  if q and q.x==x and q.z==z and q.size==W.TILE then return q end
  local prior=a.second709
  if prior and prior.x==x and prior.z==z and prior.size==W.TILE then
    a.second709,a.first709=q,prior
    return prior
  end
  local keys={x=x,z=z,size=W.TILE}
  a.second709,a.first709=q,keys
  return keys
end
-- Publish only renderer capabilities, never host gameplay state. 8.1.39 uses
-- this to make VOID-water presentation host-agnostic: every supported voxel
-- renderer gets the same Weather FX sea, while a host that exposes a wider
-- background/underlay may publish its actual range. Unknown hosts retain the
-- conservative 32K horizon used by the established voxel lineage.
function W.setVoxelWaterHost(info)
  info=type(info)=="table" and info or {}
  local q=W._voxelWaterHost or {}
  q.id=tostring(info.id or q.id or "unknown")
  q.outerRange=max(2048,min(65536,tonumber(info.outerRange) or tonumber(q.outerRange) or 32768))
  q.voidRingWorld=max(W.TILE,min(512,tonumber(info.voidRingWorld) or tonumber(q.voidRingWorld) or 96))
  q.drawWater=info.drawWater==true
  q.worldUnderlay=info.worldUnderlay==true
  -- Renderer fingerprint, not a mod-id alias. Upstream Battle Art 1.10.x and
  -- Voxel Nexus both use BATTLE_ART_VOXEL_FORK; only the former lacks the
  -- _trainSource export while retaining the same structured wave clock/tables.
  q.publicBattleArtWater=info.publicBattleArtWater==true
  -- Voxel Nexus is capability-distinguished from upstream Battle Art by the
  -- structured _trainSource export. Its bundled WaterEngine can also add a
  -- model-space tide inside Water.draw; Weather FX uses this metadata only to
  -- neutralize that duplicate presentation transform during owned draws.
  q.voxelNexusWater=info.voxelNexusWater==true
  q.hostWaterModelTide=info.hostWaterModelTide==true
  W._voxelWaterHost=q
  atlas703,layouts703,observation707={},{},nil
  -- Host capability changes are a presentation topology change. Rebuild the
  -- visual-only apron/outer sea on the next observation, but leave authored
  -- body thermodynamics/collision identities untouched.
  W._topologyKey=nil
  return q
end
function W.voxelWaterHost() return W._voxelWaterHost end

local function outdoorMapDef(def)
  if not def then return false end
  -- Engine modules are deliberately required at CALL time. Gen1 and Gen2 can
  -- install different src.world.Map tables during the same process, and a
  -- file-scope capture previously made Gold outdoor detection permanently use
  -- the Gen1 implementation.
  local ok,Map=pcall(require,"src.world.Map")
  if ok and Map and type(Map.isOutdoor)=="function" then
    local ok2,v=pcall(Map.isOutdoor,def);if ok2 then return v==true end
  end
  -- Fixture/older-engine fallback only. Test the semantic environment rather
  -- than requiring the Gen1 OVERWORLD tileset shape.
  if tostring(def.tileset or ""):upper()=="OVERWORLD" then return true end
  local e=tostring(def.environment or ""):upper()
  return e=="ROUTE" or e=="TOWN" or e=="OUTDOOR" or e=="CITY"
end
local function voidWaterMode(state)
  local map=state and state.map
  if not (map and map.def and outdoorMapDef(map.def)) then return false end
  -- Gen1 and Gen2 expose the same player option through DIFFERENT render
  -- authorities.  In Crystal the Gen1 TileRenderer module still exists in the
  -- process, but it is not the active border renderer; reading its default
  -- "trees" value made Weather FX drop outerSea after every Gen2 map load and
  -- let Battle Art's native far-water plane show through/over the HD sea.
  local gen=hostGeneration()
  if gen==2 then
    local B=borderFill()
    if B then return tostring(B.voidFill or "fade"):lower()=="water" end
    return false
  end
  local T=tileRenderer()
  if T then return tostring(T.voidFill or "trees"):lower()=="water" end
  -- Older/facade test hosts may not publish GameVersion but can expose only
  -- the Gen2 authority.  This fallback never overrides a real Gen1 renderer.
  if gen==nil then
    local B=borderFill()
    if B then return tostring(B.voidFill or "fade"):lower()=="water" end
  end
  return false
end
W._voidWaterMode=voidWaterMode
W._outdoorMapDef=outdoorMapDef

-- Dramatic Shape, Dramaless, Potato Voxel and the Battle-Art/Voxel-Nexus
-- lineage all derive their visible VOID FILL apron from the engine's three
-- 32px border blocks. Keep the default exact 96px semantic ring, but consume a
-- host-published value when a compatible renderer exposes one. This visual body
-- never enters bodyByCell, collision, Surf or gameplay hydrology; visual-only
-- ice follows the visible water's seasonal freeze/thaw state.
local DEFAULT_VOID_RING_WORLD=96
local DEFAULT_OUTER_VOID_RANGE=32768
local function voidRingWorld()
  local q=W._voxelWaterHost or {};return tonumber(q.voidRingWorld) or DEFAULT_VOID_RING_WORLD
end
local function voidRingCells() return max(1,floor(voidRingWorld()/W.TILE+0.5)) end
local function outerVoidRange()
  local q=W._voxelWaterHost or {};return tonumber(q.outerRange) or DEFAULT_OUTER_VOID_RANGE
end
local function voidWaterCells(state,regions)
  if not voidWaterMode(state) then return {} end
  local root=regions and regions[1]
  if not (root and root.map) then return {} end
  local w,h=mapDims(root.map);if w<=0 or h<=0 then return {} end
  local masks={}
  for i=2,#regions do
    local r=regions[i]
    if r and r.map and r.map.def then
      local rw,rh=mapDims(r.map)
      masks[#masks+1]={tonumber(r.ox) or 0,tonumber(r.oz) or 0,(tonumber(r.ox) or 0)+rw*W.TILE,(tonumber(r.oz) or 0)+rh*W.TILE}
    end
  end
  local function masked(x0,z0,x1,z1)
    for _,m in ipairs(masks) do
      if x1>m[1] and x0<m[3] and z1>m[2] and z0<m[4] then return true end
    end
    return false
  end
  local out={}
  local ringCells=voidRingCells()
  for gz=-ringCells,h+ringCells-1 do
    for gx=-ringCells,w+ringCells-1 do
      local inBody=gx>=0 and gz>=0 and gx<w and gz<h
      if not inBody then
        local x0,z0=gx*W.TILE,gz*W.TILE
        if not masked(x0,z0,x0+W.TILE,z0+W.TILE) then
          out[#out+1]={gx=gx,gz=gz,visualOnly=true,voidWater=true}
        end
      end
    end
  end
  return out
end
W._voidWaterCells=voidWaterCells

-- Current Voxel Nexus draws a much larger cosmetic WorldUnderlay beyond the
-- engine's authored three-border-block VOID FILL ring. The finite 96px apron
-- above remains the exact host-semantic replacement. This second descriptor is
-- only presentation metadata for ConnectedWater3D: it is deliberately NOT put
-- into bodyByCell/renderBodies, so it can never become Surf/collision/ice/
-- SnowPack/hydrology authority and cannot accidentally look like authored water
-- to gameplay consumers.
local function outerVoidSea(state,regions,topo)
  if not voidWaterMode(state) then return nil end
  local root=regions and regions[1]
  if not (root and root.map) then return nil end
  local w,h=mapDims(root.map);if w<=0 or h<=0 then return nil end
  local ringWorld=voidRingWorld()
  local holes={{x0=-ringWorld,z0=-ringWorld,x1=w*W.TILE+ringWorld,z1=h*W.TILE+ringWorld,inner=true}}
  for i=2,#regions do
    local r=regions[i]
    if r and r.map then
      local rw,rh=mapDims(r.map);local ox,oz=tonumber(r.ox) or 0,tonumber(r.oz) or 0
      holes[#holes+1]={x0=ox,z0=oz,x1=ox+rw*W.TILE,z1=oz+rh*W.TILE,map=true}
    end
  end
  return {id=-2,signature="__WEATHER_FX_OUTER_VOID_WATER__|"..mapIdentity(root.map).."|"..tostring(topo),
    visualOnly=true,voidWater=true,outerSea=true,kind="SEA",loadBearing=false,ice=0,temp=6,tide=0,wave=0,
    range=outerVoidRange(),innerRing=ringWorld,mapWidth=w*W.TILE,mapHeight=h*W.TILE,
    cx=w*W.TILE*.5,cz=h*W.TILE*.5,holes=holes,area=0,touchesBoundary=true}
end
W._outerVoidSea=outerVoidSea

-- A streamed root/neighbor changes water geometry, NOT the ongoing physical
-- animation. Both synthetic water descriptors are short-lived and rebuilt by
-- observeVoxel(); copying only presentation scalars prevents a one-frame
-- wave/tide collapse while the next hydrosphere tick catches up. Never inherit
-- map/body pointers, signatures, Surf authority, or the old cutout geometry.
local function inheritVoidMotion(body,previous)
  if not (body and previous) then return end
  for _,field in ipairs({"ice","temp","waveResume","tide","wave","waveKind"}) do
    if previous[field]~=nil then body[field]=previous[field] end
  end
  body.presentationFrozen=body.ice>=W.LOAD_BEARING
  body.loadBearing=false
end

-- S707. Compare all the inputs to the canonical topology string without
-- rebuilding region lists and formatting new strings on each observation.
-- The snapshot contains only scalar values, never map or player references.
local function sameRegion707(old,map,ox,oz)
  -- Mirror the text key exactly, including LuaJIT's distinct "-0".
  if not old or old.ox~=tostring(ox) or old.oz~=tostring(oz) then return false end
  local w,h=mapDims(map)
  return old.w==w and old.h==h and old.id==mapIdentity(map) and old.rev==mapRevision(map)
end
local function sameTopology707(state)
  local q,vh=observation707,W._voxelWaterHost
  if not q or q.key~=W._topologyKey or q.tiles~=(not not W._hostTileShape)
    or q.host~=(vh.id or "unknown") or q.nexus~=(not not vh.voxelNexusWater)
    or q.outer~=(vh.outerRange or DEFAULT_OUTER_VOID_RANGE)
    or q.ring~=(vh.voidRingWorld or DEFAULT_VOID_RING_WORLD)
    or not sameRegion707(q[1],state.map,0,0) then return false end
  local n=1
  if state.neighbors then
    for _,nb in ipairs(state.neighbors) do
      if nb and nb.map then
        n=n+1
        if not sameRegion707(q[n],nb.map,tonumber(nb.ox) or 0,tonumber(nb.oy or nb.oz) or 0) then return false end
      end
    end
  end
  return n==#q and q.water==voidWaterMode(state)
end

local function topologyKey(regions,state,ordinary)
  local snapshot=ordinary and {}
  local t={}
  for i,r in ipairs(regions) do
    local w,h=mapDims(r.map);r.w,r.h=w,h
    local id,rev=mapIdentity(r.map),mapRevision(r.map)
    local ox,oz=tostring(r.ox),tostring(r.oz)
    t[i]=table.concat({id,ox,oz,tostring(w),tostring(h),rev},"@")
    if snapshot then snapshot[i]={id=id,rev=rev,w=w,h=h,ox=ox,oz=oz} end
  end
  local water=voidWaterMode(state)
  t[#t+1]="void="..(water and "water" or "native")
  t[#t+1]="hostTiles="..(W._hostTileShape and "1" or "0")
  local vh=W._voxelWaterHost or {}
  t[#t+1]="voxelWater="..tostring(vh.id or "unknown")..":"..tostring(vh.outerRange or DEFAULT_OUTER_VOID_RANGE)..":"..tostring(vh.voidRingWorld or DEFAULT_VOID_RING_WORLD)
    ..":"..(vh.voxelNexusWater and "nexus" or (vh.publicBattleArtWater and "public" or "generic"))
  local key=table.concat(t,"|")
  if snapshot then
    snapshot.key,snapshot.water,snapshot.tiles=key,water,not not W._hostTileShape
    snapshot.host,snapshot.nexus=vh.id or "unknown",not not vh.voxelNexusWater
    snapshot.outer,snapshot.ring=vh.outerRange or DEFAULT_OUTER_VOID_RANGE,vh.voidRingWorld or DEFAULT_VOID_RING_WORLD
  end
  observation707=snapshot
  return key
end
-- Voxel Realism resolves presentation at 8x8 tile granularity while cartridge
-- collision water is 16x16-cell authority. A blocked cell can therefore still
-- contain authored water art that the host legitimately emits into its water
-- mesh. 8.1.35 only scanned map:isWaterCell(), so those exact tile fragments
-- could fall through to a legacy host-water appearance. Capture ONLY the extra
-- host-semantic water tiles here as presentation-only bodies; gameplay remains
-- exclusively on the 16px cartridge hydrology above.
local function extras703(r,shapes,tileShape)
  local entry=r.atlas
  if not (entry and entry.cells and r.ox%16==0 and r.oz%16==0) then return end
  if entry.extra and entry.shapes==shapes and entry.at==tileShape.at then return entry.extra end
  -- Every tile of a full gameplay water cell is excluded by the existing
  -- coverage mask. Only classify the remaining art, including half shores.
  local occupied,extra={},{}
  local w,h=entry.w,entry.h
  for _,c in ipairs(entry.cells) do occupied[c.cz*w+c.cx]=true end
  for ty=0,h*2-1 do
    local row=floor(ty/2)*w
    for tx=0,w*2-1 do
      if not occupied[row+floor(tx/2)] then
        local ok,tile=pcall(r.map.tileAt,r.map,tx,ty)
        if not ok then return end
        if tile~=nil then
          local valid,shape=pcall(tileShape.at,r.map,shapes,tile,tx,ty)
          if not valid then return end
          if type(shape)=="table" and tostring(shape.class or ""):lower()=="water" then
            extra[#extra+1]=tx;extra[#extra+1]=ty
          end
        end
      end
    end
  end
  entry.extra,entry.shapes,entry.at=extra,shapes,tileShape.at
  return extra
end
local function hostVisualWaterBodies(regions,gameplayCells,tileShape,gameplayBy)
  if not (tileShape and type(tileShape.forMap)=="function" and type(tileShape.at)=="function") then return {} end
  -- A half-size art tile on an integer tile boundary belongs to exactly
  -- one 16px gameplay cell. Reuse the index instead of expanding each wet
  -- cell into four string keys. Fractional custom offsets use the old mask.
  if gameplayBy then
    for _,r in ipairs(regions) do
      if r.ox%8~=0 or r.oz%8~=0 then gameplayBy=nil;break end
    end
  end
  local covered8={}
  if not gameplayBy then
    for _,c in ipairs(gameplayCells or {}) do
      local bx,bz=c.gx*2,c.gz*2
      covered8[cellKey(bx,bz)]=true;covered8[cellKey(bx+1,bz)]=true
      covered8[cellKey(bx,bz+1)]=true;covered8[cellKey(bx+1,bz+1)]=true
    end
  end
  local function covered(k,x,z)
    if gameplayBy then return gameplayBy[cellKey(floor(x/2),floor(z/2))] end
    return covered8[k]
  end
  local tiles,by={},{}
  for _,r in ipairs(regions or {}) do
    local map=r.map;local w,h=mapDims(map)
    if map and w>0 and h>0 and type(map.tileAt)=="function" then
      local okS,shapes=pcall(tileShape.forMap,map)
      if okS and type(shapes)=="table" then
        local extra=extras703(r,shapes,tileShape)
        if extra then
          for i=1,#extra,2 do
            local tx,ty=extra[i],extra[i+1]
            local gx,gz=r.ox/8+tx,r.oz/8+ty
            local k=cellKey(gx,gz)
            if not covered(k,gx,gz) and not by[k] then
              local c={gx=gx,gz=gz,map=map,tx=tx,tz=ty,region=r,identity=mapIdentity(map)..":tile:"..tx..":"..ty}
              by[k]=c;tiles[#tiles+1]=c
            end
          end
        else
          for ty=0,h*2-1 do for tx=0,w*2-1 do
            local okT,tile=pcall(map.tileAt,map,tx,ty)
            if okT and tile~=nil then
              local okA,shape=pcall(tileShape.at,map,shapes,tile,tx,ty)
              if okA and type(shape)=="table" and tostring(shape.class or ""):lower()=="water" then
                local gx=floor(((tonumber(r.ox) or 0)+tx*8)/8+0.5)
                local gz=floor(((tonumber(r.oz) or 0)+ty*8)/8+0.5)
                local k=cellKey(gx,gz)
                if not covered(k,gx,gz) and not by[k] then
                  local c={gx=gx,gz=gz,map=map,tx=tx,tz=ty,region=r,identity=mapIdentity(map)..":tile:"..tx..":"..ty}
                  by[k]=c;tiles[#tiles+1]=c
                end
              end
            end
          end end
        end
      end
    end
  end
  local seen,bodies={},{}
  table.sort(tiles,function(a,b) return a.gz==b.gz and a.gx<b.gx or a.gz<b.gz end)
  for _,seed in ipairs(tiles) do
    local sk=cellKey(seed.gx,seed.gz)
    if not seen[sk] then
      local q={seed};seen[sk]=true;local qi=1;local cc={};local boundary=false
      while q[qi] do
        local c=q[qi];qi=qi+1;cc[#cc+1]=c
        local r=c.region;local w,h=mapDims(r and r.map)
        if c.tx==0 or c.tz==0 or c.tx==w*2-1 or c.tz==h*2-1 then boundary=true end
        local k=cellKey(c.gx+1,c.gz);local nc=by[k];if nc and not seen[k] then seen[k]=true;q[#q+1]=nc end
        k=cellKey(c.gx-1,c.gz);nc=by[k];if nc and not seen[k] then seen[k]=true;q[#q+1]=nc end
        k=cellKey(c.gx,c.gz+1);nc=by[k];if nc and not seen[k] then seen[k]=true;q[#q+1]=nc end
        k=cellKey(c.gx,c.gz-1);nc=by[k];if nc and not seen[k] then seen[k]=true;q[#q+1]=nc end
      end
      local minx,maxx,minz,maxz=1e9,-1e9,1e9,-1e9;local sx,sz=0,0
      for _,c in ipairs(cc) do minx,maxx=min(minx,c.gx),max(maxx,c.gx);minz,maxz=min(minz,c.gz),max(maxz,c.gz);sx=sx+c.gx*8+4;sz=sz+c.gz*8+4 end
      local tw,td=maxx-minx+1,maxz-minz+1;local short,long=min(tw,td),max(tw,td);local area16=#cc*0.25;local aspect=long/max(1,short)
      local kind=(aspect>=2.35 and short<=8 and #cc>=12 and "RIVER") or (boundary and #cc>=256 and "SEA") or (#cc>=96 and "LAKE") or "POND"
      local fx,fz=0,0;if kind=="RIVER" then if tw>=td then fx=1 else fz=1 end end
      local sig="__HOST_WATER_8PX__|"..signature(cc)
      local body={id=-1000-#bodies,signature=sig,cells=cc,rects=greedyRects(cc,8),cellSize=8,area=area16,touchesBoundary=boundary,
        visualOnly=true,hostWater=true,ice=W.visualIce or 0,temp=W.visualTemp or 6,rippleClock=0,tide=0,wave=0,loadBearing=false,presentationFrozen=false,
        kind=kind,widthCells=tw*.5,depthCells=td*.5,aspect=aspect,fill=1,perimeter=0,flowX=fx,flowZ=fz,rapidness=(kind=="RIVER" and .55 or 0),cx=sx/#cc,cz=sz/#cc}
      bodies[#bodies+1]=compileBodyInvariants(body)
    end
  end
  return bodies
end
W._hostVisualWaterBodies=hostVisualWaterBodies

local function rememberBodies()
  W._persistSerial=W._persistSerial+1;local stamp=W._persistSerial
  for _,b in ipairs(W.bodies or {}) do
    for _,c in ipairs(b.cells or {}) do
      local k=c.identity or identityKey(c.map,c.cx,c.cz);local q=W._cellState[k]
      if not q then q={};W._cellState[k]=q;W._cellStateCount=W._cellStateCount+1 end
      -- Preserve independent ice when spatial thaw is running. Old unmodified
      -- descriptors/manual historical fixtures still snapshot their body ice.
      q.ice=b._hasSpatialIce and (q.ice or b.ice) or b.ice
      q.temp,q.stamp=b.temp,stamp
    end
  end
  if W._cellStateCount>W.MAX_STORED_CELLS then
    local cutoff=stamp-12
    for k,q in pairs(W._cellState) do
      if W._cellStateCount<=W.MAX_STORED_CELLS then break end
      -- Never evict an active thermal story. A streamed-away lake must keep its
      -- exact thaw clock/ice fraction; only old fully-liquid inactive cells are
      -- disposable cache entries.
      local activeThermal=(q.thawActive==true) or ((tonumber(q.ice) or 0)>W.FULLY_THAWED_EPS)
      if not activeThermal and (q.stamp or 0)<cutoff then W._cellState[k]=nil;W._cellStateCount=W._cellStateCount-1 end
    end
  end
end
local function restoredCellState(cells)
  local ni,nt,n=0,0,0
  for _,c in ipairs(cells) do local q=W._cellState[c.identity];if q then ni=ni+(tonumber(q.ice) or 0);nt=nt+(tonumber(q.temp) or 6);n=n+1 end end
  if n>0 then return ni/n,nt/n end
end

local function regionList(state)
  local r={}
  if state and state.map then r[#r+1]={map=state.map,ox=0,oz=0,root=true} end
  for _,nb in ipairs(state and state.neighbors or {}) do
    if nb and nb.map then r[#r+1]={map=nb.map,ox=tonumber(nb.ox) or 0,oz=tonumber(nb.oy or nb.oz) or 0,root=false} end
  end
  return r
end

local function playerWorld(state)
  local p=state and state.player
  if not p then return nil end
  local x=tonumber(p.px or p.x);local z=tonumber(p.py or p.y or p.z)
  if x and z then return x+8,z+8,p end
  if tonumber(p.cellX) and tonumber(p.cellY) then return p.cellX*W.TILE+8,p.cellY*W.TILE+8,p end
end

-- Fish populations are chosen when a map is OBSERVED, not when the player
-- walks towards shore or turns their camera. No fish are created in outerSea.
-- Reconstructing a map yields the same bounded slots (identity is map+cell),
-- rather than stacking extra schools on A->building->A or A->B->A.
local function fishHash(x,z)
  local n=((x*374761393+z*668265263)%2147483647)
  return (n*48271%2147483647)/2147483647
end
-- Only a small fraction of a large wet map becomes habitat. Heapify the
-- ranked candidates once and draw in the same total order until the quota
-- is filled. The parallel rank vector avoids a hash entry for every cell.
local function fishQueue707(cells,seed)
  local ranks,n={},#cells
  for i,c in ipairs(cells) do ranks[i]=fishHash(c.gx*17+seed,c.gz*31+seed*3) end
  local function before(i,j)
    if ranks[i]~=ranks[j] then return ranks[i]<ranks[j] end
    local a,b=cells[i],cells[j]
    return a.gz==b.gz and a.gx<b.gx or a.gz<b.gz
  end
  local function sink(i)
    while i*2<=n do
      local child=i*2
      if child<n and before(child+1,child) then child=child+1 end
      if not before(child,i) then break end
      cells[child],cells[i]=cells[i],cells[child]
      ranks[child],ranks[i]=ranks[i],ranks[child]
      i=child
    end
  end
  for i=floor(n/2),1,-1 do sink(i) end
  return function()
    if n==0 then return end
    local c=cells[1]
    cells[1],ranks[1]=cells[n],ranks[n]
    n=n-1
    sink(1)
    return c
  end
end

local function fishMapPopulation(b,rootMap,group,ordinary)
  if not b or b.outerSea or b.hostWater or (b.visualOnly and not b.voidWater) then return {} end
  local cells=b.cells or {};if #cells==0 then return {} end
  -- The host occasionally classifies a pair of decorative house-floor cells
  -- as water (genuine Gen1Recomp Yellow REDS_HOUSE_1F: two disconnected
  -- 2-cell pairs). Such tiny indoor patches are not fish habitat; spawning
  -- here retained four phantom fish after a Route 21 -> house -> Route 21
  -- round trip. Do NOT remove authored outdoor puddles, a real >=2x2 indoor
  -- pool, or any gameplay water/ice geometry: this only declines fish births.
  if rootMap and rootMap.def and not outdoorMapDef(rootMap.def)
      and b.kind=='POND' and #cells<4 then return {} end
  local mapKey=mapIdentity(rootMap)
  local size=tonumber(b.cellSize) or 16
  -- A verified layout has fixed component order, map identity and offsets.
  -- Keep a dense birth plan, never a previous fish, cell or map. Even a
  -- component with no local habitat can skip scanning its neighbor cells.
  local plan=ordinary and group and group.birth710
  if plan and plan.mapKey==mapKey and plan.size==size then
    local out={}
    for i=1,#plan,5 do
      out[#out+1]={cell=cells[plan[i]],x=plan[i+1],z=plan[i+2],key=plan[i+3],species=plan[i+4]}
    end
    return out
  end
  local mapSeed=0
  for i=1,#mapKey do mapSeed=(mapSeed*33+mapKey:byte(i))%104729 end
  local rootCells={}
  for _,c in ipairs(cells) do
    if b.voidWater or c.map==rootMap then rootCells[#rootCells+1]=c end
  end
  -- Map-authored OPEN WATER habitat, not a camera/player fish emitter:
  -- genuine Route 21 / Route 41 Surf optical audits observed only 5-6 fish
  -- species with 66-67 world-born fish over a very large cartridge sea, and
  -- often no fish in the actual middle of the image. Distribute a modestly
  -- denser, deterministic population over the WHOLE authored SEA/RIVER/LAKE;
  -- the existing rank, swept-footprint clearance, cell identity, persistent
  -- swim tracks and on-screen sixteen-fish GPU budget remain unchanged.
  -- This does NOT place fish in front of the player or in distant outer sea.
  -- Ponds and finite visual-only apron retain their exact former populations.
  local openHabitat=not b.voidWater and
    (b.kind=='SEA' or b.kind=='RIVER' or b.kind=='LAKE')
  local cap=b.voidWater and 28 or (b.kind=='POND' and 12 or (openHabitat and 160 or 96))
  local divisor=openHabitat and 9 or (b.voidWater and 9 or 22)
  local target=math.min(cap,math.max(0,math.floor(#rootCells/divisor)+4))
  -- The deterministic rank is a property of each candidate for this map
  -- entry, not of a sort comparison. A large connected SEA used to recompute
  -- two modular hashes O(n log n) times, exactly during the map-change spike.
  -- Calculate each rank ONCE; retain the original tie-break and birth order.
  local draw
  if ordinary and #rootCells>=256 then
    draw=fishQueue707(rootCells,mapSeed)
  else
    local fishRanks={}
    for _,c in ipairs(rootCells) do
      fishRanks[c]=fishHash(c.gx*17+mapSeed,c.gz*31+mapSeed*3)
    end
    table.sort(rootCells,function(a,c)
      local ha,hc=fishRanks[a],fishRanks[c]
      if ha~=hc then return ha<hc end
      return a.gz==c.gz and a.gx<c.gx or a.gz<c.gz
    end)
  end
  local out={}
  for i=1,#rootCells do
    if #out>=target then break end
    local c=draw and draw() or rootCells[i]
    local distant=true
    if b.kind~='POND' or b.voidWater then
      for _,p in ipairs(out) do
        if (c.gx-p.cell.gx)^2+(c.gz-p.cell.gz)^2<5 then distant=false;break end
      end
    end
    if distant then
      local h1=fishHash(c.gx*73+mapSeed,c.gz*19+11)
      local h2=fishHash(c.gx*29+mapSeed,c.gz*41+23)
      out[#out+1]={cell=c,x=(c.gx+.40+.20*h1)*size,
        z=(c.gz+.40+.20*h2)*size,
        key='map:'..mapKey..'|cell:'..c.gx..':'..c.gz,
        species=1+math.floor(fishHash(c.gx*47+mapSeed,c.gz*61+19)*7)}
    end
  end
  if ordinary and group then
    local birth={mapKey=mapKey,size=size}
    if #out>0 then
      local winners={}
      for i,p in ipairs(out) do
        local j=(i-1)*5+1
        winners[p.cell]=j
        birth[j],birth[j+1],birth[j+2],birth[j+3],birth[j+4]=0,p.x,p.z,p.key,p.species
      end
      for i,c in ipairs(cells) do
        local slot=winners[c]
        if slot then birth[slot]=i end
      end
    end
    group.birth710=birth
  end
  return out
end
W._fishMapPopulation=fishMapPopulation
local function seedAllMapFish(rootMap,groups,ordinary)
  W._fishPopulationMap=mapIdentity(rootMap)
  W._fishPopulationCount=0
  for i,b in ipairs(W.renderBodies or {}) do
    b.fishPopulation=fishMapPopulation(b,rootMap,groups and groups[i],ordinary)
    W._fishPopulationCount=W._fishPopulationCount+#b.fishPopulation
  end
  -- Voxel-space renderers live in a private namespace, not root V.require.
  -- Their explicit registered callback seeds the actual swimming states now.
  -- A late renderer can register after this observation and catch up once.
  if type(W._fishSeeder)=='function' then pcall(W._fishSeeder,W) end
end
W._seedAllMapFish=seedAllMapFish
function W.setFishSeeder(seeder)
  W._fishSeeder=type(seeder)=='function' and seeder or nil
  if W._fishSeeder and W.observed then pcall(W._fishSeeder,W) end
end

-- First visit to a large, contiguous wet scene. Order the initial seeds
-- by row without sorting thousands of cells, and consume visited slots as
-- the flood advances. Sparse or oversized footprints use the regular scan.
local function sceneGrid704(cells)
  if #cells<256 then return end
  local x0,z0,x1,z1=1e9,1e9,-1e9,-1e9
  for _,c in ipairs(cells) do
    x0,z0=min(x0,c.gx),min(z0,c.gz)
    x1,z1=max(x1,c.gx),max(z1,c.gz)
  end
  local stride=x1-x0+3
  local size=stride*(z1-z0+1)
  if size>32768 or size>5*#cells then return end
  local grid={}
  for _,c in ipairs(cells) do grid[(c.gz-z0)*stride+c.gx-x0+1]=c end
  local ordered={}
  for k=1,size do if grid[k] then ordered[#ordered+1]=grid[k] end end
  local offsets={1,-1,stride,-stride}
  local function take(seed)
    local first=(seed.gz-z0)*stride+seed.gx-x0+1
    if not grid[first] then return end
    grid[first]=nil
    local cc={seed}
    local head,boundary=1,false
    while cc[head] do
      local c=cc[head];head=head+1
      local r=c.region
      if c.cx==0 or c.cz==0 or c.cx==r.w-1 or c.cz==r.h-1 then boundary=true end
      local idx=(c.gz-z0)*stride+c.gx-x0+1
      for d=1,4 do
        local k=idx+offsets[d]
        if grid[k] then cc[#cc+1]=grid[k];grid[k]=nil end
      end
    end
    return cc,boundary
  end
  return ordered,take
end

-- Size only the transient indices. These tables are published to other
-- modules, so never recycle a live one or let previous-map cells leak in.
-- LuaJIT can reserve the final hash/array without all the intermediate
-- rehashes. Engines without table.new retain the normal growing tables.
local reserve710
local function prepareCells710(regions)
  if reserve710==nil then
    local ok,fn=pcall(require,"table.new")
    reserve710=ok and type(fn)=="function" and fn or false
  end
  if not reserve710 then return end
  local count,entries=0,{}
  for i,r in ipairs(regions) do
    local wc,mw,mh,revisit=cachedWaterCells(r.map,r)
    r.w,r.h=mw,mh
    entries[i]=wc
    if revisit then entries[-i]=true end
    count=count+#wc
  end
  if count>=128 and count<=8192 then return entries,count end
  return entries
end

-- Ripple coordinates refer to the current map root. On a connected crossing
-- keep a live impact only if its exact authored water cell is still present.
-- Probe just the occupied cells, without indexing the whole incoming coast.
local function rebaseRipples711(regions,by,bodyBy)
  local rings=W.ripples
  if #rings==0 then return end
  local tile,n=W.TILE,0
  for i=1,#rings do
    local r=rings[i]
    local from=cellKey(floor(r.x/tile),floor(r.z/tile))
    local old=W._cellByWorld and W._cellByWorld[from]
    if old and W.bodyByCell[from]==r.body then
      local target,owner
      local id=mapIdentity(old.map)
      for _,region in ipairs(regions) do
        if mapIdentity(region.map)==id then
          local gx,gz=worldCell(region.ox,region.oz,old.cx,old.cz)
          local key=cellKey(gx,gz)
          local c=by[key]
          if c and c.identity==old.identity then
            -- Two copies of a map can expose one identity in two places.
            if target and target~=c then target=nil;break end
            target,owner=c,bodyBy[key]
          end
        end
      end
      if target and owner and not owner.loadBearing then
        local q=W._cellState[target.identity]
        if (tonumber(q and q.ice) or owner.ice or 0)<=W.FULLY_THAWED_EPS then
          r.x=r.x+(target.gx-old.gx)*tile
          r.z=r.z+(target.gz-old.gz)*tile
          r.body=owner
          n=n+1;rings[n]=r
        end
      end
    end
  end
  for i=#rings,n+1,-1 do rings[i]=nil end
end

function W.observeVoxel(state,hostTileShape)
  if hostTileShape and type(hostTileShape)=="table" then W._hostTileShape=hostTileShape end
  if type(state)~="table" or not state.map then W.observed=false;W.observationAge=1e9;return false end
  local settings=V.peek and V.peek("Settings")
  local style=settings and settings.weatherStyle and settings.weatherStyle()
  local ordinary=(style=="2d" or style=="3d") and W._voxelWaterHost and W._voxelWaterHost.publicBattleArtWater
  local regions,topo
  if ordinary and W.observed and sameTopology707(state) then
    topo=W._topologyKey
  else
    regions=regionList(state)
    topo=topologyKey(regions,state,ordinary)
  end
  if W.observed and W._topologyKey==topo then
    W.observationAge=0;W._state=state
    local px,pz,p=playerWorld(state);W.player=p;W.playerBody=(px and W.bodyAt(px,pz)) or nil
    return true
  end
  -- Snapshot the *live* synthetic presentation before replacing descriptors.
  -- This survives A->B->A, neighbor prefetch, and cosmetic hole-mask rebuilds;
  -- a true WATER->TREES toggle has no previous synthetic sea to inherit.
  local previousVoid=W.voidBodies and W.voidBodies[1]
  local previousOuter=W.outerSea
  rememberBodies()
  local entries,count
  if ordinary then entries,count=prepareCells710(regions) end
  local cells=count and reserve710(count,0) or {}
  local by=count and reserve710(0,count) or {}
  for n,r in ipairs(regions) do
    local wc,revisit
    if entries then wc,revisit=entries[n],entries[-n]
    else wc,r.w,r.h,revisit=cachedWaterCells(r.map,ordinary and r) end
    -- Skip allocating key vectors on first contact with a region.
    local keys=revisit and regionKeys709(r,wc)
    -- An integer pixel offset with the standard tile size rounds the
    -- same way for every cell. Fractional and custom maps use worldCell.
    local dx,dz
    if ordinary and r.atlas and W.TILE==16 and abs(r.ox)<2^26 and abs(r.oz)<2^26
       and r.ox%1==0 and r.oz%1==0 then
      dx,dz=worldCell(r.ox,r.oz,0,0)
    end
    for i,lc in ipairs(wc) do
      local cx,cz=lc.cx,lc.cz
      local gx,gz
      if dx then gx,gz=dx+cx,dz+cz else gx,gz=worldCell(r.ox,r.oz,cx,cz) end
      local k=keys and keys[i]
      if not k then
        k=cellKey(gx,gz)
        if keys then keys[i]=k end
      end
      if not by[k] then
        local c={gx=gx,gz=gz,map=r.map,cx=cx,cz=cz,region=r,identity=lc.identity or identityKey(r.map,cx,cz)};by[k]=c;cells[#cells+1]=c
        -- Reuse the temporary layout slot until this observation commits.
        -- First-time layouts replace it with their numeric index below.
        if ordinary then c.index703=k end
      end
    end
  end
  local seen={};local bodies={}
  local bodyBy=count and reserve710(0,#cells) or {}
  local bodyByMap=count and reserve710(0,#cells) or {}
  -- A streamed water body may SPLIT when a bridge/ice/mapping revision cuts
  -- its connected cells into two components. Both children can overlap the
  -- same previous body; giving both that body's persistent ID makes their
  -- fish tracks collide and water-state ownership ambiguous. A prior body ID
  -- can be inherited by only one component per observation epoch.
  local claimedPrevious={}
  local groups,record
  if ordinary then groups,record=layout703(regions,#cells) end
  -- The previous map index was filled in exactly the same component and
  -- cell order as the overlap lookup. Keep it alive until new owners commit.
  local oldBySig={}
  -- On entering a tiny room there may be thousands of outdoor cells but
  -- no new layout record. Its previous identity index is still complete.
  local indexed=(groups or record or (ordinary and W.observed and W._topologyKey)) and W.bodyByMapCell
  local oldByCell=indexed or {}
  for _,b in ipairs(W.bodies) do
    oldBySig[b.signature]=b
    if not indexed then
      for _,c in ipairs(b.cells or {}) do oldByCell[c.identity or cellKey(c.gx,c.gz)]=b end
    end
  end
  if record then for i,c in ipairs(cells) do c.index703=i end end
  local ordered,take
  if record then ordered,take=sceneGrid704(cells) end
  if not (groups or ordered) then table.sort(cells,function(a,b) return a.gz==b.gz and a.gx<b.gx or a.gz<b.gz end) end
  for _,seed in ipairs(groups or ordered or cells) do
    local sk=not (groups or ordered) and cellKey(seed.gx,seed.gz)
    local cc,boundary
    if take then cc,boundary=take(seed) end
    if groups or cc or (sk and not seen[sk]) then
      local group=groups and seed
      cc=cc or (count and group and #group.indices>=128 and reserve710(#group.indices,0)) or {}
      if group then
        boundary=group.boundary
        for i,index in ipairs(group.indices) do cc[i]=cells[index] end
      elseif not take then
        boundary=false
        local q={seed};seen[sk]=true;local qi=1
        while q[qi] do
          local c=q[qi];qi=qi+1;cc[#cc+1]=c
          local r=c.region
          if c.cx==0 or c.cz==0 or c.cx==r.w-1 or c.cz==r.h-1 then boundary=true end
          -- Avoid allocating a four-element table AND four coordinate-pair
          -- tables for every flooded water cell on a topology change.
          local k=cellKey(c.gx+1,c.gz);local nc=by[k]
          if nc and not seen[k] then seen[k]=true;q[#q+1]=nc end
          k=cellKey(c.gx-1,c.gz);nc=by[k]
          if nc and not seen[k] then seen[k]=true;q[#q+1]=nc end
          k=cellKey(c.gx,c.gz+1);nc=by[k]
          if nc and not seen[k] then seen[k]=true;q[#q+1]=nc end
          k=cellKey(c.gx,c.gz-1);nc=by[k]
          if nc and not seen[k] then seen[k]=true;q[#q+1]=nc end
        end
      end
      local sig=group and group.sig or signature(cc);local prev=oldBySig[sig]
      if prev and claimedPrevious[prev] then prev=nil end
      if not prev then
        local counts={};local best,bestN=nil,0
        for _,c in ipairs(cc) do
          local q=oldByCell[c.identity or cellKey(c.gx,c.gz)]
          if q and not claimedPrevious[q] then
            counts[q]=(counts[q] or 0)+1
            if counts[q]>bestN then best,bestN=q,counts[q] end
          end
        end
        prev=best
      end
      if prev then claimedPrevious[prev]=true else W.serial=W.serial+1 end
      local savedIce,savedTemp
      if not (indexed and prev and prev.ice and prev.temp) then savedIce,savedTemp=restoredCellState(cc) end
      local shape=group or (record and mappedBody704(cc,boundary))
      local morph=shape and shape.morph or bodyMorphology(cc,boundary)
      local restoredIce=prev and prev.ice or savedIce or 0
      -- Ice thickness can outlive the active descriptor across a dry-map warp.
      -- Restore its collision authority on this SAME observation frame, before
      -- the next seasonal update; never inherit an unrelated map's walkability.
      local b={id=prev and prev.id or W.serial,signature=sig,cells=cc,rects=shape and shape.rects or greedyRects(cc),area=#cc,touchesBoundary=boundary,
        ice=restoredIce,temp=prev and prev.temp or savedTemp or 6,rippleClock=prev and prev.rippleClock or 0,
        tide=prev and prev.tide or 0,wave=prev and prev.wave or 0,waveResume=prev and prev.waveResume or nil,loadBearing=restoredIce>=W.LOAD_BEARING,
        kind=morph.kind,widthCells=morph.widthCells,depthCells=morph.depthCells,aspect=morph.aspect,fill=morph.fill,perimeter=morph.perimeter,
        flowX=morph.flowX,flowZ=morph.flowZ,rapidness=morph.rapidness,minGX=morph.minGX,maxGX=morph.maxGX,minGZ=morph.minGZ,maxGZ=morph.maxGZ}
      local sx,sz=0,0
      for _,c in ipairs(cc) do
        sx=sx+c.gx*W.TILE+8;sz=sz+c.gz*W.TILE+8
        if ordinary and not record then
          bodyBy[c.index703]=b;c.index703=nil
        else
          bodyBy[cellKey(c.gx,c.gz)]=b
        end
        bodyByMap[c.identity or identityKey(c.map,c.cx,c.cz)]=b
      end
      b.cx,b.cz=sx/#cc,sz/#cc
      bodies[#bodies+1]=compileBodyInvariants(b,shape)
      if record then
        local indices={}
        for i,c in ipairs(cc) do indices[i]=c.index703;c.index703=nil end
        record.groups[#record.groups+1]={indices=indices,boundary=boundary,sig=sig,
          morph=morph,rects=b.rects,dist=b._fetchIslandDist,land=b._fetchIslandLandCells}
      end
    end
  end
  if record then saveLayout703(record) end
  if ordinary then rebaseRipples711(regions,by,bodyBy) end
  W.bodies,W.bodyByCell,W.bodyByMapCell=bodies,bodyBy,bodyByMap
  -- The overlap-resolved index constructed above already contains every cell.
  W._cellByWorld=by
  local voidCells=voidWaterCells(state,regions);local voidBodies={}
  if #voidCells>0 then
    local sx,sz=0,0
    for _,c in ipairs(voidCells) do sx=sx+c.gx*W.TILE+8;sz=sz+c.gz*W.TILE+8 end
    local b={id=-1,signature="__WEATHER_FX_VOID_WATER__|"..mapIdentity(state.map).."|"..topo,cells=voidCells,rects=ordinary and apronRects707(voidCells) or greedyRects(voidCells),area=#voidCells,
      touchesBoundary=true,visualOnly=true,voidWater=true,ice=0,temp=6,rippleClock=0,tide=0,wave=0,loadBearing=false,
      kind="SEA",widthCells=0,depthCells=0,aspect=1,fill=1,perimeter=0,flowX=0,flowZ=0,rapidness=0,cx=sx/#voidCells,cz=sz/#voidCells}
    inheritVoidMotion(b,previousVoid or previousOuter)
    voidBodies[1]=compileBodyInvariants(b)
  end
  W.voidBodies=voidBodies
  local voidBy=entries and #voidCells>=128 and #voidCells<=8192 and reserve710(0,#voidCells) or {}
  for _,b in ipairs(voidBodies) do for _,c in ipairs(b.cells) do voidBy[cellKey(c.gx,c.gz)]=b end end
  W._voidByCell=voidBy
  W.outerSea=compileBodyInvariants(outerVoidSea(state,regions,topo))
  inheritVoidMotion(W.outerSea,previousOuter or previousVoid)
  local hostBodies=hostVisualWaterBodies(regions,cells,W._hostTileShape,ordinary and by)
  W.hostBodies=hostBodies
  local hostBy={}
  for _,b in ipairs(hostBodies) do for _,c in ipairs(b.cells) do hostBy[cellKey(c.gx,c.gz)]=b end end
  W._hostByTile=hostBy
  local renderBodies={}
  for _,b in ipairs(bodies) do renderBodies[#renderBodies+1]=b end
  for _,b in ipairs(hostBodies) do renderBodies[#renderBodies+1]=b end
  for _,b in ipairs(voidBodies) do renderBodies[#renderBodies+1]=b end
  W.renderBodies=renderBodies
  local edgeSea=nil
  for _,b in ipairs(bodies) do if b.touchesBoundary and (not edgeSea or b.area>edgeSea.area) then edgeSea=b end end
  W._edgeSea=edgeSea
  W.topologySerial=(tonumber(W.topologySerial) or 0)+1
  W._topologyKey=topo;W.observed=true;W.observationAge=0;W._state=state
  local habitats=groups or (record and record.groups)
  if habitats then
    -- An unusual stream can repeat the exact root object as a neighbor.
    -- Habitat membership then depends on object identity, outside the atlas.
    for i=2,#regions do if regions[i].map==state.map then habitats=nil;break end end
  end
  seedAllMapFish(state.map,habitats,ordinary)
  local px,pz,p=playerWorld(state);W.player=p
  W.playerBody=(px and W.bodyAt(px,pz)) or nil
  return true
end

function W.bodyForMapCell(map,cx,cz)
  if not (map and cx~=nil and cz~=nil) then return nil end
  return W.bodyByMapCell and W.bodyByMapCell[identityKey(map,cx,cz)] or nil
end
function W.isLoadBearingMapCell(map,cx,cz)
  if not W.observed or W.observationAge>W.OBSERVATION_TTL then return false end
  local b=W.bodyForMapCell(map,cx,cz)
  if not b or b.visualOnly then return false end
  local q=W._cellState and W._cellState[identityKey(map,cx,cz)]
  return (q and (tonumber(q.ice) or 0)>=W.LOAD_BEARING) or (not b._hasSpatialIce and b.loadBearing==true) or false
end
function W.bodyAt(x,z)
  if not (x and z) then return nil end
  local gx=floor((tonumber(x) or 0)/W.TILE);local gz=floor((tonumber(z) or 0)/W.TILE)
  return W.bodyByCell[cellKey(gx,gz)]
end
-- Presentation lookup is deliberately separate from bodyAt()/collision: the
-- synthetic 96px apron and far sea may freeze visually but NEVER grant Surf,
-- collision, walkable ice, or hydrology authority outside cartridge cells.
function W.visualBodyAt(x,z)
  if not (W.observed and W.observationAge<=W.OBSERVATION_TTL and x and z) then return nil end
  x,z=tonumber(x),tonumber(z);if not (x and z) then return nil end
  local body=W.bodyAt(x,z);if body then return body end
  local tile=W._hostByTile and W._hostByTile[cellKey(floor(x/8),floor(z/8))]
  if tile then return tile end
  local b=W._voidByCell and W._voidByCell[cellKey(floor(x/W.TILE),floor(z/W.TILE))]
  if b then return b end
  local sea=W.outerSea
  if not sea then return nil end
  local range=tonumber(sea.range) or 0
  if abs(x-(tonumber(sea.cx) or 0))>range or abs(z-(tonumber(sea.cz) or 0))>range then return nil end
  for _,r in ipairs(sea.holes or {}) do
    if x>=r.x0 and x<r.x1 and z>=r.z0 and z<r.z1 then return nil end
  end
  return sea
end
function W.isWaterAt(x,z) return W.bodyAt(x,z)~=nil end
function W.iceFractionAt(x,z)
  local b=W.bodyAt(x,z);if not b then return 0 end
  local gx,gz=floor(x/W.TILE),floor(z/W.TILE)
  local c=W._cellByWorld and W._cellByWorld[cellKey(gx,gz)]
  local q=c and W._cellState[c.identity or identityKey(c.map,c.cx,c.cz)]
  return q and (tonumber(q.ice) or 0) or (tonumber(b.ice) or 0)
end
function W.liquidFractionAt(x,z) return 1-W.iceFractionAt(x,z) end
function W.surfaceYAt(x,z) local b=W.bodyAt(x,z);return b and (-2+(tonumber(b.tide) or 0)) or nil end
local function presentationEnabled()
  _Settings=cached(_Settings,"Settings");local S=_Settings
  if not S then return true end
  if type(S.weatherFxWaterEnabled)=="function" then
    local ok2,v=pcall(S.weatherFxWaterEnabled);if ok2 then return v~=false end
  end
  return true
end
function W.visualIceSupportAt(x,z)
  -- Only visible, opaque ice receives snow. Partly frozen water still receives
  -- precipitation impacts, not accumulated snow. Original mode stays original.
  if not presentationEnabled() then return false,nil end
  local b=W.visualBodyAt(x,z)
  if not b then return false,nil end
  if not b.visualOnly and W.iceFractionAt(x,z)<W.LOAD_BEARING then return false,nil end
  if not (b.loadBearing or b.presentationFrozen or (not b.visualOnly and W.iceFractionAt(x,z)>=W.LOAD_BEARING)) then return false,nil end
  return true,-2+(tonumber(b.tide) or 0)
end
function W.isLoadBearingAt(x,z)
  -- ORIGINAL WATER must also restore original gameplay semantics. Otherwise a
  -- hidden frozen state could make visibly liquid native water walkable.
  if not presentationEnabled() then return false end
  if not W.observed or W.observationAge>W.OBSERVATION_TTL then return false end
  return W.bodyAt(x,z)~=nil and W.iceFractionAt(x,z)>=W.LOAD_BEARING
end
function W.liquidFractionNear(x,z,radius)
  -- Native/original water remains ordinary open water to Weather FX's local
  -- humidity/fog model while the connected hydrosphere presentation is off.
  if not presentationEnabled() then return 1 end
  radius=max(0,floor(tonumber(radius) or 2));local gx=floor((tonumber(x) or 0)/W.TILE);local gz=floor((tonumber(z) or 0)/W.TILE)
  local total,liquid=0,0
  for dz=-radius,radius do for dx=-radius,radius do local b=W.bodyByCell[cellKey(gx+dx,gz+dz)];if b then total=total+1;liquid=liquid+(1-b.ice) end end end
  if total==0 then return 1 end
  return liquid/total
end

local function weatherChannels(state)
  local rain,snow=0,0
  if state and type(state.channel)=="function" then
    local ok,v=pcall(state.channel,"rain");if ok then rain=tonumber(v) or 0 end
    ok,v=pcall(state.channel,"snow");if ok then snow=tonumber(v) or 0 end
  end
  if rain==0 and state and state.channels then rain=tonumber(state.channels.rain) or 0 end
  if snow==0 and state and state.channels then snow=tonumber(state.channels.snow) or 0 end
  return rain,snow
end
local function moonPhase()
  _CelestialSim=cached(_CelestialSim,"CelestialSim");local C=_CelestialSim;if C then
    if type(C.moonPhase)=="function" then local q=tonumber(C.moonPhase());if q then return q%1 end end
    if type(C.sample)=="function" then local s=C.sample();local q=s and s.moon and tonumber(s.moon.phase);if q then return q%1 end end
  end
  return 0
end
local function timeFraction(dt)
  _TimeOfDay=cached(_TimeOfDay,"TimeOfDay");local T=_TimeOfDay;if T then
    local h=tonumber(T.hour);if h then return (h%24)/24 end
  end
  W.tidePhase=(W.tidePhase+(tonumber(dt) or 0)/180)%1;return W.tidePhase
end
local function seasonTemperature(seasonId)
  seasonId=tostring(seasonId or ""):upper()
  if seasonId=="WINTER" then return -7 end
  if seasonId=="AUTUMN" or seasonId=="FALL" then return 5 end
  if seasonId=="SPRING" then return 9 end
  return 18
end

-- Catalogue-frozen weather is still an explicit cold accelerator, but WINTER
-- itself is also a hydrosphere authority. A winter calendar must be able to
-- freeze ordinary CLEAR water; weather then decides whether that winter sheet
-- stays solid, develops only surface melt/tiny holes, or is allowed to thaw
-- completely. This keeps season and weather cooperating instead of one silently
-- disabling the other.
local function freezeWeatherEligible(state)
  local id=tostring(state and state.id or ""):upper()
  _Types=cached(_Types,"Types")
  local d=_Types and _Types.get and _Types.get(id) or nil
  if type(d)=="table" then return d.frozen==true end
  -- Small standalone harnesses may omit Types. Preserve the same capability
  -- semantics from the live channel bag instead of treating snow/hail as mild.
  local snow=0;local hail=0
  if state and type(state.channel)=="function" then
    local ok,v=pcall(state.channel,"snow");if ok then snow=tonumber(v) or 0 end
    ok,v=pcall(state.channel,"hail");if ok then hail=tonumber(v) or 0 end
  elseif state and state.channels then
    snow=tonumber(state.channels.snow) or 0;hail=tonumber(state.channels.hail) or 0
  end
  return snow>.001 or hail>.001
end
W._freezeWeatherEligible=freezeWeatherEligible

local function weatherDefinition(state)
  local id=tostring(state and state.id or "CLEAR"):upper()
  _Types=cached(_Types,"Types")
  local d=_Types and _Types.get and _Types.get(id) or nil
  return id,type(d)=="table" and d or nil
end

-- Winter water policy requested by the player:
--   * winter always has authority to make/keep ice;
--   * catalogue-frozen weather stays frozen;
--   * SUN/SUNNY, HEATWAVE and HARSH_SUN may fully thaw during daylight;
--   * ordinary clear/mild LOW-WIND daylight may only PARTLY thaw;
--   * high wind, night, or heavily sun-blocked weather keeps/refreezes ice.
-- `solar` must be solar-only receiver/direct light (never moonlight).
local function winterWaterMode(state,seasonId,solar,windStrength)
  if tostring(seasonId or ""):upper()~="WINTER" then return "seasonal" end
  local id,d=weatherDefinition(state)
  if freezeWeatherEligible(state) then return "freeze" end
  solar=clamp(solar,0,1);windStrength=max(0,tonumber(windStrength) or 0)
  local daylight=solar>.045
  if daylight and d and d.sunny==true then return "full" end
  local lowWind=windStrength<=.42
  if daylight and lowWind then
    -- CLEAR is the canonical mild winter-thaw case. Future non-sunny weather
    -- (e.g. partly cloudy) can share it only while some real solar energy still
    -- reaches the surface; dense overcast/fog at near-zero solar stays frozen.
    if id=="CLEAR" or solar>=.085 then return "partial" end
  end
  return "freeze"
end
W._winterWaterMode=winterWaterMode


-- Fixed per-cell melt rate. Once latched it never reads the next weather ID or
-- map transition. Coherent iceSeed makes high-rate centres appear first and the
-- surrounding lower-rate cells follow later, producing expanding melt patches.
local function latchedThawRate(seed,inertia)
  seed=clamp(seed or .5,0,1);inertia=max(.55,tonumber(inertia) or 1)
  return W.THAW_RATE_SCALE*(.018+.020*seed*seed)/max(.70,inertia*.72)
end
W._latchedThawRate=latchedThawRate

local function bodyMotionFactor(b)
  if not b then return 0 end
  -- The body-average ice fraction is NOT a lock after spatial breakup: water
  -- in the real open authored cells is already liquid, even while other cells
  -- remain load-bearing ice. Match the renderer's independent channel motion.
  local open=tonumber(b.openWaterFraction)
  if b._hasSpatialIce and open and open>0 then
    return max(.16,smooth(clamp(open,0,1)))
  end
  if (tonumber(b.ice) or 0)>W.FULLY_THAWED_EPS then return 0 end
  return smooth(tonumber(b.waveResume)==nil and 1 or b.waveResume)
end

local function thawMotionFactor(b,dt,wasIced)
  local ice=tonumber(b and b.ice) or 0
  if ice>W.FULLY_THAWED_EPS then
    b.waveResume=0
    return 0
  end
  -- The exact frame that crosses from any ice to fully liquid is still the
  -- rest frame. Motion begins on subsequent fully-thawed frames, preventing a
  -- one-frame pop from partial ice directly into a developed wave train.
  if wasIced then b.waveResume=0;return 0 end
  local q=tonumber(b.waveResume)
  if q==nil then q=1 else q=min(1,q+dt/max(0.05,W.WAVE_RESUME_SECONDS)) end
  b.waveResume=q
  return smooth(q)
end
W._bodyMotionFactor=bodyMotionFactor
W._thawMotionFactor=thawMotionFactor

local function spawnRipples(dt)
  -- One global pool; large bodies receive proportionally more impacts without
  -- allowing a lake to turn rain into an unbounded particle system. Fully
  -- frozen water stays locked; partly thawed authored channels stay active.
  for i=#W.ripples,1,-1 do
    local r=W.ripples[i];local mf=bodyMotionFactor(r.body)
    r.age=r.age+dt
    if r.age>=r.life or mf<=0 then table.remove(W.ripples,i) end
  end
  if W.rain<=0.03 or #W.ripples>=W.MAX_RIPPLES then return end
  local total=0
  for _,b in ipairs(W.bodies) do local mf=bodyMotionFactor(b);if mf>0 then total=total+b.area*mf end end
  if total<=0 then return end
  W._rippleAcc=(W._rippleAcc or 0)+dt*min(40,3+W.rain*14+sqrt(total)*0.48)
  while W._rippleAcc>=1 and #W.ripples<W.MAX_RIPPLES do
    W._rippleAcc=W._rippleAcc-1
    local pick=((W.serial*17+#W.ripples*13+floor(W._rippleAcc*101))%max(1,floor(total*10)))/10
    local acc=0;local b=nil
    for _,q in ipairs(W.bodies) do
      local mf=bodyMotionFactor(q)
      if mf>0 then acc=acc+q.area*mf;if pick<=acc then b=q;break end end
    end
    if b and #b.cells>0 then
      -- Reuse the open cell list built on the existing 0.2s thermal tick. A
      -- random full-body sample used to spawn wave rings on floating ice and
      -- made the Surf channel look frozen despite moving water underneath.
      local liquidCells=(b.openCells and #b.openCells>0) and b.openCells or b.cells
      local ci=((#W.ripples*29+W.serial*7)%#liquidCells)+1;local c=liquidCells[ci]
      local u=((#W.ripples*37+11)%97)/97;local v=((#W.ripples*53+19)%89)/89
      local mf=bodyMotionFactor(b)
      W.ripples[#W.ripples+1]={x=c.gx*W.TILE+2+12*u,z=c.gz*W.TILE+2+12*v,age=0,life=0.68+0.48*clamp(W.rain,0,1),strength=clamp(W.rain*mf,0,1),body=b}
    end
  end
end

-- Spatial ice uses exact authored cell identities, not global ice percentage.
-- Map traversal changes each cell's *world-view offset* but not its season age.
local function iceHash(id)
  local n=17
  for i=1,#id do n=(n*131+id:byte(i))%2147483647 end
  -- Adjacent map/cell names are almost identical under a bare polynomial
  -- hash; a bounded avalanche stops thawing in ruler-straight stripes.
  n=(n*48271)%2147483647
  n=(n*48271)%2147483647
  return n/2147483647
end
local function iceSeed(c)
  local id=tostring(c.identity or identityKey(c.map,c.cx,c.cz))
  local cx,cz=tonumber(c.cx or c.gx) or 0,tonumber(c.cz or c.gz) or 0
  local ix,iz=floor((cx+.5)/4),floor((cz+.5)/4)
  local fx,fz=smooth((cx+.5)/4-ix),smooth((cz+.5)/4-iz)
  local m='icepatch:'..mapIdentity(c.map)..':'
  local function patch(x,z) return iceHash(m..x..':'..z) end
  local a=patch(ix,iz)*(1-fx)+patch(ix+1,iz)*fx
  local b=patch(ix,iz+1)*(1-fx)+patch(ix+1,iz+1)*fx
  -- Coherent 4-cell noise creates *chunks*, rather than checkerboard-like
  -- isolated ice pixels. Fine seeded variation keeps every coastline organic.
  return .72*(a*(1-fz)+b*fz)+.28*iceHash(id)
end
W._iceSeed=iceSeed

-- Partial winter thaw creates shallow surface melt over most solid ice plus a
-- small number of TRUE open holes. Hole sites are isolated world-stable local
-- maxima and are forbidden on shoreline/narrow-corridor cells. That means the
-- remaining load-bearing cells form irregular walkable routes around the holes
-- instead of a straight authored lane or a random navigation moat.
local function partialWinterIceTarget(c,b,seed)
  seed=clamp(seed or .5,0,1)
  local solidTarget=W.LOAD_BEARING+.025+.050*(1-seed) -- .925 .. .975
  if not (c and b and W.bodyByCell) then return solidTarget,false end
  local gx,gz=tonumber(c.gx),tonumber(c.gz)
  if not (gx and gz) then return solidTarget,false end
  local function same(x,z) return W.bodyByCell[cellKey(x,z)]==b end
  -- Never punch a hole into a one/two-cell channel or directly beside land /
  -- an island / a platform. Those cells remain the safe walkable connection.
  if not (same(gx-1,gz) and same(gx+1,gz) and same(gx,gz-1) and same(gx,gz+1)) then
    return solidTarget,false
  end
  local function h(x,z) return iceHash("winter-hole:"..mapIdentity(c.map)..":"..x..":"..z) end
  local v=h(gx,gz)
  local isolated=v>.88 and v>h(gx-1,gz) and v>h(gx+1,gz) and v>h(gx,gz-1) and v>h(gx,gz+1)
  if not isolated then return solidTarget,false end
  -- A candidate hole must sit inside a local cycle. Merely having four water
  -- neighbours is not enough: the centre of a plus-shaped one-cell chokepoint
  -- has four neighbours but is still an articulation point. Prove that all four
  -- cardinal neighbours remain 4-neighbour connected through the surrounding
  -- 3x3 ring WITHOUT the centre before allowing a real hole. This preserves
  -- an irregular load-bearing route to islands/platforms instead of trusting a
  -- body-average ice percentage.
  local ringSeen={};local queue={{gx-1,gz}};local qi=1;ringSeen[cellKey(gx-1,gz)]=true
  while queue[qi] do
    local p=queue[qi];qi=qi+1
    local x,z=p[1],p[2]
    local n={{x-1,z},{x+1,z},{x,z-1},{x,z+1}}
    for i=1,4 do
      local nx,nz=n[i][1],n[i][2]
      if not (nx==gx and nz==gz) and abs(nx-gx)<=1 and abs(nz-gz)<=1 and same(nx,nz) then
        local k=cellKey(nx,nz);if not ringSeen[k] then ringSeen[k]=true;queue[#queue+1]={nx,nz} end
      end
    end
  end
  if not (ringSeen[cellKey(gx+1,gz)] and ringSeen[cellKey(gx,gz-1)] and ringSeen[cellKey(gx,gz+1)]) then
    return solidTarget,false
  end
  -- A real tiny hole is non-load-bearing, but retains broken/slushy optical ice
  -- until the strong-sun/full-thaw mode removes it completely.
  return .42+.20*(1-seed),true
end
W._partialWinterIceTarget=partialWinterIceTarget


local function routeThawBias(c,px,pz,hx,hz,seed)
  if not(px and pz) then return 0 end
  local x,z=(c.gx+.5)*W.TILE-px,(c.gz+.5)*W.TILE-pz
  local along=x*hx+z*hz
  local asideSigned=x*hz-z*hx
  -- The route field is deliberately finite. Reject cells that cannot possibly
  -- contribute before hashing, trig or sqrt. The widest branch envelope is
  -- <5.6 tiles from the travel axis, and the only non-route term is the 2.65
  -- tile near-player bulb. These guards therefore preserve the exact old value
  -- for every cell whose bias can be non-zero.
  local nearR=W.TILE*2.65
  local r2=x*x+z*z
  local inNear=r2<nearR*nearR
  local inMain=along>=-W.TILE and along<=W.TILE*10
  local inBranch=along>=W.TILE*.5 and along<=W.TILE*8.5
  if not inNear and not inMain and not inBranch then return 0 end
  if not inNear and abs(asideSigned)>W.TILE*5.6 then return 0 end
  seed=tonumber(seed) or iceSeed(c)
  -- Route-first thaw remains finite and world-authored, but the preferred open
  -- water lane now MEANDERS and branches through the seeded ice field. This
  -- prevents the old ruler-straight melted strip while still making genuine
  -- Surf cracks likely to connect before the entire flat-water body disappears.
  local bend=sin(along/(W.TILE*1.85)+(seed-.5)*TAU*2.1)*W.TILE*1.18
  local aside=abs(asideSigned-bend)
  local fade=max(0,1-max(0,along-W.TILE*3)/(W.TILE*8))
  local ahead=(along>=-W.TILE and along<=W.TILE*10) and
    max(0,1-aside/(W.TILE*(2.15+seed*1.05)))*fade or 0
  -- Secondary fracture lanes peel away and reconnect irregularly. Their width
  -- is intentionally narrower than the main route so surviving ice islands
  -- remain collision-authoritative between surfable cracks.
  local branchOffset=(1.25+seed*1.35)*W.TILE
  local branchBend=sin(along/(W.TILE*1.25)+seed*TAU*3.7)*W.TILE*.72
  local branchAside=abs(abs(asideSigned-bend-branchBend)-branchOffset)
  local branch=(along>=W.TILE*.5 and along<=W.TILE*8.5) and
    max(0,1-branchAside/(W.TILE*(.62+.38*seed)))*fade*.76 or 0
  local near=inNear and max(0,1-sqrt(r2)/nearR) or 0
  -- Break the lane boundary at cell scale as well as the broad sine meander.
  -- This keeps a reliable Surf tendency but prevents two ruler-flat ice walls
  -- from forming on either side of the opening.
  local edgeNoise=.30+.70*iceHash("route-jag:"..tostring(c.identity or identityKey(c.map,c.cx,c.cz)))
  local lane=max(near,ahead,branch)
  return clamp(lane*(.38+.82*edgeNoise),0,1)
end
W._routeThawBias=routeThawBias

-- A software-rendered host can run at 8-12 real frames/s while handing the
-- mod a fixed ~1/60 simulation delta. Hydrosphere temperature then takes many
-- real minutes to respond to winter/summer even though the player's device
-- clock and in-game season have progressed. Only thermal evolution uses a
-- monotonic, per-call wall-clock FLOOR when the host under-reports frame time.
-- Keep the existing simulated-dt path for fast-forward/tests, cap any one
-- observed frame to .25s, and reset the clock on dt=0 (paused presentation):
-- neither a menu nor a long loading hitch may dump queued thermal time later.
local function thermalFrameDt(dt)
  local clock=love and love.timer and love.timer.getTime
  if type(clock)~='function' then return dt end
  local ok,now=pcall(clock)
  if not ok or type(now)~='number' or now~=now or now==math.huge or now==-math.huge then return dt end
  local last=W._thermalWallLast
  W._thermalWallLast=now
  if dt<=0 or not last or now<last then return dt end
  return max(dt,min(.25,now-last))
end
W._thermalFrameDt=thermalFrameDt

-- Return the complete 4-neighbour LOAD-BEARING ice component currently
-- supporting the player. Only this connected solid sheet is held thermally;
-- already-open water and disconnected floes keep their own clocks.
--
-- Research 450: connectivity is topology state, not a per-tick sensor. Cache
-- the occupied component by the body's load-bearing topology epoch and reuse it
-- while the player remains anywhere on that same component. A freeze/thaw
-- threshold edit bumps _iceEpoch after the current thermal decision window, so
-- the next tick rebuilds from the new topology. This preserves the exact
-- safety contract while removing the old full-lake scan + BFS every tick.
local function occupiedIceComponent(b,cells,px,pz,bodyHasPlayer,surfing)
  if not (b and bodyHasPlayer and not surfing and px and pz) then return nil,0 end
  local hold=b._occupiedIceHold or {};b._occupiedIceHold=hold
  local queue=b._occupiedIceQueue or {};b._occupiedIceQueue=queue
  local epoch=tonumber(b._iceEpoch) or 0

  -- The occupied footprint is smaller than one tile radius. Probe the bounded
  -- 3x3 neighborhood around the player directly from the compiled world-cell
  -- index instead of scanning every authored water cell just to find a seed.
  local support=b._occupiedIceSupport or {};b._occupiedIceSupport=support
  for i=#support,1,-1 do support[i]=nil end
  local sx=floor(px/W.TILE)
  local sz=floor(pz/W.TILE)
  local sn=0
  for gz=sz-1,sz+1 do
    for gx=sx-1,sx+1 do
      if abs((gx+.5)*W.TILE-px)<=W.TILE*W.OCCUPIED_ICE_RADIUS
          and abs((gz+.5)*W.TILE-pz)<=W.TILE*W.OCCUPIED_ICE_RADIUS then
        local wk=cellKey(gx,gz)
        local c=W._cellByWorld and W._cellByWorld[wk]
        if c and W.bodyByCell and W.bodyByCell[wk]==b then
          local key=c.identity or identityKey(c.map,c.cx,c.cz)
          local st=W._cellState[key]
          if st and (tonumber(st.ice) or 0)>=W.LOAD_BEARING then
            sn=sn+1;support[sn]=c
          end
        end
      end
    end
  end
  if sn==0 then return nil,0 end

  local cache=b._occupiedIceCache
  if cache and cache.epoch==epoch and cache.hold==hold and (tonumber(cache.count) or 0)>0 then
    for i=1,sn do
      local c=support[i]
      if hold[cellKey(c.gx,c.gz)] then
        b._occupiedIceCacheHits=(b._occupiedIceCacheHits or 0)+1
        return hold,cache.count
      end
    end
  end

  for k in pairs(hold) do hold[k]=nil end
  for i=#queue,1,-1 do queue[i]=nil end
  local qn=0
  for i=1,sn do
    local c=support[i];local wk=cellKey(c.gx,c.gz)
    if not hold[wk] then qn=qn+1;queue[qn]=c;hold[wk]=true end
  end

  -- Rebuild only the affected component. Direct world/body lookups replace the
  -- old O(all-water-cells) temporary index construction. Deletions/splits are
  -- handled conservatively by _iceEpoch invalidation on load-bearing changes.
  local qi=1
  while qi<=qn do
    local c=queue[qi];qi=qi+1
    local gx,gz=c.gx,c.gz
    -- Keep the rebuild path allocation-free per visited cell. These four
    -- direct probes are intentionally repeated instead of creating neighbour
    -- tables or closures in the hot BFS.
    local wk=cellKey(gx+1,gz);local nc=W._cellByWorld and W._cellByWorld[wk]
    if nc and W.bodyByCell and W.bodyByCell[wk]==b and not hold[wk] then
      local key=nc.identity or identityKey(nc.map,nc.cx,nc.cz);local st=W._cellState[key]
      if st and (tonumber(st.ice) or 0)>=W.LOAD_BEARING then hold[wk]=true;qn=qn+1;queue[qn]=nc end
    end
    wk=cellKey(gx-1,gz);nc=W._cellByWorld and W._cellByWorld[wk]
    if nc and W.bodyByCell and W.bodyByCell[wk]==b and not hold[wk] then
      local key=nc.identity or identityKey(nc.map,nc.cx,nc.cz);local st=W._cellState[key]
      if st and (tonumber(st.ice) or 0)>=W.LOAD_BEARING then hold[wk]=true;qn=qn+1;queue[qn]=nc end
    end
    wk=cellKey(gx,gz+1);nc=W._cellByWorld and W._cellByWorld[wk]
    if nc and W.bodyByCell and W.bodyByCell[wk]==b and not hold[wk] then
      local key=nc.identity or identityKey(nc.map,nc.cx,nc.cz);local st=W._cellState[key]
      if st and (tonumber(st.ice) or 0)>=W.LOAD_BEARING then hold[wk]=true;qn=qn+1;queue[qn]=nc end
    end
    wk=cellKey(gx,gz-1);nc=W._cellByWorld and W._cellByWorld[wk]
    if nc and W.bodyByCell and W.bodyByCell[wk]==b and not hold[wk] then
      local key=nc.identity or identityKey(nc.map,nc.cx,nc.cz);local st=W._cellState[key]
      if st and (tonumber(st.ice) or 0)>=W.LOAD_BEARING then hold[wk]=true;qn=qn+1;queue[qn]=nc end
    end
  end
  b._occupiedIceBuilds=(b._occupiedIceBuilds or 0)+1
  b._occupiedIceCache={epoch=epoch,hold=hold,count=qn}
  return hold,qn
end
W._occupiedIceComponent=occupiedIceComponent

function W.update(dt,state,seasons,snapshot)
  dt=max(0,min(0.25,tonumber(dt) or 0));W.observationAge=W.observationAge+dt
  local freezeScale=max(0,settingScale("waterFreezingScale",1))
  local thermalDt=thermalFrameDt(dt)
  W._thermalAge=(tonumber(W._thermalAge) or 0)+thermalDt
  local wind=snapshot and snapshot.wind or nil
  if not wind then _WindEngine=cached(_WindEngine,"WindEngine");local WE=_WindEngine;if WE and WE.peek then wind=WE.peek() end end
  local wx,wz=tonumber(wind and wind.x) or 0,tonumber(wind and wind.z) or 0;local wl=sqrt(wx*wx+wz*wz)
  if wl>1e-5 then W.windX,W.windZ=wx/wl,wz/wl end
  W.windStrength=clamp(tonumber(wind and (wind.strength or wind.envelope)) or 0,0,1.5)
  local sch=snapshot and snapshot.weatherChannels
  if type(sch)=="table" then W.rain,W.snow=tonumber(sch.rain) or 0,tonumber(sch.snow) or 0 else W.rain,W.snow=weatherChannels(state) end
  local celestial=snapshot and snapshot.celestial
  local cm=celestial and celestial.moon
  W.moonPhase=(cm and tonumber(cm.phase)) or moonPhase()
  local tf
  local tod=snapshot and snapshot.time
  if tod and tonumber(tod.hour) then tf=(tonumber(tod.hour)%24)/24 else tf=timeFraction(dt) end
  local sid=seasons and seasons.id or nil;local baseTemp=seasonTemperature(sid)
  local environmentAllowed=true
  if state and state.directorAllows then
    local ok,v=pcall(state.directorAllows,"environment")
    if ok then environmentAllowed=v~=false end
  end
  local micro=snapshot and snapshot.microclimate or nil
  if not micro then _Microclimate=cached(_Microclimate,"Microclimate");local M=_Microclimate;if M and M.peek then micro=M.peek() end end
  if environmentAllowed and micro and tonumber(micro.temperature) then baseTemp=baseTemp*0.65+tonumber(micro.temperature)*0.35 end
  local thermalRain=environmentAllowed and W.rain or 0
  local thermalSnow=environmentAllowed and W.snow or 0
  -- Use solar-only energy. If a stripped test host has no celestial snapshot,
  -- derive a smooth daylight proxy from the same time-of-day clock instead of
  -- accidentally treating moonlight as heat.
  local solar=celestial and tonumber(celestial.sunLight) or nil
  if solar==nil and celestial and celestial.sun then solar=tonumber(celestial.sun.intensity) end
  if solar==nil then
    local h=(tf%1)*24
    solar=(h>6 and h<18) and math.sin((h-6)/12*pi) or 0
  end
  solar=clamp(solar,0,1)
  local catalogueFreeze=freezeWeatherEligible(state)
  local winterMode=environmentAllowed and winterWaterMode(state,sid,solar,W.windStrength) or "seasonal"
  W.winterWaterMode=winterMode;W.solarHeat=solar
  local freezeAllowed=environmentAllowed and freezeScale>0 and (catalogueFreeze or winterMode=="freeze")
  -- WINTER is now a real hydrosphere authority. Weather/light/wind decide
  -- whether it is a solid freeze, a bounded partial thaw, or a full thaw; they
  -- no longer disable the seasonal freeze just because the active id is CLEAR.
  -- ConnectedWater descriptors are rooted in the CURRENT visible map frame.
  -- FrameSnapshot worldX/worldZ are canonical cross-map coordinates, so do not
  -- substitute them here until hydrosphere topology itself is migrated to that
  -- coordinate space. Keeping this query preserves exact collision/Surf parity.
  local px,pz,p=playerWorld(W._state)
  W.player=p;local currentBody=px and W.bodyAt(px,pz) or nil;W.playerBody=currentBody
  local hx,hz=0,1
  if px and pz then
    local lx,lz=W._lastIcePlayerX,W._lastIcePlayerZ
    local dx,dz=lx and (px-lx) or 0,lz and (pz-lz) or 0
    if dx*dx+dz*dz>=1 and dx*dx+dz*dz<=W.TILE*W.TILE*16 then
      local len=sqrt(dx*dx+dz*dz);W._iceTravelX,W._iceTravelZ=dx/len,dz/len
    end
    W._lastIcePlayerX,W._lastIcePlayerZ=px,pz
    hx,hz=W._iceTravelX or 0,W._iceTravelZ or 1
  end
  -- Rebuild static ice chunk geometry only on distinct 0.2s thermal ticks.
  -- This keeps source cell state deterministic even on a slow software host.
  W._iceThermalAccum=(W._iceThermalAccum or 0)+thermalDt
  local spatialDt=0
  if W._iceThermalAccum>=W.SPATIAL_ICE_TICK then
    spatialDt=min(0.50,W._iceThermalAccum);W._iceThermalAccum=0
  end
  local ordinary=false
  if spatialDt>0 and W._voxelWaterHost and W._voxelWaterHost.publicBattleArtWater then
    local settings=V.peek and V.peek("Settings")
    local style=settings and settings.weatherStyle and settings.weatherStyle()
    ordinary=style=="2d" or style=="3d"
  end
  local spring=0.35+0.65*abs(cos((W.moonPhase%1)*TAU)) -- full/new spring, quarters neap
  local semi=sin(tf*TAU*2)
  for _,b in ipairs(W.bodies) do
    local inertia=b._inertia or compileBodyInvariants(b)._inertia
    local target=baseTemp-thermalSnow*1.6+thermalRain*0.12
    if winterMode=="freeze" then
      target=min(target,-2.5)
    elseif winterMode=="partial" then
      -- Mild winter daylight warms only the upper ice skin: enough for visible
      -- meltwater pools and a few tiny holes, not enough to erase the sheet.
      target=max(target,1.6+solar*2.8)
    elseif winterMode=="full" then
      -- Explicit sunny/heat weather may overcome the winter baseline entirely.
      target=max(target,7.5+solar*6.5)
    end
    b.temp=b.temp+(target-b.temp)*(1-math.exp(-thermalDt/(10*inertia)))
    b.winterThawMode=winterMode;b.winterSolar=solar
    local wasIced=(tonumber(b.ice) or 0)>W.FULLY_THAWED_EPS
    if not b._hasSpatialIce then
      -- Exactly one seeded q per *authored* map cell; no synthetic sea collision.
      -- Seed on demand once and retain the state across A->B->A.
      for _,c in ipairs(b.cells or {}) do
        local key=c.identity or identityKey(c.map,c.cx,c.cz)
        local q=W._cellState[key]
        if not q then q={ice=b.ice,temp=b.temp};W._cellState[key]=q;W._cellStateCount=W._cellStateCount+1 end
        if q.ice==nil then q.ice=b.ice end
        if q.seed==nil then q.seed=iceSeed(c) end
      end
      b._hasSpatialIce=true
    end
    if spatialDt>0 then
      local frozen,mean=0,0
      local iceCells=b._iceCellsScratch or {};b._iceCellsScratch=iceCells
      local openCells=b._openCellsScratch or {};b._openCellsScratch=openCells
      local thawCells=b._thawCellsScratch or {};b._thawCellsScratch=thawCells
      local iceN,openN,thawN=0,0,0
      local oldIceN,oldOpenN,oldThawN=#iceCells,#openCells,#thawCells
      local thawIceSum,visualChanged,maskChanged=0,false,false
      local cells=b.cells or {}
      local count=#cells
      -- Winter now has three explicit thermal outcomes instead of treating every
      -- non-frozen weather id as an irreversible full thaw. Non-winter retains
      -- the existing monotonic patch-thaw behavior.
      local freezeTemp=(winterMode=="freeze") and min(b.temp,-1) or b.temp
      local sf=(freezeAllowed and freezeTemp<0) and spatialDt*(0.010+min(0.022,-freezeTemp*0.0025)+thermalSnow*0.004)/inertia*freezeScale or 0
      local thawCanStart=(winterMode=="full") or (winterMode=="seasonal" and (not freezeAllowed or b.temp>0.8))
      local thawBoost=(winterMode=="full") and (4.6+2.0*solar) or ((winterMode=="seasonal" and b.temp>2.0) and 9.0 or 1)
      -- Large oceans can contain thousands of authored cells. The old loop ran
      -- routeThawBias() (sin/sqrt + coherent route math) for EVERY cell even in
      -- winter when st==0, where path is multiplied by zero. It also rebuilt
      -- the same Surf-state boolean for every cell. Hoist both invariants and
      -- only evaluate route bias while the CURRENT occupied body is thawing.
      local bodyHasPlayer=(currentBody==b and px~=nil and pz~=nil)
      local surfing=not not (p and (p.surfing or (W._state and
        (W._state.playerState=='surf' or W._state.playerState=='surf_pika'))))
      -- Thaw morphology is patch-first. No camera/player route is carved into
      -- the lake. In PARTIAL winter thaw, isolated interior holes are selected
      -- by persistent world identity while shoreline/narrow channels stay ice.
      local useRouteThaw=false
      local protectedIce,protectedIceCount=occupiedIceComponent(b,cells,px,pz,bodyHasPlayer,surfing)
      b._occupiedIceCount=protectedIceCount or 0
      -- A settled liquid cell cannot change under these conditions. Check the
      -- actual cell on every tick so revisiting a map, sharing an identity, or
      -- returning from Surf cannot hide a still-thawing patch.
      local liquidOnly=ordinary and sf==0 and (winterMode=="seasonal" or winterMode=="full")
          and not (bodyHasPlayer and surfing)
      for _,c in ipairs(cells) do
        local key=c.identity or identityKey(c.map,c.cx,c.cz)
        local q=W._cellState[key]
        if liquidOnly and q.ice==0 and not q.thawActive then
          q.thermalStamp=W._thermalAge
        else
          local seed=q.seed or .5
          if q.thermalStamp==nil then q.thermalStamp=W._thermalAge end
          local oldIce=tonumber(q.ice) or 0
          local freeze,melt=0,0

          if winterMode=="freeze" then
            -- A cold/windy/dark winter spell closes existing holes and rebuilds
            -- the sheet. Cancel any old full-thaw latch so weather can refreeze.
            q.thawActive=false;q.thawRate=nil
            freeze=sf*(.75+seed*.5)
          elseif winterMode=="partial" then
            -- Mild, low-wind winter daylight converges toward a persistent mixed
            -- target rather than eventually erasing the whole lake. Most cells
            -- stay load-bearing and show only surface melt pools; a sparse set of
            -- isolated interior cells become genuine holes.
            q.thawActive=false;q.thawRate=nil
            local partialTarget=partialWinterIceTarget(c,b,seed)
            q.partialWinterTarget=partialTarget
            if oldIce<partialTarget then
              local cold=max(0.35,1.1-solar*.45)
              local step=spatialDt*(.009+.006*cold)/inertia*freezeScale*(.78+seed*.42)
              freeze=min(partialTarget-oldIce,step)
            elseif oldIce>partialTarget then
              local warm=.55+.75*solar
              local step=spatialDt*(.0045+.0065*warm)/inertia*(.72+seed*.52)
              melt=min(oldIce-partialTarget,step)
            end
          else
            -- FULL winter sun/heat and ordinary non-winter thaw use the existing
            -- world-persistent per-cell melt clock. FULL explicitly ignores the
            -- winter baseline; SEASONAL keeps the previous temperature gate.
            if not q.thawActive and oldIce>W.FULLY_THAWED_EPS and thawCanStart then
              q.thawActive=true
              q.thawRate=tonumber(q.thawRate) or latchedThawRate(seed,inertia)
              q.thermalStamp=W._thermalAge
              q.thawStartedAt=q.thawStartedAt or W._thermalAge
            end
            local path=(q.thawActive and useRouteThaw) and routeThawBias(c,px,pz,hx,hz,seed) or 0
            local elapsedCell=0
            if q.thawActive then elapsedCell=max(0,(tonumber(W._thermalAge) or 0)-(tonumber(q.thermalStamp) or W._thermalAge)) end
            local patchFactor=.42+2.05*seed*seed
            local routeFactor=1+path*(.42+.48*seed)
            melt=q.thawActive and elapsedCell*(tonumber(q.thawRate) or latchedThawRate(seed,inertia))*patchFactor*routeFactor*thawBoost or 0
            freeze=(not q.thawActive) and sf*(.75+seed*.5) or 0
          end

          -- A player walking on load-bearing ice thermally holds the ENTIRE
          -- connected solid component underfoot. Pausing only one support tile
          -- can strand the player on a one-cell island while every connected
          -- escape tile melts. Disconnected floes and already-open water continue
          -- independently.
          local protectedByPlayer=protectedIce and protectedIce[cellKey(c.gx,c.gz)]==true
          if protectedByPlayer and not surfing and oldIce>=W.LOAD_BEARING then
            melt=0
            if q.thawActive then q.thermalStamp=W._thermalAge end
          end
          -- Never spawn an ice collision block onto the actual surfing player.
          if currentBody==b and px and pz and abs((c.gx+.5)*W.TILE-px)<W.TILE*.5
              and abs((c.gz+.5)*W.TILE-pz)<W.TILE*.5
              and (p.surfing or W._state and (W._state.playerState=='surf' or W._state.playerState=='surf_pika')) then
            freeze=0
            if not q.thawActive then q.thawActive=true;q.thawRate=latchedThawRate(seed,inertia);q.thawStartedAt=W._thermalAge end
            melt=max(melt,spatialDt*(tonumber(q.thawRate) or latchedThawRate(seed,inertia))*2.2)
            q.ice=min(oldIce,W.LOAD_BEARING-.025)
            oldIce=tonumber(q.ice) or oldIce
          end
          q.ice=clamp(oldIce+freeze-melt,0,1)
          if q.thawActive then
            q.thermalStamp=W._thermalAge
            if q.ice<=W.FULLY_THAWED_EPS then
              q.ice=0;q.thawActive=false;q.thawRate=nil;q.thawCompletedAt=W._thermalAge
            end
          else
            q.thermalStamp=W._thermalAge
          end
        end
        mean=mean+q.ice
        local visualStage=0
        if q.ice<W.LOAD_BEARING and q.ice>W.THAW_VISUAL_MIN then
          visualStage=max(1,min(W.THAW_VISUAL_STAGES,floor((q.ice/W.LOAD_BEARING)*W.THAW_VISUAL_STAGES+.5)))
          thawN=thawN+1;thawCells[thawN]=c;thawIceSum=thawIceSum+q.ice
        end
        if q._thawVisualStage~=visualStage then q._thawVisualStage=visualStage;visualChanged=true end
        local loadBearing=q.ice>=W.LOAD_BEARING
        if q._loadBearing~=loadBearing then q._loadBearing=loadBearing;maskChanged=true end
        if loadBearing then
          -- Fully liquid bodies expose b.cells. Delay writing a second list
          -- until the first load-bearing cell proves there is a mixed mask.
          if ordinary and frozen==0 then
            for j=1,openN do openCells[j]=cells[j] end
          end
          frozen=frozen+1;iceN=iceN+1;iceCells[iceN]=c
        else
          openN=openN+1
          if not ordinary or frozen>0 then openCells[openN]=c end
        end
      end
      -- Reuse the same arrays without clearing/rebuilding their live prefixes.
      -- Only stale tail slots from a changed ice topology are released.
      for i=iceN+1,oldIceN do iceCells[i]=nil end
      if ordinary and frozen==0 then openN=0 end
      for i=openN+1,oldOpenN do openCells[i]=nil end
      for i=thawN+1,oldThawN do thawCells[i]=nil end
      if count>0 then
        b.ice=mean/count
        b.loadBearing=frozen==count
        b.openWaterFraction=(count-frozen)/count
        b.iceCells=iceCells
        -- Fully liquid water uses b.cells directly, without holding a second
        -- equally large list; only mixed water/ice retains the small open set.
        b.openCells=(frozen>0 and frozen<count) and openCells or nil
        b.thawCells=(thawN>0) and thawCells or nil
        b.thawVisualIce=(thawN>0) and (thawIceSum/thawN) or 0
        if visualChanged then b._thawVisualEpoch=(b._thawVisualEpoch or 0)+1 end
        if maskChanged then b._iceEpoch=(b._iceEpoch or 0)+1 end
      end
    end
    local motion=thawMotionFactor(b,thermalDt,wasIced)
    if (b.openWaterFraction or 0)>0 then
      -- Open channels ripple and accept Surf before the last floating chunk
      -- dissolves; never hold the entire sea motion until every cell is liquid.
      motion=max(.16,smooth(b.openWaterFraction))
    end
    if b._tideScale==nil then compileBodyInvariants(b) end
    local tideScale=b._tideScale
    -- Current spatial-thaw contract: a fully frozen sheet is motionless, while
    -- genuinely OPEN cells in a mixed body may already carry liquid motion
    -- beside collision-authoritative surviving ice. `motion` therefore follows
    -- the open-water fraction during breakup and reaches full liquid behavior
    -- continuously instead of restarting when the final sliver disappears.
    b.tide=(0.5+0.5*semi)*spring*0.75*tideScale*motion
    b.wave=clamp((b._calm+b._windGain*W.windStrength+0.10*W.rain)*b._exposure*motion,0,1.45)
  end
  -- Presentation-only 8px host water fragments follow the same seasonal
  -- freeze/thaw clock so no blue legacy patch remains inside a frozen scene.
  -- They never enter bodyByCell and never become collision support.
  local visualWasIced=(tonumber(W.visualIce) or 0)>W.FULLY_THAWED_EPS
  do
    local target=baseTemp-thermalSnow*1.6+thermalRain*0.12
    if winterMode=="freeze" then target=min(target,-2.5)
    elseif winterMode=="partial" then target=max(target,1.6+solar*2.8)
    elseif winterMode=="full" then target=max(target,7.5+solar*6.5) end
    W.visualTemp=(tonumber(W.visualTemp) or 6)+(target-(tonumber(W.visualTemp) or 6))*(1-math.exp(-thermalDt/14))
    local vi=tonumber(W.visualIce) or 0
    if winterMode=="freeze" then
      W.visualThawActive=false;W.visualThawRate=nil
      local cold=min(W.visualTemp,-1)
      local freeze=(freezeAllowed and cold<0) and thermalDt*(0.011+min(0.024,-cold*0.0027)+thermalSnow*0.004)*freezeScale or 0
      W.visualIce=clamp(vi+freeze,0,1)
    elseif winterMode=="partial" then
      W.visualThawActive=false;W.visualThawRate=nil
      -- Host/void fragments have no gameplay cell graph, so keep a coherent
      -- load-bearing-looking sheet and let the existing melt-pool material show
      -- shallow water on top. Real tiny holes remain authored-water only.
      local partialTarget=W.LOAD_BEARING+.045
      local step
      if vi<partialTarget then
        step=thermalDt*(.010+.005*(1-solar))*freezeScale
        W.visualIce=min(partialTarget,vi+step)
      else
        step=thermalDt*(.0045+.0065*(.55+.75*solar))
        W.visualIce=max(partialTarget,vi-step)
      end
    else
      local visualThawCanStart=(winterMode=="full") or (winterMode=="seasonal" and (not freezeAllowed or W.visualTemp>0.8))
      if not W.visualThawActive and vi>W.FULLY_THAWED_EPS and visualThawCanStart then
        W.visualThawActive=true
        W.visualThawRate=tonumber(W.visualThawRate) or (W.THAW_RATE_SCALE*.024)
        W.visualThermalStamp=W._thermalAge
      end
      local freeze=(not W.visualThawActive and freezeAllowed and W.visualTemp<0) and thermalDt*(0.011+min(0.024,-W.visualTemp*0.0027)+thermalSnow*0.004)*freezeScale or 0
      local elapsedVisual=W.visualThawActive and max(0,W._thermalAge-(tonumber(W.visualThermalStamp) or W._thermalAge)) or 0
      local visualBoost=(winterMode=="full") and (4.6+2.0*solar) or ((winterMode=="seasonal" and W.visualTemp>2.0) and 9.0 or 1)
      local thaw=W.visualThawActive and elapsedVisual*(tonumber(W.visualThawRate) or W.THAW_RATE_SCALE*.024)*visualBoost or 0
      W.visualIce=clamp(vi+freeze-thaw,0,1)
      if W.visualThawActive and W.visualIce<=W.FULLY_THAWED_EPS then W.visualIce=0;W.visualThawActive=false;W.visualThawRate=nil end
    end
    W.visualThermalStamp=W._thermalAge
  end
  local visualMotion
  if W.visualIce>W.FULLY_THAWED_EPS then W.visualWaveResume=0;visualMotion=0
  elseif visualWasIced then W.visualWaveResume=0;visualMotion=0
  else
    W.visualWaveResume=min(1,(tonumber(W.visualWaveResume) or 1)+thermalDt/max(0.05,W.WAVE_RESUME_SECONDS))
    visualMotion=smooth(W.visualWaveResume)
  end
  for _,b in ipairs(W.hostBodies or {}) do
    b.ice=W.visualIce;b.temp=W.visualTemp;b.waveResume=W.visualWaveResume;b.loadBearing=false;b.presentationFrozen=b.ice>=W.LOAD_BEARING
    b.winterThawMode=winterMode;b.winterSolar=solar
    if not b._tideScale then compileBodyInvariants(b) end
    b.tide=(0.5+0.5*semi)*spring*0.75*b._tideScale*visualMotion
    b.wave=clamp((b._calm+b._windGain*W.windStrength+0.10*W.rain)*b._exposure*visualMotion,0,1.45)
  end

  -- Match the adjoining authored SEA thermodynamics when it exists. Without
  -- cartridge boundary water, share the host-fragment visual thermal clock.
  -- This unifies the finite apron and far horizon while preserving their strict
  -- presentation-only (never gameplay/collision) status.
  local edgeSea=W._edgeSea
  -- Keep the synthetic apron and the bordering cartridge sea on one wave
  -- envelope / tide datum. Previously the apron copied ice but invented a
  -- separate SEA wave amplitude and tide, creating a visible 16px cliff at
  -- the map rim and a different crest when the root map changed.
  for _,b in ipairs(W.voidBodies or {}) do
    local wasIced=(tonumber(b.ice) or 0)>W.FULLY_THAWED_EPS
    b.ice=edgeSea and (tonumber(edgeSea.ice) or 0) or (tonumber(W.visualIce) or 0)
    b.temp=edgeSea and (tonumber(edgeSea.temp) or baseTemp) or (tonumber(W.visualTemp) or baseTemp)
    b.loadBearing=false;b.presentationFrozen=b.ice>=W.LOAD_BEARING
    if edgeSea then
      -- A different post-thaw ramp rescales the same copied wave envelope into
      -- different geometric heights. Use the adjacent authored water's clock.
      b.waveResume=tonumber(edgeSea.waveResume) or 0
    else
      -- A newly enabled/rebuilt void apron must join the CURRENT host-art
      -- thaw clock, rather than start a second ramp from its fresh descriptor.
      -- visualIce is the authoritative cosmetic ice source in this branch;
      -- its waveResume was updated above on the exact same thermal frame.
      b.waveResume=tonumber(W.visualWaveResume) or 0
    end
    local motion=b.ice>W.FULLY_THAWED_EPS and 0 or smooth(b.waveResume or 0)
    -- The nearest surface inherits authored tide/wave only while liquid.
    if not b._tideScale then compileBodyInvariants(b) end
    b.tide=edgeSea and (tonumber(edgeSea.tide) or 0)
      or (0.5+0.5*semi)*spring*0.75*b._tideScale*motion
    b.wave=edgeSea and (tonumber(edgeSea.wave) or 0)
      or clamp(b._calm+b._windGain*W.windStrength+0.10*W.rain,0,1.45)*b._exposure*motion
    b.waveKind=edgeSea and edgeSea.kind or nil
  end
  if W.outerSea then
    local src=W.voidBodies and W.voidBodies[1]
    W.outerSea.ice=src and src.ice or (edgeSea and (tonumber(edgeSea.ice) or 0) or (tonumber(W.visualIce) or 0))
    W.outerSea.temp=src and src.temp or (edgeSea and (tonumber(edgeSea.temp) or baseTemp) or (tonumber(W.visualTemp) or baseTemp))
    W.outerSea.loadBearing=false;W.outerSea.presentationFrozen=W.outerSea.ice>=W.LOAD_BEARING
    W.outerSea.waveResume=src and src.waveResume or W.visualWaveResume
    W.outerSea.tide=src and src.tide or 0;W.outerSea.wave=src and src.wave or 0
    W.outerSea.waveKind=src and src.waveKind or nil
  end
  spawnRipples(dt)
end

function W.sample()
  local area,ice,wave,tide=0,0,0,0
  for _,b in ipairs(W.bodies) do area=area+b.area;ice=ice+b.ice*b.area;wave=wave+b.wave*b.area;tide=tide+b.tide*b.area end
  if area>0 then ice,wave,tide=ice/area,wave/area,tide/area end
  local voidCells=0;for _,b in ipairs(W.voidBodies or {}) do voidCells=voidCells+(tonumber(b.area) or 0) end
  local hostTiles=0;for _,b in ipairs(W.hostBodies or {}) do hostTiles=hostTiles+#(b.cells or {}) end
  return {bodies=#W.bodies,cells=area,hostBodies=#(W.hostBodies or {}),hostTiles=hostTiles,voidBodies=#(W.voidBodies or {}),voidCells=voidCells,renderBodies=#(W.renderBodies or W.bodies),outerSea=W.outerSea~=nil,outerSeaRange=W.outerSea and W.outerSea.range or 0,ice=ice,liquid=1-ice,wave=wave,tide=tide,windX=W.windX,windZ=W.windZ,wind=W.windStrength,rain=W.rain,ripples=#W.ripples,moonPhase=W.moonPhase,fresh=W.observationAge<=W.OBSERVATION_TTL}
end
function W.rippleState() return W.ripples end
function W.topologyRevision() return tonumber(W.topologySerial) or 0 end

-- Map-edge connection checks happen before movement.collision in both host
-- generations. Bridge only that preflight so a walker can continue across a
-- connected-map seam when the exact DESTINATION water cell is already
-- load-bearing ice. Liquid water remains vanilla-blocked.
local function installConnectionIceBridge()
  if W._connectionBridgeInstalled then return true end
  local installed=false
  do
    local ok,O=pcall(require,"src.world.OverworldController")
    if ok and O and type(O.crossConnection)=="function" and not W._gen1CrossOrig then
      local orig=O.crossConnection;W._gen1CrossOrig=orig
      O.crossConnection=function(self,dir,conn)
        local p=self and self.player
        if p and not p.surfing and presentationEnabled() and self.connectionLanding then
          local okL,dest,ts,x,y=pcall(self.connectionLanding,self,dir)
          if okL and dest and x~=nil and y~=nil and W.isLoadBearingMapCell(dest,x,y) then
            local was=p.surfing;p.surfing=true
            local okR,a,b,c=pcall(orig,self,dir,conn)
            p.surfing=was;if self.player and self.player~=p then self.player.surfing=was end
            if not okR then error(a,0) end
            return a,b,c
          end
        end
        return orig(self,dir,conn)
      end
      installed=true
    end
  end
  do
    local ok,W2=pcall(require,"src.world.gen2.World")
    local okM,M2=pcall(require,"src.world.gen2.Map")
    if ok and okM and W2 and M2 and type(W2.tryConnection)=="function" and type(M2.connectionLanding)=="function" and not W._gen2CrossOrig then
      local orig=W2.tryConnection;W._gen2CrossOrig=orig
      local connName={up="north",down="south",left="west",right="east"}
      W2.tryConnection=function(self,dir)
        local old=self and self.playerState
        local surfing=old=="surf" or old=="surf_pika"
        if self and self.map and self.player and not surfing and presentationEnabled() then
          local conn=self.map:connection(connName[dir])
          local dest=conn and conn.mapId and self.maps and self.maps[conn.mapId]
          if dest then
            local okL,x,y=pcall(M2.connectionLanding,dest,conn,dir,self.player.cellX,self.player.cellY)
            if okL and x~=nil and y~=nil and W.isLoadBearingMapCell(dest,x,y) then
              self.playerState="surf"
              local okR,a,b,c=pcall(orig,self,dir)
              self.playerState=old
              if not okR then error(a,0) end
              return a,b,c
            end
          end
        end
        return orig(self,dir)
      end
      installed=true
    end
  end
  W._connectionBridgeInstalled=installed
  return installed
end
W.installConnectionIceBridge=installConnectionIceBridge

-- Exact Gen1Recomp 0.2.53 hook contract: ctx contains map/mover/fromX/fromY/
-- toX/toY/reason. We only widen a vanilla TILE refusal on a cartridge water
-- cell, only for the observed player, and never an entity/bounds refusal.
function W.installHooks()
  installConnectionIceBridge()
  if W._hookInstalled then return true end
  if not (mod and mod.hooks and type(mod.hooks.wrap)=="function") then return W._connectionBridgeInstalled==true end
  local ok=pcall(function()
    mod.hooks:wrap("movement.collision",function(next,allowed,ctx)
      allowed=next(allowed,ctx)
      if not ctx or not W.observed or W.observationAge>W.OBSERVATION_TTL then return allowed end
      if W.player and ctx.mover~=W.player then return allowed end
      local surfer=(ctx.mover and ctx.mover.surfing) or
        (W._state and (W._state.playerState=='surf' or W._state.playerState=='surf_pika'))
      local map=ctx.map;local tx,tz=tonumber(ctx.toX),tonumber(ctx.toY)
      if not (map and tx and tz and type(map.isWaterCell)=="function") then return allowed end
      -- Never widen a bounds refusal even if another hook corrupted ctx.reason,
      -- and never trust a same-coordinate water body from a connected map. The
      -- exact authored map+cell must be present in the fresh hydrosphere lookup.
      if type(map.inBounds)=="function" then local okb,inside=pcall(map.inBounds,map,tx,tz);if not (okb and inside==true) then return allowed end end
      local okw,isw=pcall(map.isWaterCell,map,tx,tz);if not (okw and isw==true) then return allowed end
      local ice=W.isLoadBearingMapCell(map,tx,tz)
      if allowed then
        -- Normal cartridge surfing stays valid in the open channels; only
        -- entry into genuinely load-bearing authored chunks is rejected.
        if surfer and presentationEnabled() and ice then ctx.reason='weather_fx_surf_ice';return false end
        return allowed
      end
      if ctx.reason~='tile' or surfer then return allowed end
      if ice then ctx.reason="weather_fx_ice";return true end
      return allowed
    end)
  end)
  W._hookInstalled=ok and true or false;return W._hookInstalled
end

function W.invalidate()
  atlas703,layouts703,observation707={},{},nil
  W._state,W._rippleAcc=nil,nil
  W._fishPopulationMap,W._fishPopulationCount=nil,0
  rememberBodies();W.bodies={};W.voidBodies={};W.hostBodies={};W.renderBodies={};W.outerSea=nil;W.bodyByCell={};W.bodyByMapCell={};W._cellByWorld={};W._voidByCell={};W._hostByTile={};W.ripples={};W.observed=false;W.observationAge=1e9;W.player=nil;W.playerBody=nil;W._topologyKey=nil;W._edgeSea=nil;W.topologySerial=(tonumber(W.topologySerial) or 0)+1
end
return W
