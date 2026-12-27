-- S526 strict source guards and mathematical final-opacity counterfactual.
local p='/mnt/data/weatherfx_s526/source/lib/voxel_atmos/CinematicAtmos.lua'
local f=assert(io.open(p,'rb'));local s=f:read('*a');f:close()
local total=0
local function ok(x,msg) assert(x,msg);total=total+1 end
local function has(x) return s:find(x,1,true)~=nil end
for _,needle in ipairs({
 'CinematicAtmos._S526ScFinalAlphaProbeTrial=0',
 'uniform float s526ScFinalAlphaProbe',
 'bool s526CounterfactualOn=',
 's526WithoutMemberRho=rho;',
 's526WithoutMemberRho*=s526Envelope;',
 's526WithoutMemberRho*=lowerOcc;',
 's526WithoutMemberRho=clamp(s526WithoutMemberRho+var0,0.0,1.0);',
 's526WithoutMemberRho=clamp(s526WithoutMemberRho*(1.0-carve),0.0,1.0);',
 'towerMaterialDensity=clamp(adjusted-noRho,0.0,adjusted);',
 's526FinalSourceSum+=s526SourceStep*segWeight;',
 'float noLegacyAlpha=clamp(1.0-exp(-noSourceDepth*max(0.0,volumeOpacity)*0.46)',
 'float marginalAlpha=clamp(accA-noSourceAlpha,0.0,1.0);',
 "CinematicAtmos._S496SendActive(sh,'s526ScFinalAlphaProbe'",
 '(tonumber(CinematicAtmos._S525ScOpticalAttributionTrial) or 0)==0',
 'not front and mode==5 and s137Active and',
 'float s526NoSourceTrans=1.0;',
 's526NoSourceTrans*=exp(-noMemberTau);',
 'float noMemberD=max(0.0,d-s526SourceStep);',
 'bool s526UsesPhysicalAlpha=',
 'clamp(1.0-s526NoSourceTrans,0.0,0.988)',
}) do ok(has(needle),'missing source feature '..needle) end
local _,atlasFetches=s:gsub('Texel%(s516ScSourceAtlas,atlasUV%)','')
ok(atlasFetches==1,'no new original-member atlas texture fetch')
-- Exact Beer alpha and family cap mathematical constraints: NO increase when
-- member contribution zero, monotonic in the physical incremental density,
-- no post-cap increase when saturated, stable 0--128 view samples.
local function clamp(x,a,b)return math.max(a,math.min(b,x))end
for count=0,128 do
 for i=0,40 do
  for j=0,40 do
   local parent=i/40
   local source=j/40
   local added=math.max(0,source-parent)
   local actual=math.max(parent,source)
   for k=0,6 do
    local envelope=k/6
    local parentF=parent*envelope
    local actualF=actual*envelope
    local marginal=actualF-parentF
    ok(marginal>=-1e-12 and marginal<=actualF+1e-12,'density positive')
    local opacity=.23+.19*k
    local tau=actualF*count/12*opacity*.46
    local noTau=parentF*count/12*opacity*.46
    local full=clamp(1-math.exp(-tau),0,.9)
    local no=clamp(1-math.exp(-noTau),0,.9)
    local delta=clamp(full-no,0,1)
    ok(delta>=0 and delta<=full+1e-12,'final alpha upper bound')
    if added==0 or envelope==0 or count==0 then
     ok(delta<=1e-12,'zero source leaves final alpha identical')
    end
    if full>=.9 and no>=.9 then ok(delta<=1e-12,'both saturated have zero marginal alpha')end
   end
  end
 end
end
-- S506 physical view-path parity: same-step Beer attenuation, not an
-- independent average optical depth. No-member alphas never exceed source
-- alphas, and saturated clouds cannot be brightened by the diagnostic.
for n=1,48 do
  for dIndex=0,25 do
    local fullRho=dIndex/25
    for frac=0,25 do
      local selected=fullRho*frac/25
      local altRho=math.max(0,fullRho-selected)
      local sigma=0.0175*.92*(.70+.30*.66)
      local segDt=2.5+(n%7)*3
      local fullT=1;local noT=1
      for j=1,n do
        if fullRho>.004 then fullT=fullT*math.exp(-clamp(fullRho*sigma*segDt,0,6)) end
        if fullRho>.004 and altRho>.004 then noT=noT*math.exp(-clamp(altRho*sigma*segDt,0,6)) end
      end
      local fullAlpha=clamp(1-fullT,0,.988)
      local noAlpha=clamp(1-noT,0,.988)
      local marginal=clamp(fullAlpha-noAlpha,0,1)
      ok(noAlpha<=fullAlpha+1e-12,'no-member cannot increase opacity')
      ok(marginal<=fullAlpha+1e-12,'physical opacity delta bounded')
      if selected==0 then ok(marginal<=1e-12,'zero delta exact physical parity') end
    end
  end
end
print('S526_ORIGINAL_LUAJIT_POST_ENVELOPE_ASSERTIONS',total,'PASS')
return true
