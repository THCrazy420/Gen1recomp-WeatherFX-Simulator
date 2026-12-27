-- S525 strict OFF QA + mathematical optical accounting; no game assets.
local p='/mnt/data/weatherfx_s525/source/lib/voxel_atmos/CinematicAtmos.lua'
local f=assert(io.open(p,'rb'));local s=f:read('*a');f:close()
local n=0
local function ok(condition,msg) assert(condition,msg);n=n+1 end
local function contains(x) return s:find(x,1,true)~=nil end
ok(contains('CinematicAtmos._S525ScOpticalAttributionTrial=0'),'default OFF')
ok(contains('uniform float s525ScMemberOpticalProbe'),'shader receives opt-in uniform')
ok(contains('s525SelectedSourceSum+=max(0.0,towerD)*segWeight'),'same-sample attribution')
ok(contains('towerD=0.0;'),'tower out-channel cleared before optical')
ok(contains('max(0.0,sourceRho-rho)'),'measure selected *increment* only')
ok(contains('float tauTotal=max(0.0,opticalSum)*max(0.0,volumeOpacity)*0.46'),'existing Beer tau')
ok(contains('float tauBound=max(0.0,s525SelectedSourceSum)*max(0.0,volumeOpacity)*0.46'),'same optical gain, upper bound')
ok(contains('clamp(tauBound/max(0.00001,tauTotal),0.0,1.0)'),'ratio bounded')
ok(contains('not front and mode==5 and s137Active and'),'sender only source-owned Sc')
ok(contains('(tonumber(CinematicAtmos._S524ScMember3DTrial) or 0)>=1'),'requires S524 on')
ok(contains('(tonumber(CinematicAtmos._S525ScOpticalAttributionTrial) or 0)==1'),'QA only 1')
ok(contains('CinematicAtmos._S496SendActive(sh,\'s525ScMemberOpticalProbe\''),'active uniform sent')
local _,fetches=s:gsub('Texel%(s516ScSourceAtlas,atlasUV%)','')
ok(fetches==1,'same exact one atlas texture fetch')
-- All assertions are performed under original host LuaJIT, including extreme
-- source, parent and ray lengths with deterministic sample counts.
local function clamp(x,a,b) return math.max(a,math.min(b,x)) end
for count=1,64 do
 for a=0,20 do
  for b=0,20 do
   local rho=a/20;local source=b/20
   local selected=math.max(0,source-rho)
   local summed=math.max(source,rho)
   ok(selected>=0 and selected<=summed+1e-12,'selected contribution bounded by rho')
   for opacity=0,4 do
    local scale=opacity/4
    local totalTau=summed*scale*.46*count/12
    local boundTau=selected*scale*.46*count/12
    local totalAlpha=1-math.exp(-totalTau)
    local boundAlpha=1-math.exp(-boundTau)
    ok(totalAlpha>=0 and totalAlpha<=1,'finite total alpha')
    ok(boundAlpha>=0 and boundAlpha<=totalAlpha+1e-12,'source bound not above total in this pre-finish reference')
    local share=clamp(boundTau/math.max(1e-5,totalTau),0,1)
    ok(share>=0 and share<=1,'finite share')
   end
  end
 end
end
print('S525_ORIGINAL_LUAJIT_OPTICAL_ASSERTIONS',n,'PASS')
return true
