local V = ...
local Cells = V.require("StormCells")
local Space = V.require("WeatherWorldSpace")
local Light = V.require("WeatherLightingState")
local Config = V.require("Config")
local Settings = V.require("Settings")
local F = {last={sources=0,groups=0,members=0}}
local abs, cos, sin, sqrt, floor = math.abs, math.cos, math.sin, math.sqrt, math.floor
local min, max, tau = math.min, math.max, 2*math.pi
local descriptor={}
local members=setmetatable({}, {__mode="k"})

local function clamp01(v) return max(0,min(1,v)) end
local function layout(cell,birds)
  local seed=Cells.cloudSeed(cell)
  local prior=members[cell]
  if prior and prior.seed==seed and prior.birds==birds then return prior end
  -- Local multiplicative generator. Never consumes weather or gameplay RNG.
  local state=(floor(abs(seed))%2147483646)+1
  local function rng() state=(state*16807)%2147483647;return state/2147483647 end
  local groups={seed=seed,birds=birds}
  for g=1,(birds and 3 or 4) do
    local group={phase=rng()*tau,height=rng(),along=(rng()-.5),cross=(rng()-.5)}
    local count=(birds and 10 or 15)+floor(rng()*(birds and 7 or 9))
    for i=1,count do
      group[i]={along=(rng()+rng()-1),cross=(rng()+rng()-1),up=rng()-.5,
                phase=tau*rng(),rate=.8+rng()*.42,size=.75+rng()*.50}
    end
    groups[g]=group
  end
  members[cell]=groups
  return groups
end

local ground=V.require('FrontGround550')

local function emitBird(push,x,y,z,dx,dz,member,t,bank,r,g,b,a)
  local s=1.17*member.size
  local pulse=sin(t*4.8*member.rate+member.phase)
  local lift=(.36+.62*pulse)*s
  local span=(2.7+.6*(1-abs(pulse)))*s
  local function point(f,side,up,tone)
    push(x+dx*f-dz*side,y+up+bank*side,z+dz*f+dx*side,r*tone,g*tone,b*tone,a)
  end
  -- Tapered body and bent primaries with a distinct elbow on each wing.
  point(1.5*s,0,.2*s,1.15);point(-1.3*s,-.43*s,0,.70);point(-1.3*s,.43*s,0,.70)
  point(1.5*s,0,.2*s,1.1);point(-.8*s,0,-.47*s,.57);point(-1.3*s,.43*s,0,.8)
  point(1.5*s,0,.2*s,1.1);point(-1.3*s,-.43*s,0,.8);point(-.8*s,0,-.47*s,.57)
  point(-.65*s,0,0,.98);point(-1.86*s,-.68*s,.16*s,.72);point(-1.86*s,.68*s,.16*s,.72)
  for sign=-1,1,2 do
    point(.7*s,0,.15*s,1.05);point(.40*s,sign*span*.52,lift+.25*s,1.24);point(-.8*s,sign*span*.48,lift,1)
    point(.40*s,sign*span*.52,lift+.25*s,1.24);point(-1.15*s,sign*span,lift*2.0-.45*s,.75);point(-.8*s,sign*span*.48,lift,1)
  end
end
local function emitInsect(push,x,y,z,dx,dz,m,t,r,g,b,a,direct)
  local s=.75*m.size
  local wing=.55+.45*sin(t*12*m.rate+m.phase)
  local function point(f,side,up,tone)
    push(x+dx*f-dz*side,y+up,z+dz*f+dx*side,r*tone,g*tone,b*tone,a)
  end
  point(.65*s,0,.27*s,.54);point(-.6*s,-.38*s,0,.48);point(-.6*s,.38*s,.04*s,.46)
  for sign=-1,1,2 do
    point(.32*s,0,.1*s,.64);point(-.45*s,sign*(.65+.38*wing)*s,(.15+.68*wing)*s,1.12+direct*.45);point(-.55*s,sign*.18*s,.23*s,.8)
  end
end

function F.emit(voxel,map,push)
  local last=F.last;last.serial=(last.serial or 0)+1
  last.sources,last.groups,last.members,last.firstX,last.firstY,last.firstZ=0,0,0,nil,nil,nil
  if Settings.weatherDisabled() or not Config.visual("precipitation") or not (voxel and voxel.eye and type(push)=="function") then return last end
  local eye=voxel.eye
  local id=type(map)=="table" and map.id or map
  local mapObject=type(map)=="table" and map or voxel.map
  local list=Cells.cells()
  for i=1,#list do
    local cell=list[i];local birds=cell.weather=="FLOCKSTORM"
    if cell.worldOwned and (birds or cell.weather=="SWARM") and Config.weatherEnabled(cell.weather) then
      local x,z=Space.toLocal(cell.x,cell.z,id)
      local range=birds and 720 or 235
      if (x-eye[1])^2+(z-eye[3])^2<(range+180)^2 then
        local d=Cells.renderDescriptorInto(cell,cell.x,cell.z,descriptor)
        local light=Light.peek()
        local sun,moon=light.sunIntensity or 0,light.moonIntensity or 0
        local incident=light.directSunColor;local night=light.moonlightColor;local sky=light.skyAmbientColor
        local function channel(j,albedo)
          return (.07+.66*sky[j]+.52*sun*incident[j]+.36*moon*night[j])*albedo
        end
        local r,g,b=channel(1,birds and .17 or .65),channel(2,birds and .19 or .50),channel(3,birds and .21 or .30)
        local groups=layout(cell,birds);local t=cell.age or 0
        local scene=V.require("DramalessAtmos")._VoxelScene
        last.sources=last.sources+1
        for gi=1,#groups do
          local group=groups[gi]
          local phase=t*(birds and .18 or .34)+group.phase
          local extentX=min(d.rx*.38,birds and 175 or 65)
          local extentZ=min(d.rz*.38,birds and 170 or 63)
          local cs,sn=cos(phase),sin(phase)
          local along=group.along*extentX+cs*(birds and 22 or 3)
          local across=group.cross*extentZ+sn*(birds and 17 or 3)
          -- Ground velocity is cell translation plus the moving group
          -- centre. Face along that track instead of the local orbit alone.
          local speed=(cell.speed or 0)-sn*(birds and 3.96 or 1.02)
          local lateral=cs*(birds and 3.06 or 1.02)
          local gx=x+d.vx*along-d.vz*across;local gz=z+d.vz*along+d.vx*across
          local gy=ground(mapObject,scene,gx,gz)+(birds and 39+group.height*27 or 11+group.height*11)
          local distance=sqrt((gx-eye[1])^2+(gz-eye[3])^2+(gy-eye[2])^2)
          local fade=clamp01((range-distance)/(range*.32))*clamp01((d.amp or 0)*1.35)
          if fade>.004 then
            last.groups=last.groups+1
            for j=1,#group do
              local m=group[j]
              local a,c,up,forward,side
              if birds then
                local curve=phase-m.along*.85
                -- Stagger the outside birds back into loose chevrons.
                -- Lag steering along the line, with coherent bank and lift.
                local sweep=curve*.87+m.along
                a=m.along*26-abs(m.cross)*24+sin(curve)*5
                c=m.cross*30+sin(sweep)*6
                up=m.up*10+sin(curve+m.cross)*3
                forward=speed+.9*cos(curve)
                side=lateral+.9396*cos(sweep)
              else
                local move=t*m.rate+m.phase
                a=m.along*13+cos(move)*3.3;c=m.cross*9+sin(move*1.29)*2.8
                up=m.up*8+sin(move*.89)*2.4
                forward=speed-3.3*m.rate*sin(move)
                side=lateral+3.612*m.rate*cos(move*1.29)
              end
              local px,pz=gx+d.vx*a-d.vz*c,gz+d.vz*a+d.vx*c
              local py=gy+up
              local len=sqrt(forward*forward+side*side)
              if len<.001 then forward,side,len=1,0,1 end
              local dx,dz=(d.vx*forward-d.vz*side)/len,(d.vz*forward+d.vx*side)/len
              if birds then emitBird(push,px,py,pz,dx,dz,m,t,.25*sin(phase-m.along),r,g,b,fade)
              else emitInsect(push,px,py,pz,dx,dz,m,t,r,g,b,fade,sun+.45*moon) end
              if not last.firstX then last.firstX,last.firstY,last.firstZ=px,py,pz end
              last.members=last.members+1
            end
          end
        end
      end
    end
  end
  return last
end
return F
