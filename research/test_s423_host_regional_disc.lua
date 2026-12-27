local root=assert(os.getenv('WFX_S423_SOURCE'))
local Ns=assert(loadfile(root..'/lib/RegionalNsVolume422.lua'))({})
local data={sourceKey='front:TEST:423',worldOwned=true,systemRegime='regional-canopy',x=1000,z=2000,rx=4200,rz=5200,localCloud=1,sequenceCloud=1,cloud=1,lifeU=.55}
local Storm={_S420RegionalStormTrial=true}
local Sky={_S422RegionalNsVolumeTrial=true}
local Atmos={_cin={_S421RegionalOvercastTrial=true}}
local D={observerWorld=function() return 1000,2000 end,items=function() return {data},1 end}
local mods={StormCells=Storm,SmoothSky=Sky,DramalessAtmos=Atmos,DistantWeather=D,RegionalNsVolume422=Ns}
local M=assert(loadfile(root..'/lib/HostRegionalDisc423.lua'))({require=function(name) return mods[name] end})
local calls=0
local hostSky={discImage=function(moon,t) calls=calls+1;return moon and 'moon' or 'sun' end}
local hostLib={require=function(name) assert(name=='Sky');return hostSky end}
assert(hostSky.discImage(false)=='sun' and calls==1)
assert(M.install(hostLib))
assert(M._S423HostRegionalDiscTrial==false)
assert(hostSky.discImage(false)=='sun' and calls==2,'default not neutral')
M._S423HostRegionalDiscTrial=true
assert(hostSky.discImage(false)==nil and calls==2,'mature dense canopy sun not hidden')
assert(hostSky.discImage(true)==nil and calls==2,'mature dense canopy moon not hidden')
local s=M.status();assert(s.source==data.sourceKey and s.suppressed==2)
assert(M.install(hostLib))
assert(hostSky.discImage(false)==nil and calls==2,'reinstall stacked/allowed original')
local function forwarded(msg)assert(hostSky.discImage(false)=='sun' and calls>2,msg) end
local before=calls
Sky._S422RegionalNsVolumeTrial=false;forwarded('S422 parent OFF');Sky._S422RegionalNsVolumeTrial=true
Storm._S420RegionalStormTrial=false;forwarded('S420 parent OFF');Storm._S420RegionalStormTrial=true
Atmos._cin._S421RegionalOvercastTrial=false;forwarded('S421 parent OFF');Atmos._cin._S421RegionalOvercastTrial=true
data.worldOwned=false;forwarded('not world owned');data.worldOwned=true
data.localCloud=.09;forwarded('weak cloud');data.localCloud=1
data.sequenceCloud=0;forwarded('cleared cloud');data.sequenceCloud=1
data.sourceKey=nil;forwarded('no source');data.sourceKey='front:TEST:423'
data.rx=700;forwarded('small');data.rx=4200
data.systemRegime='compact-cell';forwarded('small regime');data.systemRegime='regional-canopy'
D.observerWorld=function()return nil,nil end;forwarded('missing observer');D.observerWorld=function()return 1000,2000 end
D.items=function()return {},0 end;forwarded('no owner');D.items=function()return {data},1 end
M._S423HostRegionalDiscTrial=false;forwarded('disabled')
assert(M.status().forwarded>=12,'must record safe fallback')
local source=assert(io.open(root..'/lib/DramalessAtmos.lua')):read('*a')
assert(source:find('HD.install(hostLib)',1,true),'real host adapter missing')
local module=assert(io.open(root..'/lib/HostRegionalDisc423.lua')):read('*a')
assert(module:find('Sky.discImage()',1,true),'exact host first-person disc seam not documented')
assert(not module:find('NightSky.drawSunMoonProjectedWorld=',1,true),'do not hide WeatherFX paths again')
local manifest=assert(io.open(root..'/manifest.json')):read('*a')
assert(manifest:find('8.5.7%-dev%.298'))
print('WFX_S423_HOST_REGIONAL_DISC_SOURCE_PASS',calls,'original fallback calls','2+ suppressed','parent flags','world-owner checks','clear/broken/far-source retained','trial OFF default')
