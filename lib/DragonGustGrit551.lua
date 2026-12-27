-- A shallow wind-lofted mineral layer carried by the Dragon's outflow.
-- Window into the same world-space field used by the surface weather.
local V=...
local Cells=V.require('StormCells')
local DragonPassage=V.require('StormPassage551')
local ThunderPassage
local Ground=V.require('FrontGround550')
local Space=V.require('WeatherWorldSpace')
local Settings=V.require('Settings')
local Config=V.require('Config')
local Ownership=V.require('RendererOwnership')
local Light=V.require('WeatherLightingState')
local Incident=V.require('CloudIllumination533')
local Sky=V.require('CloudIllumination536')
local G={}
local fields=setmetatable({},{__mode='k'})
local min,max,ceil,sqrt,sin,cos=math.min,math.max,math.ceil,math.sqrt,math.sin,math.cos
local tau=2*math.pi
local function clamp01(x) return max(0,min(1,x)) end

local function field(cell,passage)
  local age,seed=cell.age,Cells.cloudSeed(cell)
  local old=fields[cell]
  if old and old.seed==seed and age>=old.age and age-old.age<1.5 then return old end
  local d=Cells.renderDescriptorInto(cell,cell.x,cell.z,{})
  local span=2.16
  local step=max(95,span*max(cell.rx,cell.rz)/33)
  local nx=max(3,ceil(span*cell.rx/step))
  local nz=max(3,ceil(span*cell.rz/step))
  local sx,sz=span*d.rx/nx,span*d.rz/nz
  local patches={age=age,seed=seed,rx=d.rx,rz=d.rz}
  local q,influence={},{}
  -- Reset to the same source sequence each update. Storm motion translates
  -- a fixed material lattice. The observer and map ID never seed positions.
  local state=1+(seed%2147483646)
  local function nextSample()
    state=(state*16807)%2147483647
    return state/2147483647
  end
  for j=0,nz-1 do
    for i=0,nx-1 do
      local along=(i+.5+.70*(nextSample()-.5)-.5*nx)*sx
      local across=(j+.5+.75*(nextSample()-.5)-.5*nz)*sz
      local width=sz*(.64+.23*nextSample())
      local phase=nextSample()*tau
      local wx=cell.x+d.vx*along-d.vz*across
      local wz=cell.z+d.vz*along+d.vx*across
      Cells.influenceInto(cell,wx,wz,influence)
      passage.sampleInto(cell,wx,wz,q,influence)
      local flux=q.edgeFlux or q.gritFlux
      if flux>.012 then
        -- Store normalized material coordinates so the footprint travels and
        -- expands with the source. Finite cloud-to-ground rain is independent.
        patches[#patches+1]={along=along/d.rx,across=across/d.rz,phase=phase,width=width,
          height=min(92,15+sx*.15)*(.65+.47*flux),flux=flux,wind=q.wind}
      end
    end
  end
  fields[cell]=patches
  return patches
end

local albedo={.71,.57,.40}
local function mapWater(map,x,z)
  if not (map and map.isWaterCell) then return nil end
  local cx,cz=math.floor(x/16),math.floor(z/16)
  local w=map.widthCells or (map.def and map.def.width and map.def.width*2) or 0
  local h=map.heightCells or (map.def and map.def.height and map.def.height*2) or 0
  if cx<0 or cz<0 or cx>=w or cz>=h then return nil end
  return map:isWaterCell(cx,cz)==true
end
local function waterAt(map,neighbors,x,z)
  local water=mapWater(map,x,z)
  if water~=nil then return water and 1 or 0 end
  for i=1,#neighbors do
    local entry=neighbors[i]
    water=mapWater(entry.map,x-(entry.ox or 0),z-(entry.oy or entry.oz or 0))
    if water~=nil then return water and 1 or 0 end
  end
  return 0
end
function G.emit(voxel,map,quad,n,cell)
  local thunder=cell.weather=='STORM'
  local passage=DragonPassage
  if thunder then
    ThunderPassage=ThunderPassage or V.require('StormPassage552')
    passage=ThunderPassage
  end
  if not passage.enabledFor(cell) or Settings.weatherDisabled() or not Config.weatherEnabled(cell.weather)
     or not Config.visual('precipitation') or not Ownership.enabled('PRECIP') then return n,0 end
  local strength=min(2.2,Settings.windIntensity()*Settings.intensity())
  local sandAmount=thunder and 0 or Settings.sandIntensity()
  if strength<=0 then return n,0 end
  local cx,cz=Space.toLocal(cell.x,cell.z,map and map.id)
  if not cx or not cz then return n,0 end
  local eye=voxel.eye
  local range=6800
  if (eye[1]-cx)^2+(eye[3]-cz)^2>(range+1.25*max(cell.rx,cell.rz))^2 then return n,0 end
  local patches=field(cell,passage)
  if #patches==0 then return n,0 end
  local environment=Light.peek()
  local sun=Incident.resolve(environment,'sun')
  local sky=sun and Sky.correct(environment,sun)
  if not sky then return n,0 end
  local exposure=min(1.6,max(.35,environment.skyExposure or 1))
  -- These droplets and grains are near the surface. Direct beams use the
  -- ground receiver after cloud and atmospheric attenuation.
  local sunFlux=environment.sunDirection[2]>0 and environment.receiverSunIntensity or 0
  local moonFlux=environment.moonDirection[2]>0 and environment.receiverMoonIntensity or 0
  local function channel(j)
    local direct=environment.directSunColor[j]*sunFlux+environment.moonlightColor[j]*moonFlux
    return exposure*(.84*sky.diffuseRGB[j]+.52*direct)
  end
  local r,g,b=channel(1),channel(2),channel(3)
  local atmos=V.require('DramalessAtmos')
  local scene,neighbors=atmos._VoxelScene,atmos._lastNeighbors or {}
  local phaseTime=cell.age
  local vx,vz=cell.vx,cell.vz
  local peak,sprayCount,mixedCount=0,0,0
  for i=1,#patches do
    local patch=patches[i]
    local cycle=patch.phase+phaseTime*.11*(.48+patch.wind)
    local along=patch.along*patches.rx+sin(cycle)*min(14,patch.height*.21)
    local across=patch.across*patches.rz+cos(cycle*.78)*min(9,patch.height*.14)
    local x,z=cx+vx*along-vz*across,cz+vz*along+vx*across
    local dx,dz=x-eye[1],z-eye[3]
    local distance=sqrt(dx*dx+dz*dz)
    local fade=clamp01((range-distance)/1550)
    if fade>.002 then
      local width=patch.width
      -- Neighboring crests sit in different oblique planes. Their upper
      -- edges curl downwind, keeping the bank legible from a side view.
      local turn=.42*cos(patch.phase+cycle*.22)
      local tx,tz=-vz*cos(turn)+vx*sin(turn),vx*cos(turn)+vz*sin(turn)
      local leftX,leftZ=x-tx*width,z-tz*width
      local rightX,rightZ=x+tx*width,z+tz*width
      local leftY=Ground(map,scene,leftX,leftZ)-1.4
      local rightY=Ground(map,scene,rightX,rightZ)-1.4
      local h=patch.height*(.80+.20*sin(cycle))
      local lean=h*(.35+.55*patch.wind)
      local opacity=clamp01(.88*strength*patch.flux*fade)
      -- Sample the footprint below the travelling crest. At shores both
      -- wind-borne materials can cross the boundary, with finite coverage.
      local water=(waterAt(map,neighbors,leftX,leftZ)+waterAt(map,neighbors,rightX,rightZ)
        +2*waterAt(map,neighbors,x,z)
        +2*waterAt(map,neighbors,(leftX+x)*.5,(leftZ+z)*.5)
        +2*waterAt(map,neighbors,(rightX+x)*.5,(rightZ+z)*.5))/8
      if water<1 and sandAmount>0 then
        n=quad(n,leftX,leftY,leftZ,rightX,rightY,rightZ,
          rightX+vx*lean,rightY+h,rightZ+vz*lean,leftX+vx*lean,leftY+h,leftZ+vz*lean,
          10,clamp01(opacity*sandAmount*(1-water)),min(1,r*albedo[1]),min(1,g*albedo[2]),min(1,b*albedo[3]),1)
        peak=max(peak,patch.flux)
      end
      if water>0 then
        local crest=h*.49
        n=quad(n,leftX,leftY,leftZ,rightX,rightY,rightZ,
          rightX+vx*lean,rightY+crest,rightZ+vz*lean,leftX+vx*lean,leftY+crest,leftZ+vz*lean,
          11,opacity*.72*water,min(1,r*.96),min(1,g*.96),min(1,b*.96),1)
        sprayCount=sprayCount+1
        if water<1 then mixedCount=mixedCount+1 end
        peak=max(peak,patch.flux)
      end
    end
  end
  return n,peak,sprayCount,mixedCount
end
return G
