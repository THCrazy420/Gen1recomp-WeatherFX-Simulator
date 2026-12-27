-- Genuine Gen1Recomp 0.3.20 Yellow/Crystal ROM-free QA code loaded from mod.
-- SOURCE/REGION integration only. Does not claim 3D cloud pixel comparison.
local game=assert(os.getenv('POKEPORT_VERSION'))
local function wait(n) for _=1,n do coroutine.yield() end end
local function log(...) print('S504_NATIVE_WORLD_REGION',game,...) end
return function(G)
  io.stdout:setvbuf('no')
  log('BEGIN')
  love.window.setMode(640,480,{resizable=false,vsync=0});wait(5)
  local Save=require(game=='yellow' and 'src.core.SaveData' or 'src.core.gen2.Save')
  local saved,rec=Save.load(game);assert(saved,'verified disposable golden save unavailable')
  if game=='yellow' then assert(G:restoreSave(saved,rec,{freshBoot=true,continued=true})~=false)
  else G:continueGame(saved) end
  wait(5)
  local Palette=require('src.render.PaletteFX');Palette.setMode('redpp');assert(Palette.mode=='redpp')
  local WX=assert(G.mods.exports.weather_fx and G.mods.exports.weather_fx.lib,'Weather FX source absent')
  local Cin=assert(WX.require('DramalessAtmos')._cin)
  local M=assert(WX.require('CohortRegionS504'))
  assert(Cin._S504CohortLocalWorldRegionsTrial==false,'S504 default must be OFF')
  assert(type(M.key)=='function' and type(Cin._S504RegionKey)=='function','S504 module unlinked')
  local prior={s137=Cin._S137AllCloudVolumesTrial,s415=Cin._S415AmbientGeneratedVdbTrial,
    s499=Cin._S499RegionalVolumeTrial,s403=Cin._S403StrictCloudRoutesTrial}
  Cin._S137AllCloudVolumesTrial=true
  Cin._S415AmbientGeneratedVdbTrial=false
  Cin._S499RegionalVolumeTrial=false
  Cin._S403StrictCloudRoutesTrial=false
  local function cloud(role,reg,ix,iz,y)
    local salt=role=='low' and 2 or(role=='mid' and 3 or 4)
    return {cloudType='altocumulus',family='altocumulus',_s491IndependentWorldCell=true,
      _s490WeatherIntent='ambient-world-deck-not-a-front',_s490CohortRole=role,
      _s490CohortRegime=reg,cloudID='native-s504-'..role..':'..ix..':'..iz..':'..reg,
      ix=ix+salt*701,iz=iz-salt*503,cx=ix*100,cy=y,cz=iz*100,
      spanX=55,spanY=28,spanZ=50,fadeAlpha=.7,opticalDepth=.5,
      _ambientCoverage=.13,phase=.08}
  end
  local a,b,c=cloud('mid',303,-1,0,580),cloud('high',303,-1,0,900),cloud('mid',303,7,7,580)
  local originalID=a.cloudID;local originalX,originalZ=a.ix,a.iz
  assert(Cin._S504RegionKey(a,'altocumulus')==nil,'disabled must not partition')
  local off=Cin._ambientStratiformRegions({a,b,c})
  local offCount=#off
  assert(offCount==1,'old global region expected')
  Cin._S504CohortLocalWorldRegionsTrial=true
  local on=Cin._ambientStratiformRegions({a,b,c})
  local onCount=#on
  assert(onCount==3,'new regions must preserve altitude and tile')
  local k1=M.key(a,'altocumulus')
  assert(k1=='altocumulus:s504:mid:303:-1:0','world source tile must use signed floor')
  assert(a.cloudID==originalID and a.ix==originalX and a.iz==originalZ,'owner coordinates mutated')
  assert(not M.key({cloudType='cumulonimbus',_s490CohortRole='mid',_s490CohortRegime=303,
    _s491IndependentWorldCell=true,_s490WeatherIntent='ambient-world-deck-not-a-front',ix=1,iz=1},'cumulonimbus'),'storm exclusion')
  Cin._S504CohortLocalWorldRegionsTrial=false
  local restore=Cin._ambientStratiformRegions({a,b,c});local restoredCount=#restore;assert(restoredCount==1,'OFF restore global baseline')
  Cin._S137AllCloudVolumesTrial=prior.s137
  Cin._S415AmbientGeneratedVdbTrial=prior.s415
  Cin._S499RegionalVolumeTrial=prior.s499
  Cin._S403StrictCloudRoutesTrial=prior.s403
  log('PASS','host','Gen1Recomp 0.3.20','palette',Palette.mode,
      'regions_off',offCount,'regions_on',onCount,'regions_restored',restoredCount,
      'owner_id',originalID,'art_status','NO_NATIVE_3D_PIXEL_PROOF')
  love.event.quit(0)
end
