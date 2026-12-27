-- S445 additional static and live mock native-driver preflight; no real host.
local root=assert(os.getenv('WFX_SOURCE'))
local function read(p)local f=assert(io.open(root..'/'..p,'rb'));local t=f:read('*a');f:close();return t end
local sky=read('lib/SmoothSky.lua')
local manifest=read('manifest.json')
assert(manifest:find('8.5.7%-dev%.320'))
for _,s in ipairs({'beginPaint445()',"endPaint445(paint,'host-skip',false,false)",
  "endPaint445(paint,'disabled',false,false)","endPaint445(paint,path or 'draw-failed',ok,directionBound)",
  's445Paint={attempt=paint445.attempt','paint445.drawAfter=0'}) do
 assert(sky:find(s,1,true),'missing live render receipt '..s)
end
for _,g in ipairs({'yellow','crystal'}) do
 local f=read('research/native_s445_'..g..'_sky_paint_receipt_gate.lua')
 for _,part in ipairs({'S445_MATCHED_'..g:upper(),'NativeSkyPaintGate445',
 'WFX_S445_SKY_PAINT','SkyGate.verify(sky,skyMode,lastSkyAttempt,baselineDirectional)',
 'WFX_S445_MATCHED_NATIVE_COMPLETE',
 'S445_OBSERVE','S445_NO_R16F_DRAWS','S445_NO_PROCEDURAL_DRAWS',
 'S445_NO_ORDINARY_VOLUMES','S445_REGIONAL_NS_NEGATIVE',
 'S445_SKY_GRADIENT','S445_SKY_HOST','S445_RESTORED'}) do
  assert(f:find(part,1,true),'S445 native driver missing '..part..' for '..g)
 end
 local idx=f:find("local function opt(k,v)",1,true)
 assert(idx and idx<f:find("opt('fronts','off')",1,true))
 assert(f:find('lastSkyAttempt=paint.attempt',1,true),
   'sky capture must advance receipt cursor: '..g)
end
print('S445_NATIVE_DRIVER_CONTRACT_SOURCE_PASS both games, eight cases; NATIVE RUN PENDING')
