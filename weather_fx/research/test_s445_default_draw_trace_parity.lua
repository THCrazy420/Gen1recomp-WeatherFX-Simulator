-- Source-only rendering call-trace parity with exact ORIGINAL S444 source.
-- Mock GPU calls, NO real pixels or native host, NOT art acceptance.
local root=assert(os.getenv('WFX_SOURCE'))
local original=os.getenv('WFX_S444_SKY_ORIGINAL') or
  (root..'/research/S444_SMOOTHSKY_QA_REFERENCE_ORIGINAL.lua')
local function run(file,mode)
 local recorded={}
 local function record(msg) recorded[#recorded+1]=msg end
 local shader={send=function(_,k,v)
  if type(v)=='table' then
   local t={};for i=1,#v do t[#t+1]=string.format('%.4f',tonumber(v[i]) or 0) end
   record('send:'..k..':'..table.concat(t,','))
  else record('send:'..k..':'..string.format('%.4f',tonumber(v) or 0)) end
 end}
 local gfx={
  newShader=function(code)record('newShader:'..#code);return shader end,
  newMesh=function(v)
   record('mesh:'..#v)
   return {release=function()record('meshRelease') end,
    setVertices=function(_,nv)record('setVerts:'..#nv)end}
  end,
  draw=function()record('draw') end,
  setShader=function(s) record('setShader:'..(s and 'directional' or 'clear')) end,
  getShader=function()return nil end,
  setBlendMode=function(s) record('blend:'..tostring(s)) end,
  getBlendMode=function()return 'alpha','alphamultiply'end,
  setDepthMode=function(a,b)record('depth:'..tostring(a)..':'..tostring(b))end,
  getDepthMode=function()return 'lequal',false end,
  setColor=function(r,g,b,a)record('color:'..string.format('%.3f,%.3f,%.3f,%.3f',r,g,b,a))end,
  getColor=function()return 1,1,1,1 end,
  rectangle=function() record('rectangle')end,
 }
 _G.love={graphics=gfx}
 local st={sunDirection={1,0,0},moonDirection={0,0,1},
  sunwardColor={.9,.6,.3},fogColor={.4,.5,.6},aerosolConcentration=.2}
 local modules={Settings={get=function()return 'on'end},
  Config={get=function()return {celestial={smoothSky=true}}end},
  WeatherLightingState={peek=function()return st end,skyDirectionalWeights=function()return 1,0 end}}
 local V={require=function(n)return assert(modules[n],n)end}
 local S=assert(loadfile(file))(V)
 S._S442SkyIsolationTrial=mode
 local okay=S.draw(160,144,{bands={{.2,.3,.6},{.6,.8,1}}},144,
 {world3d=true,opaque=true,viewX=1,viewZ=0,horizonY=80,fovY=1.14,eyeY=120})
 record('drawResult:'..tostring(okay))
 return table.concat(recorded,'\n')
end
for _,mode in ipairs({false,'gradient-only','host','regional-ns-off'}) do
 local a=run(original,mode)
 local b=run(root..'/lib/SmoothSky.lua',mode)
 assert(a==b,'S445 changes S444 source sky GPU call sequence for mode '..tostring(mode))
end
print('S445_DEFAULT_CLOUD_SKY_DRAW_TRACE_EXACT_PARITY_PASS four mocked GPU call sequences; NO NATIVE PIXELS')
