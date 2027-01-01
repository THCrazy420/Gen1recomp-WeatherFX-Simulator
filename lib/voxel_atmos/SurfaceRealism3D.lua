-- Weather FX 8.5.6 — persistent surface-detail renderer.
--
-- This module owns only lightweight PRESENTATION for persistent accumulated
-- snow. EnvironmentSurface / snowState remain the simulation authorities.
-- The old CinematicAtmos snow-pack pass was intentionally disabled after a
-- host-specific pink-line artifact; this replacement uses its own shader and
-- world-space deterministic patch mesh so accumulation can return without
-- sharing puddle materials or creating another snow simulation.
local V=...
local R={_mesh=nil,_key=nil,_shader=nil,_verts=0,_patches=0,_last={},
  _rimeMesh=nil,_rimeCap=0,_rimeShader=nil,_rimeRows={},_rimeCount=0,_rimeLastT=-1e9,_rimeLast={}}
local floor,max,min,sqrt,sin,cos,abs,pi,atan=math.floor,math.max,math.min,math.sqrt,math.sin,math.cos,math.abs,math.pi,math.atan
local TAU=pi*2
local function req(n) local ok,m=pcall(V.require,n);return ok and m or nil end
local function safe(fn,...) local ok,a,b,c=pcall(fn,...);return ok,a,b,c end
local function clamp(x,a,b)x=tonumber(x)or 0;if x<a then return a elseif x>b then return b end return x end
local function atan2(y,x)
  if math.atan2 then return math.atan2(y,x) end
  x,y=tonumber(x) or 0,tonumber(y) or 0
  if x>0 then return atan(y/x) end
  if x<0 then return atan(y/x)+(y>=0 and pi or -pi) end
  if y>0 then return pi*.5 elseif y<0 then return -pi*.5 end
  return 0
end
local function hash2(x,z,s)
  local n=sin((tonumber(x)or 0)*12.9898+(tonumber(z)or 0)*78.233+(tonumber(s)or 0)*37.719)*43758.5453
  return n-floor(n)
end
local function mapDims(map)
  if not map then return 0,0 end
  local w,h=tonumber(map.widthCells),tonumber(map.heightCells)
  if (not w or w<=0) and map.def then local q=tonumber(map.def.width);if q and q>0 then w=q*2 end end
  if (not h or h<=0) and map.def then local q=tonumber(map.def.height);if q and q>0 then h=q*2 end end
  return max(0,floor(w or 0)),max(0,floor(h or 0))
end
local function shapeMode()
  local S=req('Settings');if S and S.snowPackShape then local ok,v=pcall(S.snowPackShape);if ok then return tostring(v or 'natural'):lower() end end
  return 'natural'
end
local GROUND=.145
local function tileGround(map,cx,cz,shapes)
  if not map then return nil end
  if map.inBounds then local ok,v=pcall(map.inBounds,map,cx,cz);if ok and not v then return nil end end
  if map.isWaterCell then local ok,v=pcall(map.isWaterCell,map,cx,cz);if ok and v==true then return nil end end
  -- Prefer the host's existing tile classifier when it is available. Raised
  -- props / stairs / water remain excluded just like the old puddle placement.
  -- Gen 2's `cellTile` deliberately returns a COLL_* collision byte, not a
  -- Gen 1 tile id. Feeding that byte into TileShape is a category error and in
  -- native Crystal rejected every snow cell. The shared host predicate
  -- `isWaterCell` above is authoritative on both games; use TileShape only on
  -- Gen 1-style maps (no `cellCollision` method) for raised/stair exclusion.
  local gen2CollisionGrid=type(map.cellCollision)=='function'
  if shapes and map.cellTile and not gen2CollisionGrid then
      local ok2,tile=pcall(map.cellTile,map,cx,cz)
      local sh=ok2 and shapes[tile] or nil
      if sh then
        if sh.art=='stair' or sh.art=='water' then return nil end
        local h=tonumber(sh.h) or 0
        if abs(h)>.001 then return nil end
      end
  end
  return GROUND
end
local FORMAT={{'VertexPosition','float',3},{'SnowData','float',4}}
local SHADER=[[
varying vec2 vLocal;
varying float vSeed;
varying float vDepth;
varying vec2 vWorld;
#ifdef VERTEX
uniform mat4 vp;
uniform vec3 curve;
uniform float cover;
uniform float shapeDetail;
attribute vec4 SnowData; // cell-local x,z ; deterministic cell seed ; authored shallow depth
vec4 position(mat4 transform_projection, vec4 vertex_position){
  vLocal=SnowData.xy;vSeed=SnowData.z;vWorld=vertex_position.xz;
  // Snow accumulation hugs the ground. It is a thin sheet with tiny depth
  // variation, not a collection of raised circular/elliptical mounds.
  float micro=.88+.12*sin(vSeed*37.0+SnowData.x*1.7+SnowData.y*2.1);
  float h=cover*SnowData.w*mix(.42,.72,shapeDetail)*micro;
  vec4 w=vec4(vertex_position.x,vertex_position.y+h,vertex_position.z,1.0);
  vDepth=h;
  if(curve.z>0.0){vec2 cd=w.xz-curve.xy;w.y-=dot(cd,cd)*curve.z;}
  return vp*w;
}
#endif
#ifdef PIXEL
uniform float cover;
uniform float shapeDetail;
uniform vec3 snowColor;
uniform vec3 lightColor;
float hash21(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453123);}
float valueNoise(vec2 p){
  vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);
  float a=hash21(i),b=hash21(i+vec2(1.0,0.0));
  float c=hash21(i+vec2(0.0,1.0)),d=hash21(i+vec2(1.0,1.0));
  return mix(mix(a,b,f.x),mix(c,d,f.x),f.y);
}
vec4 effect(vec4 color,Image tex,vec2 tc,vec2 sc){
  // Static 2D world noise, not a wind-aligned sine sheet. The previous shader
  // generated long evenly spaced diagonal bands; live wind veer then made those
  // bands slide one way and back across the entire world. Wind redistribution
  // belongs to persistent SnowPack, while this continuity layer stays fixed.
  float n0=valueNoise(vWorld*.020+vec2(11.7,4.3));
  float n1=valueNoise(vWorld*.052+vec2(-7.1,19.8));
  float n2=valueNoise(vWorld*.118+vec2(31.2,-13.5));
  float fine=valueNoise(vWorld*.235+vec2(vSeed*3.7,vSeed*5.1));
  float field=clamp(n0*.47+n1*.30+n2*.16+fine*.07,0.0,1.0);
  float c=clamp(cover,0.0,1.0);
  float threshold=mix(.83,.12,pow(c,.78));
  float feather=mix(.035,.055,shapeDetail);
  float mask=smoothstep(threshold-feather,threshold+feather,field);
  // Mature cover closes most remaining holes, but keeps small irregular exposed
  // pockets from the same static world field. No coherent ruler-straight lanes.
  float fullBlanket=smoothstep(.82,.99,c);
  float pocket=valueNoise(vWorld*.073+vec2(83.4,-27.6));
  float highMask=smoothstep(.18,.38,pocket);
  mask=mix(mask,max(mask,highMask*.92),fullBlanket);
  float blanketFloor=fullBlanket*.68*(.94+.06*n1);
  mask=max(mask,blanketFloor);
  if(mask<=.003) discard;

  // Small static crust/grain variation gives packed snow depth without animated
  // global striping. Only lighting may change over time.
  float edgeBand=smoothstep(.025,.20,mask)*(1.0-smoothstep(.56,.94,mask));
  float lee=.46+.18*n0+.12*n2;
  float ridge=clamp(vDepth*3.4,0.0,1.0);
  float grain=.966+.018*(n2-.5)+.012*(fine-.5);
  vec3 shadow=vec3(.67,.74,.82);
  vec3 cSnow=mix(shadow,snowColor,.77+.12*ridge+.05*lee);
  cSnow=mix(cSnow,lightColor,.055+.095*ridge)*grain;
  cSnow=mix(cSnow,shadow,edgeBand*.075);
  float alpha=mask*(.94+.05*c);
  return vec4(cSnow,alpha)*color;
}
#endif
]]
local function shader()
  if R._shader~=nil then return R._shader or nil end
  if not (love and love.graphics and love.graphics.newShader) then R._shader=false;return nil end
  local ok,s=safe(love.graphics.newShader,SHADER);R._shader=ok and s or false;if not ok then R._shaderError=tostring(s) end
  return R._shader or nil
end
local function mapKey(map,neighbors,mode)
  local out={tostring(map and (map.id or map) or 'nil'),mode}
  for _,nb in ipairs(neighbors or {}) do out[#out+1]=table.concat({tostring(nb.map and (nb.map.id or nb.map) or 'nil'),tostring(nb.ox or 0),tostring(nb.oy or 0)},':') end
  return table.concat(out,'|')
end
-- Plain 3D ground passes share the same live topology. Keep a single
-- snapshot, including object identity when the stream replaces a map with
-- another copy under the same ID. Never retain an archive of visited maps.
local terrain={}
local serial=0
local function changedAt(i,map,x,z)
  local w,h=mapDims(map)
  local rev=map and map.revision
  local fallback,version,stream=map and map._revision,map and map.version,map and map.serial
  local id=map and map.id
  local tileset=map and map.tileset
  local tilesetID=type(tileset)=='table' and tileset.id or nil
  local old=terrain[i]
  if old and old.map==map and old.id==id and old.rev==rev and old.w==w and old.h==h
    and old.fallback==fallback and old.version==version and old.stream==stream
    and old.x==x and old.z==z and old.tileset==tileset and old.tilesetID==tilesetID then return false end
  terrain[i]={map=map,id=id,rev=rev,w=w,h=h,x=x,z=z,
    fallback=fallback,version=version,stream=stream,tileset=tileset,tilesetID=tilesetID}
  return true
end
function R.groundRevision703(map,neighbors)
  local changed=changedAt(1,map,0,0)
  local n=1
  if neighbors then
    for _,nb in ipairs(neighbors) do
      n=n+1
      if changedAt(n,nb.map,nb.ox or 0,nb.oy or 0) then changed=true end
    end
  end
  for k=#terrain,n+1,-1 do terrain[k]=nil;changed=true end
  local seasons=req('Seasons')
  local season=seasons and seasons.id
  if not season and seasons and seasons.current then
    local ok,value=pcall(seasons.current)
    if ok then season=value end
  end
  local settings=req('Settings')
  local enabled=settings and settings.get and settings.get('seasons')
  if changed or terrain.season~=season or terrain.enabled~=enabled then
    terrain.season,terrain.enabled=season,enabled
    serial=serial+1
  end
  return serial
end

-- Upload one exact set of world bounds and material values per cell.
-- The six corners and their winding are identical to the expanded mesh.
-- Inject only the input adapter so both paths share the same snow shader.
local instanceFormat={{'SnowBounds','float',4},{'SnowMaterial','float',3}}
local cardFormat={{'VertexPosition','float',2}}
local corners={{-1,-1},{1,-1},{1,1},{-1,-1},{1,1},{-1,1}}
local function instanceShader()
  if R._instanceShader then return R._instanceShader end
  local source,n=SHADER:gsub('attribute vec4 SnowData;[^\n]*\nvec4 position[^\n]*{',[[
attribute vec4 SnowBounds;
attribute vec3 SnowMaterial;
vec4 position(mat4 transform_projection, vec4 corner){
  vec4 SnowData=vec4(corner.xy,SnowMaterial.yz);
  vec4 vertex_position=vec4(corner.x<0.0 ? SnowBounds.x : SnowBounds.z,
    SnowMaterial.x,corner.y<0.0 ? SnowBounds.y : SnowBounds.w,1.0);]])
  if n~=1 then return nil end
  local ok,s=safe(love.graphics.newShader,source)
  if ok and s then R._instanceShader=s;return s end
end
local function release(obj)
  if obj and obj.release then safe(obj.release,obj) end
end
local function releaseSnowMesh()
  release(R._mesh);release(R._cells)
  R._mesh,R._cells,R._key=nil,nil,nil
end
local function material(cx,cz,salt,mode)
  local seed=hash2(cx,cz,702+salt)
  local depth=(mode=='classic') and (.07+hash2(cx,cz,709+salt)*.07)
    or (mode=='realistic' and (.09+hash2(cx,cz,709+salt)*.10))
    or (.08+hash2(cx,cz,709+salt)*.085)
  return seed,depth
end
-- Keep one numeric index per eligible cell until the exact count is known.
-- Upload via bounded batches rather than retaining a Lua table per patch.
local scratch={}
local function uploadCells(cells,ids,groups,mode)
  local count,first=0,1
  for _,group in ipairs(groups) do
    for i=group.first,group.last do
      local cz=floor(ids[i]/group.w)
      local cx=ids[i]-cz*group.w
      local x,z=group.ox+cx*16,group.oz+cz*16
      local seed,depth=material(cx,cz,group.salt,mode)
      count=count+1
      local row=scratch[count]
      if not row then row={};scratch[count]=row end
      row[1],row[2],row[3],row[4]=x,z,x+16,z+16
      row[5],row[6],row[7]=GROUND+.003,seed,depth
      if count==512 or i==#ids then
        cells:setVertices(scratch,first,count)
        first,count=first+count,0
      end
    end
  end
end
local function makeCard(ids,groups,mode)
  local ok,mesh=safe(love.graphics.newMesh,cardFormat,corners,'triangles','static')
  if not (ok and mesh and mesh.attachAttribute) then if ok then release(mesh) end;return end
  local good,cells=safe(love.graphics.newMesh,instanceFormat,#ids,'points','static')
  if not (good and cells) then release(mesh);return end
  if not safe(uploadCells,cells,ids,groups,mode)
    or not safe(mesh.attachAttribute,mesh,'SnowBounds',cells,'perinstance')
    or not safe(mesh.attachAttribute,mesh,'SnowMaterial',cells,'perinstance') then
    release(mesh);release(cells);return
  end
  R._mesh,R._cells=mesh,cells
  return true
end
local function build(map,neighbors,mode,instanced)
  local verts={};local patches=0
  local groups=instanced and {}
  local T=req('TileShape')
  local shapeCache=setmetatable({}, {__mode='k'})
  local function add(one,ox,oz,salt)
    if not one then return end
    local w,h=mapDims(one);ox,oz=tonumber(ox)or 0,tonumber(oz)or 0
    local first=patches+1
    local shapes=nil
    if T and T.forMap then
      shapes=shapeCache[one]
      if shapes==nil then local ok,q=pcall(T.forMap,one);shapes=ok and q or false;shapeCache[one]=shapes end
      if shapes==false then shapes=nil end
    end
    -- One shallow quad per eligible ground cell. The shader owns accumulation
    -- breakup with one continuous world-space field, so adjacent cells merge
    -- naturally instead of becoming repeated round/oval humps.
    for cz=0,h-1 do for cx=0,w-1 do
      local gy=tileGround(one,cx,cz,shapes)
      if gy then
        if instanced then
          verts[#verts+1]=cz*w+cx
        else
          local seed,depth=material(cx,cz,salt,mode)
          local x0=ox+cx*16;local z0=oz+cz*16;local x1=x0+16;local z1=z0+16
          local y=gy+.003
          local a={x0,y,z0,-1,-1,seed,depth};local b={x1,y,z0,1,-1,seed,depth}
          local c={x1,y,z1,1,1,seed,depth};local d={x0,y,z1,-1,1,seed,depth}
          verts[#verts+1]=a;verts[#verts+1]=b;verts[#verts+1]=c
          verts[#verts+1]=a;verts[#verts+1]=c;verts[#verts+1]=d
        end
        patches=patches+1
      end
    end end
    if instanced and first<=patches then
      groups[#groups+1]={first=first,last=patches,w=w,ox=ox,oz=oz,salt=salt}
    end
  end
  add(map,0,0,0);for i,nb in ipairs(neighbors or {}) do add(nb.map,nb.ox or 0,nb.oy or 0,i*31) end
  return verts,patches,groups
end
function R.draw(V3,frame,map,neighbors,cover)
  cover=clamp(cover,0,1);if cover<=.012 or not (V3 and V3.vp and love and love.graphics) then R._last={cover=cover,patches=0,vertices=0,drawn=false};return false end
  local settings=req('Settings')
  local plain=settings and settings.weatherStyle and settings.weatherStyle()=='3d'
  local instanced=plain and not R._instanceFailed and love.graphics.drawInstanced and true or false
  local sh
  if instanced then
    sh=instanceShader()
    if not sh then R._instanceFailed=true;instanced=false end
  end
  sh=sh or shader();if not sh then return false end
  local mode=shapeMode()
  local key=plain and ('ground703:'..R.groundRevision703(map,neighbors)..':'..mode..(instanced and ':i' or ':v')) or mapKey(map,neighbors,mode)
  if not R._mesh or R._key~=key then
    -- An empty map (open water, for example) needs no mesh. Probe again
    -- periodically for older hosts which fill in terrain without revisions.
    if plain and R._key==key and (R._emptyFrames or 0)>0 then
      R._emptyFrames=R._emptyFrames-1
      R._last={cover=cover,patches=0,vertices=0,drawn=false}
      return false
    end
    releaseSnowMesh()
    local verts,patches,groups=build(map,neighbors,mode,instanced)
    R._patches=patches;R._verts=patches*6
    if patches==0 then
      R._key=key;R._emptyFrames=30
      R._last={cover=cover,patches=0,vertices=0,drawn=false}
      return false
    end
    if instanced then
      if not makeCard(verts,groups,mode) then
        R._instanceFailed=true
        return R.draw(V3,frame,map,neighbors,cover)
      end
    else
      local ok,m=safe(love.graphics.newMesh,FORMAT,verts,'triangles','static')
      if not(ok and m)then R._lastError=tostring(m);return false end
      R._mesh=m
    end
    R._key=key
  end
  local prevShader=love.graphics.getShader and love.graphics.getShader() or nil
  local dc,dw;if love.graphics.getDepthMode then dc,dw=love.graphics.getDepthMode() end
  local bm,ba;if love.graphics.getBlendMode then bm,ba=love.graphics.getBlendMode() end
  safe(love.graphics.setBlendMode,'alpha','alphamultiply');safe(love.graphics.setDepthMode,'lequal',false)
  local began=false;if V3.beginEffect then local ok,v=safe(V3.beginEffect,sh);began=ok and v==true end;if not began then safe(love.graphics.setShader,sh) end
  safe(sh.send,sh,'vp','row',V3.vp)
  local curve={tonumber(V3.curveX) or 0,tonumber(V3.curveZ) or 0,tonumber(V3.curveK) or 0}
  safe(sh.send,sh,'curve',curve);safe(sh.send,sh,'cover',cover);safe(sh.send,sh,'shapeDetail',mode=='realistic' and 1 or (mode=='natural' and .62 or .12))
  local tint={.91,.95,.98};local CE=req('CelestialEngine');if CE and CE.state then local ok,s=pcall(CE.state);if ok and s and s.mainLight and s.mainLight.color then tint=s.mainLight.color end end
  safe(sh.send,sh,'snowColor',{.82,.88,.92});safe(sh.send,sh,'lightColor',{min(1,.88+(tint[1]or 1)*.10),min(1,.91+(tint[2]or 1)*.08),min(1,.94+(tint[3]or 1)*.06)});safe(sh.send,sh,'time',tonumber(frame and frame.time)or 0)
  local okDraw
  if instanced then okDraw=safe(love.graphics.drawInstanced,R._mesh,R._patches)
  else okDraw=safe(love.graphics.draw,R._mesh) end
  if began and V3.endEffect then safe(V3.endEffect) elseif prevShader then safe(love.graphics.setShader,prevShader) else safe(love.graphics.setShader) end
  if dc then safe(love.graphics.setDepthMode,dc,dw) end;if bm then safe(love.graphics.setBlendMode,bm,ba) end
  if instanced and not okDraw then
    R._instanceFailed=true;releaseSnowMesh()
    return R.draw(V3,frame,map,neighbors,cover)
  end
  R._last={cover=cover,patches=R._patches,vertices=R._verts,drawn=okDraw==true,mode=mode}
  return okDraw==true
end

-- V44 freezing-fog contact closure. Rime consumes EnvironmentSurface's
-- dedicated persistent `rime` state; ordinary clear-night frost remains a
-- separate material and therefore cannot silently become freezing-fog rime.
-- A bounded streamed mesh turns only those persisted cells into small
-- windward edge strips/fringes.  Geometry is fixed in world space and is
-- converted back into the current connected-map frame at draw time.
local RIME_FORMAT={{'VertexPosition','float',3},{'RimeData','float',4}}
-- Research 477/334: rime is a rough WINDWARD EDGE material, not a ground card.
-- Keep every generated strip well below one quarter tile so FPV can approach it
-- without turning a near-plane patch into the historic giant white-stick/slab.
-- The offset sits close to the 8-unit tile edge; open ground is both much
-- smaller and more selective than structural/canopy accretion.
local RIME_GEOMETRY={
  structural={half=1.65,depth=.22,height=.28,offset=7.05},
  canopy={half=1.25,depth=.18,height=.32,offset=6.90},
  open={half=.55,depth=.11,height=0,offset=6.75,minRime=.30,admit=.58},
}
R._rimeGeometry=RIME_GEOMETRY
local RIME_SHADER=[[
varying float vFrost;
varying float vSeed;
varying float vKind;
varying vec2 vWorld;
#ifdef VERTEX
uniform mat4 vp;
uniform vec3 curve;
attribute vec4 RimeData; // frost amount, deterministic seed, surface kind, spare
vec4 position(mat4 transform_projection, vec4 vertex_position){
  vFrost=RimeData.x;vSeed=RimeData.y;vKind=RimeData.z;vWorld=vertex_position.xz;
  vec4 w=vec4(vertex_position.xyz,1.0);
  if(curve.z>0.0){vec2 cd=w.xz-curve.xy;w.y-=dot(cd,cd)*curve.z;}
  return vp*w;
}
#endif
#ifdef PIXEL
uniform vec3 lightColor;
float h21(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453123);}
vec4 effect(vec4 color,Image tex,vec2 tc,vec2 sc){
  float grain=h21(floor(vWorld*.72)+vec2(vSeed*19.0,vSeed*31.0));
  float rough=.86+.14*grain;
  vec3 cold=vec3(.84,.91,.95);
  vec3 white=vec3(.96,.98,1.0);
  vec3 c=mix(cold,white,.48+.28*clamp(vFrost,0.0,1.0));
  c=mix(c,lightColor,.08+.10*grain)*rough;
  float a=clamp(vFrost,0.0,1.0)*(.27+.16*grain);
  // Vegetation/open ground stay more translucent; hard exposed edges carry the
  // strongest trapped-air whitening without becoming opaque white cards.
  if(vKind>1.5 && vKind<2.5) a*=.86;
  if(vKind<1.5) a*=.68;
  return vec4(c,a)*color;
}
#endif
]]
local function rimeShader()
  if R._rimeShader~=nil then return R._rimeShader or nil end
  if not(love and love.graphics and love.graphics.newShader) then R._rimeShader=false;return nil end
  local ok,q=safe(love.graphics.newShader,RIME_SHADER);R._rimeShader=ok and q or false
  if not ok then R._rimeError=tostring(q) end
  return R._rimeShader or nil
end
local function rimePush(x,y,z,frost,seed,kind)
  local n=R._rimeCount+1;R._rimeCount=n
  local q=R._rimeRows[n] or {0,0,0,0,0,0,0};R._rimeRows[n]=q
  q[1],q[2],q[3],q[4],q[5],q[6],q[7]=x,y,z,frost,seed,kind,0
end
local function rimeFlatQuad(cx,cy,cz,tx,tz,ux,uz,half,depth,frost,seed,kind)
  local ax,az=tx*half,tz*half;local bx,bz=ux*depth,uz*depth
  rimePush(cx-ax-bx,cy,cz-az-bz,frost,seed,kind);rimePush(cx+ax-bx,cy,cz+az-bz,frost,seed,kind);rimePush(cx+ax+bx,cy,cz+az+bz,frost,seed,kind)
  rimePush(cx-ax-bx,cy,cz-az-bz,frost,seed,kind);rimePush(cx+ax+bx,cy,cz+az+bz,frost,seed,kind);rimePush(cx-ax+bx,cy,cz-az+bz,frost,seed,kind)
end
local function rimeVerticalQuad(cx,cy,cz,tx,tz,half,height,frost,seed,kind)
  local ax,az=tx*half,tz*half
  rimePush(cx-ax,cy,cz-az,frost,seed,kind);rimePush(cx+ax,cy,cz+az,frost,seed,kind);rimePush(cx+ax,cy+height,cz+az,frost,seed,kind)
  rimePush(cx-ax,cy,cz-az,frost,seed,kind);rimePush(cx+ax,cy+height,cz+az,frost,seed,kind);rimePush(cx-ax,cy+height,cz-az,frost,seed,kind)
end
local rimeCells={}
local RIME_MIN=.035
local function rebuildRime(V3,frame,map)
  R._rimeCount=0
  local E=req('EnvironmentSurface');local F=req('FlatWorldInteraction');local W=req('WeatherWorldSpace');local WF=req('WindFlow')
  if not(E and F and F.sampleAt) then return 0 end
  local rows,count=rimeCells,0
  if E.collectRime then
    count=E.collectRime(640,RIME_MIN,rows)
  elseif E.snapshot then
    rows=E.snapshot(640) or {};count=#rows
  end
  if count==0 then return 0 end
  local focus=V3.focus or V3.player or V3.eye or {0,0,0}
  local fx,fz=tonumber(focus[1]) or 0,tonumber(focus[3]) or 0;local mid=map and map.id or nil
  local sample={}
  for i=1,count do
    local c=rows[i];local rime=clamp(tonumber(c and c.rime) or 0,0,1)
    if rime>RIME_MIN and c.x~=nil and c.z~=nil then
      local wwx,wwz=((tonumber(c.x) or 0)+.5)*16,((tonumber(c.z) or 0)+.5)*16
      local lx,lz=wwx,wwz;if W and W.toLocal then local ok,a,b=pcall(W.toLocal,wwx,wwz,mid);if ok then lx,lz=a,b end end
      local dx,dz=lx-fx,lz-fz
      if dx*dx+dz*dz<230*230 then
        -- Prefer the incident wind that CREATED this accretion. Current wind is
        -- only a backward-compatible fallback for old/partial surface rows.
        local wx,wz=tonumber(c.rimeX),tonumber(c.rimeZ)
        if not wx or not wz or wx*wx+wz*wz<1e-5 then
          local flow=WF and WF.sampleAt and WF.sampleAt(wwx,wwz) or nil
          wx,wz=tonumber(flow and flow.x) or .7071,tonumber(flow and flow.z) or .7071
        end
        local wl=sqrt(wx*wx+wz*wz);if wl<1e-5 then wx,wz,wl=.7071,.7071,1 end;wx,wz=wx/wl,wz/wl
        local ok,q=pcall(F.sampleAt,lx,lz,sample,wx,wz)
        if ok and q and not q.water then
          local exposure=clamp(tonumber(q.windExposure) or 1,.05,1.18)
          local strength=clamp((rime-.025)/.975,0,1)^.78*clamp(.54+.46*exposure,.2,1)
          if strength>.025 then
            local seed=hash2(tonumber(c.x) or 0,tonumber(c.z) or 0,944)
            local ux,uz=-wx,-wz;local tx,tz=-wz,wx
            local structural=q.solid or q.roof;local canopy=q.canopy==true
            local kind=structural and 3 or (canopy and 2 or 1)
            local gp=structural and RIME_GEOMETRY.structural or (canopy and RIME_GEOMETRY.canopy or RIME_GEOMETRY.open)
            -- Open terrain can carry a little rime, but it must not turn every
            -- seeded ground cell into a bright diagonal strip. Prefer actual
            -- object/canopy edges; admit only mature, deterministic micro-chips
            -- on open surfaces. This is presentation-only and never changes the
            -- persisted EnvironmentSurface rime truth.
            local renderEdge=structural or canopy or (rime>=gp.minRime and hash2(c.x,c.z,947)>=gp.admit)
            if renderEdge then
              local offset=gp.offset
              local cx,cz=lx+ux*offset,lz+uz*offset
              local gy=tonumber(q.groundY) or .145
              local half=gp.half*(.82+.24*seed)
              local depth=gp.depth*(.86+.22*hash2(c.x,c.z,948))
              rimeFlatQuad(cx,gy+.035,cz,tx,tz,ux,uz,half,depth,strength,seed,kind)
              -- A low broken lip gives structural/vegetation rime thickness in
              -- grazing views. Heights are intentionally sub-pixel-world scale
              -- compared with the player camera and cannot become a billboard.
              if (structural or canopy) and strength>.085 then
                local h=gp.height*(.78+.22*hash2(c.x,c.z,945))
                rimeVerticalQuad(cx,gy+.038,cz,tx,tz,half*.72,h,strength*.82,seed,kind)
              end
              -- One secondary crystalline chip only at mature coverage; keep it
              -- disjoint and tiny rather than lengthening the primary strip.
              if strength>.62 and hash2(c.x,c.z,946)>.62 then
                local side=(hash2(c.x,c.z,949)>.5) and 1 or -1
                local sx,sz=cx+tx*(half*.52*side),cz+tz*(half*.52*side)
                rimeFlatQuad(sx,gy+.045,sz,tx,tz,ux,uz,half*.28,depth*.78,strength*.62,seed+.17,kind)
              end
            end
          end
        end
      end
    end
  end
  return R._rimeCount
end
function R.drawRime(V3,frame,map,neighbors,outdoor)
  if outdoor==false or not(V3 and V3.vp and love and love.graphics) then R._rimeLast={drawn=false,vertices=0};return false end
  local S=req('Settings');if S and S.weatherMaterialsOn then local ok,v=pcall(S.weatherMaterialsOn);if ok and v==false then R._rimeLast={drawn=false,vertices=0,reason='materials-off'};return false end end
  local now=tonumber(frame and frame.time) or 0
  if R._rimeLastT<0 or now<R._rimeLastT or now-R._rimeLastT>=.28 then
    R._rimeDirty=true
    R._rimeLastT=now;rebuildRime(V3,frame,map)
  end
  local n=R._rimeCount;if n<3 then R._rimeLast={drawn=false,vertices=0};return false end
  local sh=rimeShader();if not sh then return false end
  if not R._rimeMesh or R._rimeCap<n then
    if R._rimeMesh and R._rimeMesh.release then safe(R._rimeMesh.release,R._rimeMesh) end
    R._rimeCap=floor(n*1.28)+48
    local ok,m=safe(love.graphics.newMesh,RIME_FORMAT,R._rimeCap,'triangles','stream');if not(ok and m) then R._rimeMesh=nil;return false end
    R._rimeMesh=m
    R._rimeDirty=true
  end
  -- Camera and lighting uniforms stay live between geometry rebuilds.
  -- Keep the upload pending if the mesh or its draw range failed to update.
  if R._rimeDirty then
    local mesh=R._rimeMesh
    local ok,result=safe(mesh.setVertices,mesh,R._rimeRows,1,n)
    if not ok or result==false then return false end
    if mesh.setDrawRange then
      ok,result=safe(mesh.setDrawRange,mesh,1,n)
      if not ok or result==false then return false end
    end
    R._rimeDirty=false
  end
  local prevShader=love.graphics.getShader and love.graphics.getShader() or nil
  local dc,dw;if love.graphics.getDepthMode then dc,dw=love.graphics.getDepthMode() end
  local bm,ba;if love.graphics.getBlendMode then bm,ba=love.graphics.getBlendMode() end
  safe(love.graphics.setBlendMode,'alpha','alphamultiply');safe(love.graphics.setDepthMode,'lequal',false)
  local began=false;if V3.beginEffect then local ok,v=safe(V3.beginEffect,sh);began=ok and v==true end;if not began then safe(love.graphics.setShader,sh) end
  safe(sh.send,sh,'vp','row',V3.vp);safe(sh.send,sh,'vp',V3.vp)
  safe(sh.send,sh,'curve',{tonumber(V3.curveX) or 0,tonumber(V3.curveZ) or 0,tonumber(V3.curveK) or 0})
  local tint={1,1,1};local CE=req('CelestialEngine');if CE and CE.state then local ok,q=pcall(CE.state);if ok and q and q.mainLight and q.mainLight.color then tint=q.mainLight.color end end
  safe(sh.send,sh,'lightColor',{min(1,.90+(tint[1]or 1)*.08),min(1,.93+(tint[2]or 1)*.06),min(1,.96+(tint[3]or 1)*.04)})
  local okDraw=safe(love.graphics.draw,R._rimeMesh)
  if began and V3.endEffect then safe(V3.endEffect) elseif prevShader then safe(love.graphics.setShader,prevShader) else safe(love.graphics.setShader) end
  if dc then safe(love.graphics.setDepthMode,dc,dw) end;if bm then safe(love.graphics.setBlendMode,bm,ba) end
  R._rimeLast={drawn=okDraw==true,vertices=n,cells=math.floor(n/6)}
  return okDraw==true
end

function R.status()return R._last end
function R.rimeStatus()return R._rimeLast end
function R.invalidate()
  releaseSnowMesh();release(R._instanceShader)
  R._instanceShader,R._instanceFailed=nil,nil
  terrain={};scratch={}
  release(R._shader);release(R._rimeMesh);release(R._rimeShader)
  R._shader,R._rimeMesh,R._rimeShader=nil,nil,nil
  R._rimeCap,R._rimeCount,R._rimeLastT=0,0,-1e9
  R._rimeDirty=false
  rimeCells={}
end
return R
