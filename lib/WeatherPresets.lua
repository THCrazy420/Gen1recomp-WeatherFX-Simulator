local V=...
local P={}
P.PROFILES={
 realistic={quality="auto",autoPerformance="balanced",weatherStyle="front3d",intensity="auto",clouds="on",cloudDensity="normal",fogIntensity="100",screenEffects="full",lightningFlash="normal",smoothSky="on",weatherMaterials="on",surfaceWeatherAudio="on",livingWorld="config"},
 cinematic={quality="auto",autoPerformance="balanced",weatherStyle="front3d",intensity="heavy",clouds="on",cloudDensity="high",fogIntensity="150",screenEffects="full",lightningFlash="high",smoothSky="on",weatherMaterials="on",surfaceWeatherAudio="on",livingWorld="on"},
 classic={quality="high",autoPerformance="off",weatherStyle="2d",screenEffects="off",weatherMaterials="off",livingWorld="off"},
 accessible={quality="auto",autoPerformance="balanced",weatherStyle="front3d",intensity="normal",lightningFlash="off",screenEffects="off",fogIntensity="50",stormDarkness="low",weather2dLightning="2d",weatherMaterials="on",surfaceWeatherAudio="on"},
 performance={quality="low",autoPerformance="aggressive",weatherStyle="3d",textureDetail="low",reflectionDetail="simple",effectDistance="near",simulationDetail="light",cloudDensity="low",weatherRenderDistance="50",particleCap="4000"},
}
function P.profile(name) return P.PROFILES[tostring(name or ""):lower()] end
function P.apply(name,setter)
  local p=P.profile(name);if not p or type(setter)~="function" then return false end
  local keys={};for k in pairs(p) do keys[#keys+1]=k end;table.sort(keys)
  for _,k in ipairs(keys) do setter(k,p[k]) end
  return true,#keys
end
function P.recommended(setter)
  if type(setter)~="function" then return false end
  local choices=V.require("Settings").recommendedFronts()
  local covered={}
  for _,pair in ipairs(choices) do
    setter(pair[1],pair[2])
    covered[pair[1]]=true
  end
  local count=#choices
  P.apply("realistic",function(key,value)
    if not covered[key] then setter(key,value);count=count+1 end
  end)
  return true,count
end
return P
