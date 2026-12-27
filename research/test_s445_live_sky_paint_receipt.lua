-- Weather FX S445: real SmoothSky Lua function on mocked graphics only.
-- NO engine screenshot, source pixel attribution, or game art approval.
local root=assert(os.getenv('WFX_SOURCE'))
local SkyGate=assert(loadfile(root..'/lib/NativeSkyPaintGate445.lua'))()
local fake={draws=0,dirSet=0,newShader=0,enabled=true}
local shader={send=function()end}
local graphics={
  newShader=function() fake.newShader=fake.newShader+1;return shader end,
  newMesh=function() return {release=function()end,setVertices=function()end} end,
  draw=function() fake.draws=fake.draws+1 end,
  setShader=function(s) if s~=nil then fake.dirSet=fake.dirSet+1 end end,
  getShader=function() return nil end,
  setBlendMode=function()end,getBlendMode=function()return 'alpha','alphamultiply'end,
  setDepthMode=function()end,getDepthMode=function()return 'lequal',false end,
  setColor=function()end,getColor=function()return 1,1,1,1 end,
  rectangle=function()end,
}
_G.love={graphics=graphics}
local modules={
 Settings={get=function() return fake.enabled and 'on' or 'off' end},
 Config={get=function()return {celestial={smoothSky=true}}end},
 WeatherLightingState={peek=function()return {
  sunDirection={1,0,0},moonDirection={0,0,1},
  sunwardColor={1,1,1},fogColor={.6,.6,.7}
 }end,skyDirectionalWeights=function()return 1,0 end},
}
local V={require=function(k)return assert(modules[k],'unknown WFX module '..tostring(k))end}
local S=assert(loadfile(root..'/lib/SmoothSky.lua'))(V)
local ctx={world3d=true,opaque=true,viewX=1,viewZ=0,
 horizonY=80,fovY=1.14,eyeY=120}
local sky={bands={{.2,.4,.8},{.5,.8,1}}}
local last=0
local function case(mode)
 S._S442SkyIsolationTrial=mode
 local pre=S.status().drawSerial
 local should=mode~='host'
 assert(S.draw(160,144,sky,144,ctx)==should)
 local status=S.status()
 local good,why,paint=SkyGate.verify(status,mode,last,true)
 assert(good,why)
 assert(paint.attempt>last and paint.nativePixelProof==false)
 assert(status.drawSerial==pre+(should and 1 or 0))
 last=paint.attempt
 return status,paint
end
local status,first=case(false)
assert(first.mode=='normal' and first.outcome=='mesh' and first.directionalBound)
assert(fake.newShader>0 and fake.dirSet>0 and fake.draws==1)
status=case('regional-ns-off')
status=case('gradient-only')
assert(status.s445Paint.directionalBound==false)
local before=fake.draws
status=case('host')
assert(fake.draws==before and status.path=='host-s442-isolated')
status=case(false)
assert(status.s445Paint.directionalBound==true)
local good,reason=SkyGate.verify(status,false,last,true)
assert(not good and reason=='stale-or-missing-real-paint-attempt')
good,reason=SkyGate.verify(status,'host',last-1,true)
assert(not good and reason=='sky-paint-mode-mismatch')
S._S442SkyIsolationTrial='gradient-only';assert(S.draw(160,144,sky,144,ctx))
good,reason=SkyGate.verify(S.status(),'gradient-only',last,false)
assert(not good and reason=='untestable-gradient-baseline-no-directional-shader')
last=S.status().s445Paint.attempt
fake.enabled=false
assert(S.draw(160,144,sky,144,ctx)==false)
assert(S.status().s445Paint.outcome=='disabled')
good,reason=SkyGate.verify(S.status(),'gradient-only',last,true)
assert(not good and reason=='current-sky-draw-not-acknowledged')
fake.enabled=true
assert(S.draw(160,144,{bands={}},144,ctx)==false)
assert(S.status().s445Paint.outcome=='invalid-bands')
S.invalidate()
assert(S.status().s445Paint.attempt==0 and S.status().drawSerial==0)
assert(S.draw(160,144,sky,144,ctx))
local ok,why,proof=SkyGate.verify(S.status(),'gradient-only',0,true)
assert(ok,why)
-- Fail on synthetic manufactured receipts, status mismatches or improper
-- draw-count advancement rather than silently qualifying a stale sky.
for _,mutate in ipairs({
 function(p)p.drawAfter=p.drawBefore end,
 function(p)p.submitted=false end,
 function(p)p.nativePixelProof=true end,
 function(p)p.mode='host' end,
}) do
 local st=S.status()
 mutate(st.s445Paint)
 assert(not SkyGate.verify(st,'gradient-only',0,true))
end
print('S445_LIVE_SKY_PAINT_SOURCE_RECEIPT_PASS five real mocked drawing states; NO NATIVE PIXEL QA')
