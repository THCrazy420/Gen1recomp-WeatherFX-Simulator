-- Private S550. Read-only air optics in the existing front-atmosphere mesh.
-- CLEAR submits only post-rain shafts of clean, sunlit haze at a genuine clearing.
local V=...
local Settings=V.require("Settings")
local Config=V.require("Config")
local Director=V.require("WeatherDirector")
local Fronts=V.require("Fronts")
local Space=V.require("WeatherWorldSpace")
local Light=V.require("WeatherLightingState")
local floor,min,max,sqrt,sin,cos=math.floor,math.min,math.max,math.sqrt,math.sin,math.cos
local A={last={}}
-- Relative bank width, height in world units, peak opacity and solar dependence.
local profiles={
  CLEAR={width=.77,height=24,alpha=.12,kind=20},
  SUNNY={width=.83,height=28,alpha=.21,kind=21,solar=true},
  HEATWAVE={width=.74,height=19,alpha=.48,kind=22,solar=true},
  HARSH_SUN={width=.9,height=38,alpha=.44,kind=23,solar=true},
  MIST={width=.78,height=23,alpha=.43,kind=24},
  FOG={width=1.02,height=59,alpha=.60,kind=25},
}
local function smooth(x) x=max(0,min(1,x)); return x*x*(3-2*x) end
local function seedFor(key)
  if A._key~=key then
    local h=7
    for i=1,#key do h=(h*131+key:byte(i))%1000003 end
    A._seed=h;A._key=key
  end
  return A._seed
end
local function noise(x,z,seed,salt)
  local value=(x*191+z*673+seed*37+salt*6211)%104729
  return ((value*value*17+26113*value+457)%104729)/104729
end
local function selectSource(mapId)
  local d=Director.peek()
  if not (d and d.active and d.lastMap==mapId) then return end
  if d.source=="legend" and d.owns and d.target=="HARSH_SUN" then
    return "HARSH_SUN","legend:"..mapId..":"..tostring(d.serial),1,1
  end
  -- Dry regional air now publishes its own local weather. A physical cell
  -- and a legendary override still exclude unrelated regional optics.
  local regional=d.source=="regional-air" and d.localWeather==d.ambient
  local gap=d.source=="world-gap" and d.localWeather=="CLEAR"
  if d.owns or not (regional or gap) or not profiles[d.ambient] then return end
  local region=Fronts.regionFor(mapId)
  local state=region and Fronts.state[region.id]
  -- Read an already updated persistent record. Never call Fronts.ensure from a draw.
  local q=state and state.system
  if not(q and q.worldOwned and q.sourceKey and q.weather==d.ambient
           and q.regionId==d.region and Config.weatherEnabled(q.weather)) then return end
  if q.weather=="HARSH_SUN" and not (regional and state.primal555
      and V.require("RegionalWeather555").allowed(q.weather)) then return end
  if q.weather=="HEATWAVE" and Settings.allowSevereWeather and not Settings.allowSevereWeather() then return end
  local cloud=tonumber(d.spatialCloud) or 0
  return q.weather,q.sourceKey,smooth((q.left or 0)/8),1-smooth((cloud-.12)/.38)
end
local function scatter(l,k,diffuse,glow)
  return min(1,l.fogColor[k]*diffuse+l.skyAmbientColor[k]*.16+l.directSunColor[k]*glow)
end
local function addBank(n,write,p,x,z,dx,dz,w,y0,h,alpha,r,g,b,signed)
  -- Three parallel depth slices per bank. Rotating the view leaves their world
  -- positions and axis fixed. Two differently oriented banks can overlap.
  local px,pz=-dz,dx
  for i=-1,1 do
    local cx,cz=x+dx*i*w*.21,z+dz*i*w*.21
    local sw=w*(1-.16*math.abs(i))
    local ax,az=cx-px*sw,cz-pz*sw
    local bx,bz=cx+px*sw,cz+pz*sw
    -- A plane can fill the entire screen immediately before the camera
    -- crosses it. Hand off to the adjacent slices before that point.
    local fade=smooth(math.abs(signed+i*w*.21)/14)
    local opacity=alpha*(i==0 and .52 or .31)*fade
    if opacity>.0001 then
      n=write(n,ax,y0,az,bx,y0,bz,bx,y0+h,bz,ax,y0+h,az,p.kind,opacity,r,g,b,1)
    end
  end
  return n
end
function A.emit(voxel,frame,map,detail,write,n)
  local st=A.last
  st.weather,st.key,st.vertices,st.banks=nil,nil,0,0
  local eye=voxel and voxel.eye
  local mapId=type(map)=="table" and map.id or map
  if not (eye and mapId and (detail or 0)>0 and Settings.get("stormAppearance550")=="on"
          and Settings.frontStyleEnabled() and not Settings.weatherDisabled()
          and Settings.get("fronts")~="off" and Config.get().fronts.enabled~=false) then return n end
  local weather,key,life,clearance=selectSource(mapId)
  if not weather then return n end
  local p=profiles[weather]
  local moisture=weather=="FOG" or weather=="MIST"
  if not Config.visual(moisture and "fog" or "veil") or Settings.fogOff() then return n end
  if Settings.directorOwns and not Settings.directorOwns(moisture and "fog" or "environment") then return n end
  local l=Light.peek()
  if not (l and l.sunDirection and l.fogColor and l.skyAmbientColor and l.directSunColor) then return n end
  -- A low Sun traverses a longer air path. Preserve a visible forward lobe
  -- as the disc grazes the horizon while the shared irradiance falls off.
  local altitude=l.sunAltitude or -90
  local direct=max(0,min(1,l.sunIntensity or 0))
  local lowSun=1-smooth(altitude/22)
  local sun=smooth((altitude+1)/2)*min(1,sqrt(direct)*(1+.38*lowSun))
  local moon=max(0,min(1,l.moonIntensity or 0))
  local strength=life*clearance*(.62+.38*min(1.5,detail))*min(2,Settings.fogIntensity())
  if p.solar then strength=strength*sun end
  local recovery=min(1,max(0,tonumber(l.postStormRecovery) or 0))
  if weather=="CLEAR" then strength=strength*recovery*sun end
  st.weather,st.key=weather,key
  if strength<.003 then return n end
  local spacing=168
  local ex,ez=Space.toWorld(eye[1],eye[3],mapId)
  local col,row=floor(ex/spacing),floor(ez/spacing)
  local seed=seedFor(key)
  local w=frame and frame.windState
  local advX=w and (tonumber(w.advectX) or 0) or 0
  local advZ=w and (tonumber(w.advectZ) or 0) or 0
  local airX,airZ=14*sin(advX*.009),14*sin(advZ*.009)
  local first=n
  local sx,sz=l.sunDirection[1],l.sunDirection[3]
  local horizontal=sqrt(sx*sx+sz*sz)
  if horizontal>.001 then sx,sz=sx/horizontal,sz/horizontal end
  for j=row-3,row+3 do
    for i=col-3,col+3 do
      local weight=noise(i,j,seed,3)
      local x=(i+.15+.70*noise(i,j,seed,4))*spacing+airX
      local z=(j+.15+.70*noise(i,j,seed,5))*spacing+airZ
      local dx,dz=x-ex,z-ez
      local distance=sqrt(dx*dx+dz*dz)
      local size=spacing*p.width*(.78+.38*weight)
      local edge=1-smooth((distance-2.25*spacing)/(.55*spacing))
      if distance>.001 and edge>.004 then
        local forward=max(0,(dx*sx+dz*sz)/distance)
        local sunward=forward*forward
        local phase=moisture and (.76+.24*sunward) or (.28+.72*sunward)
        local opacity=strength*p.alpha*(.70+.3*weight)*edge*phase
        if opacity>.0014 then
          local angle=noise(i,j,seed,6)*6.283185307
          local nx,nz=cos(angle),sin(angle)
          local diffuse=.29+.53*sun+.27*moon
          local glow=moisture and (.11+.13*sunward)*sun or (.32+.43*sunward)*sun
          local lx,lz=Space.toLocal(x,z,mapId)
          n=addBank(n,write,p,lx,lz,nx,nz,size,-3,p.height*(.79+.32*weight),opacity,scatter(l,1,diffuse,glow),scatter(l,2,diffuse,glow),scatter(l,3,diffuse,glow),dx*nx+dz*nz)
          st.banks=st.banks+1
        end
      end
    end
  end
  st.vertices=n-first
  return n
end
return A
