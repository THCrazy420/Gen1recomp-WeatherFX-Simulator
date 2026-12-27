local V = ...
local S={state={wet=0,puddle=0,puddleIce=0,puddleFrozen=false,puddleClearIce=0,puddleCloudyIce=0,puddleCracks=0,puddleMelt=0,mud=0,frost=0,rime=0,ice=0,snow=0,leaves=0,scorch=0,reflectivity=0,roughness=1,friction=1,snowHeight=0,leafHeight=0,puddleDepth=0,mudDepth=0,serial=0}}
function S.update(surface,accum,hydro)
  surface=surface or {}; accum=accum or {}; hydro=hydro or {}; local q=S.state
  local materials=true
  do local ok,Settings=pcall(V.require,"Settings"); if ok and Settings and Settings.weatherMaterialsOn then materials=Settings.weatherMaterialsOn() end end
  for _,k in ipairs({'wet','puddle','puddleIce','puddleClearIce','puddleCloudyIce','puddleCracks','puddleMelt','mud','frost','rime','ice','snow','leaves','scorch','reflectivity','roughness','friction'}) do if surface[k]~=nil then q[k]=surface[k] end end
  q.puddleFrozen=surface.puddleFrozen==true or (tonumber(q.puddleIce) or 0)>=.18
  q.snowHeight=tonumber(accum.snowHeight) or 0; q.leafHeight=tonumber(accum.leafHeight) or 0; q.puddleDepth=math.max(tonumber(accum.puddleDepth) or 0,tonumber(hydro.depth) or 0); q.mudDepth=tonumber(accum.mudDepth) or 0
  if not materials then
    q.wet,q.puddle,q.puddleIce,q.puddleFrozen,q.puddleClearIce,q.puddleCloudyIce,q.puddleCracks,q.puddleMelt,q.mud,q.frost,q.rime,q.ice,q.snow=0,0,0,false,0,0,0,0,0,0,0,0,0
    q.reflectivity,q.snowHeight,q.puddleDepth,q.mudDepth=0,0,0,0
  end
  q.serial=q.serial+1
end
function S.peek() return S.state end
function S.sample() local o={}; for k,v in pairs(S.state) do o[k]=v end; return o end
return S
