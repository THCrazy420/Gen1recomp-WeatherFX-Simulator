-- S534 private source contract: spectral generated R16F output cannot be
-- independently re-painted by S241 after its ordered 3D transport.
-- Also verify no residual trial uniform leaks between persistent cloud owners.
local path=assert(arg and arg[1]);local f=assert(io.open(path,'rb'))
local s=f:read('*a');f:close()
local n=0
local function ok(x,why) n=n+1; assert(x,why) end
ok(s:find('CinematicAtmos._S534NoDoubleWeatherToneTrial = false',1,true),'OFF default')
ok(s:find('uniform float s534NoDoubleWeatherToneTrial;',1,true),'uniform')
local guard=s:match('if %(s534NoDoubleWeatherToneTrial>0%.5.-return vec4%(outC,accA%)%*color;')
ok(guard~=nil,'source-owned bypass exists')
ok(guard:find('s533IncidentTransportTrial>0.5',1,true)~=nil,'S533 primary source ownership')
ok(guard:find('s415AmbientGeneratedValid>0.5',1,true)~=nil,'GPU R16F ACK')
ok(guard:find('frontVolume<0.5',1,true)~=nil,'no front Cb/Ns changes')
ok(s:find('return vec4(wxS241WeatherTone(outC,shadeH,frontVolume*nim),accA)*color;',1,true)~=nil,'legacy toning preserved')
local _,resets=s:gsub("CinematicAtmos._S496SendActive%(sh,'s534NoDoubleWeatherToneTrial',0%)",'')
ok(resets>=2,'per owner and error fail-close')
ok(s:find("CinematicAtmos._S534NoDoubleWeatherToneTrial==true and 1 or 0",1,true)~=nil,'guarded native bind')
ok(s:find("s534NoDoubleWeatherToneTrial>0.5",1,true)~=nil,'shader gate')
print('S534_PHYSICAL_GRADE_SCOPE',n,'assertions PASS')
