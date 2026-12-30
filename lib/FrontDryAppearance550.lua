local V=...
local Cells=V.require("StormCells")
local Space=V.require("WeatherWorldSpace")
local Light=V.require("WeatherLightingState")
local Settings=V.require("Settings")
local Config=V.require("Config")
local ground=V.require("FrontGround550")
local F={last={}}
local min,max,sin,cos,floor,sqrt=math.min,math.max,math.sin,math.cos,math.floor,math.sqrt
local tau=2*math.pi
local desc,sample={},{}
-- The dimensions are world units. Suspended fields, winds and mineral walls
-- each use a different transport law; the source owns orientation and age.
local bodies={
  SANDSTORM={kind=10,count=11,width=82,height=31,slope=.38,opacity=.63,albedo={.81,.59,.31},control='sandIntensity'},
  DUSTSTORM={kind=11,count=10,width=71,height=58,slope=.62,opacity=.47,albedo={.76,.65,.50},control='dustIntensity'},
  ASHFALL={kind=12,count=9,width=62,height=72,slope=.19,opacity=.37,albedo={.52,.51,.53},control='dustIntensity'},
  SMOG={kind=13,count=8,width=83,height=21,slope=.11,opacity=.43,albedo={.61,.61,.51},control='fogIntensity'},
  HAUNTED_MIST={kind=14,count=7,width=55,height=34,slope=.26,opacity=.56,albedo={.64,.66,.78},control='fogIntensity'},
  PSYSTORM={kind=15,count=8,width=61,height=154,slope=.27,opacity=.64,albedo={.31,.24,.55}},
  PLAIN_FRONT={leaves=9,packets=2,speed=.19,rise=3,halfWidth=20},
  BRAWL_WIND={leaves=22,packets=3,speed=.43,rise=12,halfWidth=13},
  STRONG_WINDS={leaves=25,packets=4,speed=.34,rise=16,halfWidth=31}
}
local patterns=setmetatable({},{__mode='k'})
local dragonGrit551
local function pattern(cell,total)
  local seed=Cells.cloudSeed(cell)
  local prior=patterns[cell]
  if prior and prior.seed==seed and #prior==total then return prior end
  local state=1+floor(math.abs(seed))%2147483646
  local function rng() state=(state*16807)%2147483647;return state/2147483647 end
  local out={seed=seed}
  for j=1,total do out[j]={u=rng(),v=rng(),w=rng(),phase=rng()*tau,lane=rng()-.5,size=.6+rng()*.8} end
  patterns[cell]=out
  return out
end
local function strength(p)
  if Settings.weatherDisabled() then return 0 end
  if p.control=='fogIntensity' then
    if not Config.visual('fog') or Settings.get('diagFog')=='off' then return 0 end
    return min(2.2,Settings.fogIntensity())
  end
  if p.kind==15 then return Config.visual('veil') and 1 or 0 end
  if not Config.visual('precipitation') then return 0 end
  local scale=p.control and Settings[p.control]() or Settings.windIntensity()
  return min(2.2,scale*Settings.intensity())
end
local function light(albedo,lit,j)
  return albedo[j]*(.10+.66*lit.skyAmbientColor[j]+.41*lit.sunIntensity*lit.directSunColor[j]+.38*lit.moonIntensity*lit.moonlightColor[j])
end
local function rgb(albedo,lit)
  return light(albedo,lit,1),light(albedo,lit,2),light(albedo,lit,3)
end
local leafColor={.62,.51,.30}
local function leaves(n,quad,cell,d,x,z,scene,map,p,lit,envelope)
  local count=p.leaves*p.packets
  local object=pattern(cell,count)
  local t=cell.age
  local r,g,b=rgb(leafColor,lit)
  local breadth=min(165,d.rz*.28)
  local travel=min(d.rx*.54,185)
  for j=1,count do
    local m=object[j];local packet=floor((j-1)/p.leaves)
    local pulse=(t*p.speed+packet*.37+m.u*.42)%1
    local along=(pulse-.5)*travel
    local cross=(packet/(p.packets-1)-.5)*breadth+m.lane*p.halfWidth+sin(pulse*5.4+m.phase)*3
    local wx=x+d.vx*along-d.vz*cross;local wz=z+d.vz*along+d.vx*cross
    local height=ground(map,scene,wx,wz)+1.4+p.rise*(.20+.8*m.w)*sin(pulse*math.pi)^1.3
    local spin=t*(3+m.w)+m.phase;local cs,sn=cos(spin),sin(spin)
    local dx,dz=d.vx*cs-d.vz*sn,d.vz*cs+d.vx*sn
    local size=1.3*m.size;local lx,lz=dx*size,dz*size;local sx,sz=-dz*size*.42,dx*size*.42
    local a=envelope*min(1,pulse*9,(1-pulse)*9)
    if cell.weather=='BRAWL_WIND' then a=a*(.13+.87*math.max(0,cos(t*.85+packet*1.7))^2) end
    n=quad(n,wx-lx,height,wz-lz,wx+sx,height+.45*size,wz+sz,wx+lx,height+.5*sn*size,wz+lz,wx-sx,height-.12*size,wz-sz,16,a,r,g,b,1)
  end
  return n
end
local function plumes(n,quad,cell,d,x,z,scene,map,p,lit,envelope,eye)
  local object=pattern(cell,p.count);local t=cell.age;local r,g,b=rgb(p.albedo,lit)
  local loft=p.kind==11 or p.kind==12
  -- Only the finite precipitation gate is consumed by the material.
  local maturity=d.precipMaturity or (Cells.precipMaturity and Cells.precipMaturity(cell))
  local sampler=maturity and Cells.wetFieldInto702 or Cells.influenceInto
  if maturity==0 then return n end
  local advance=min(180,d.rx*.49)
  local span=min(234,d.rz*.62)
  for j=1,#object do
    local m=object[j];local angle=m.phase+t*(p.kind==14 and .043 or .087)
    local along=(m.u-.5)*advance+sin(angle)*7
    local cross=(m.v-.5)*span
    if p.kind==10 then along=along*.42+12*cos(cross*.026) end
    if p.kind==14 then
      cross=(j%2==0 and 40 or -40)+cross*.32+9*sin(angle*.81)
    elseif p.kind==15 then
      -- Spiral rain curtains wrap the rising core. Motion is owned by
      -- the source age and seeded phase even when behind the camera.
      local turn=angle*.51+m.u*tau
      local orbit=min(d.rx*.49,85+88*m.w)
      along=along*.52+orbit*cos(turn)
      cross=cross*.63+orbit*sin(turn)
    end
    local wx=x+d.vx*along-d.vz*cross;local wz=z+d.vz*along+d.vx*cross
    sampler(cell,cell.x+(wx-x),cell.z+(wz-z),sample,maturity)
    local gate=min(1,max(0,sample.precip or 0)*2.6)
    if gate>.004 then
      local alt=ground(map,scene,wx,wz)-4+(loft and (2+7*m.w) or 0)
      local h=p.height*(.72+.40*m.size)*(1+.09*sin(angle*.66))
      local width=p.width*(.70+.45*m.size)
      local bearing=m.phase*.49-.72;local cs,sn=cos(bearing),sin(bearing)
      local dx,dz=-d.vz*cs+d.vx*sn,d.vx*cs+d.vz*sn
      local tilt=h*p.slope;local hx,hz=wx+d.vx*tilt,wz+d.vz*tilt
      if p.kind==15 then
        local drift=h*.38*sin(angle)
        hx,hz=hx-d.vz*drift,hz+d.vx*drift
        alt=alt+2+18*m.v
      end
      -- Fade razor-thin silhouettes near the sheet plane. The normal
      -- includes both wind lean and lateral drift. Looking around from
      -- one position must not change the material or its visibility.
      local nx,ny,nz=-dz*h,dz*(hx-wx)-dx*(hz-wz),dx*h
      local ex,ey,ez=eye[1]-(wx+hx)*.5,eye[2]-alt-h*.5,eye[3]-(wz+hz)*.5
      local projected=math.abs(nx*ex+ny*ey+nz*ez)
      local incidence=projected/sqrt(max(1,(nx*nx+ny*ny+nz*nz)*(ex*ex+ey*ey+ez*ez)))
      local fade=max(0,min(1,(incidence-.025)/.14))
      gate=gate*fade*fade*(3-2*fade)
      -- The fourth colour channel carries the persistent material clock.
      -- Discard invisible planes before filling the shared vertex buffer.
      if gate>.001 then n=quad(n,wx-width*dx,alt,wz-width*dz,wx+width*dx,alt,wz+width*dz,hx+width*dx,alt+h,hz+width*dz,hx-width*dx,alt+h,hz-width*dz,p.kind,envelope*gate*p.opacity,r,g,b,t) end
    end
  end
  return n
end
function F.emit(voxel,map,quad,n)
  local last=F.last;last.sources,last.vertices,last.weather=0,0,nil;last.serial=(last.serial or 0)+1
  last.gustVertices551,last.gustPeak551=0,0
  last.sprayCrests551,last.shoreCrests551=0,0
  last.gustVertices552,last.sprayCrests552=0,0
  if not (voxel and voxel.eye) then return n end
  local initial=n;local eye=voxel.eye
  local list=Cells.cells()
  for i=1,#list do
    local cell=list[i];local p=bodies[cell.weather]
    local thunder=cell.weather=='STORM' and Settings.get('stormPassage552')=='on'
    if cell.worldOwned and (thunder or (cell.weather=='DRAGONSTORM' and Settings.get('stormPassage551')=='on')) then
      dragonGrit551=dragonGrit551 or V.require('DragonGustGrit551')
      local before,peak,spray,mixed=n
      n,peak,spray,mixed=dragonGrit551.emit(voxel,map,quad,n,cell)
      if thunder then
        last.gustVertices552=last.gustVertices552+n-before
        last.sprayCrests552=last.sprayCrests552+(spray or 0)
      else
        last.gustVertices551=last.gustVertices551+n-before
        last.gustPeak551=max(last.gustPeak551,peak)
        last.sprayCrests551=last.sprayCrests551+(spray or 0)
        last.shoreCrests551=last.shoreCrests551+(mixed or 0)
      end
      if n>before then last.sources=last.sources+1;last.weather=cell.weather end
    elseif cell.worldOwned and p and Config.weatherEnabled(cell.weather) then
      local mapId=map and map.id
      local x,z=Space.toLocal(cell.x,cell.z,mapId)
      local distance=sqrt((x-eye[1])^2+(z-eye[3])^2)
      local range=p.leaves and 665 or 1780
      local envelope=strength(p)*min(1,max(0,(range-distance)/(range*.28)))
      if envelope>.002 then
        local d=Cells.renderDescriptorInto(cell,cell.x,cell.z,desc)
        envelope=envelope*min(1,d.amp*1.25)
        local scene=V.require('DramalessAtmos')._VoxelScene
        local before=n
        if p.leaves then n=leaves(n,quad,cell,d,x,z,scene,map,p,Light.peek(),envelope)
        else n=plumes(n,quad,cell,d,x,z,scene,map,p,Light.peek(),envelope,eye) end
        if n>before then last.sources=last.sources+1;last.weather=cell.weather end
      end
    end
  end
  last.vertices=n-initial
  return n
end
return F
