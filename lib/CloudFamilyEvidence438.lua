-- S438 PRIVATE / OFF: ten-genus source-to-submission census.
-- This records evidence, NEVER invents pixels or activates rendering/weather.
-- Descriptor -> region -> successful GPU draw is not a visual-art approval.
local V=...
local Contract=V.require('CloudRouteContractS403')
local M={frame=0,totals={},current={},unknown=0}
local order={'cirrus','cirrostratus','cirrocumulus','altocumulus',
  'altostratus','nimbostratus','stratocumulus','stratus','cumulus','cumulonimbus'}
M.FAMILIES=order
local function row(f)
 local r=M.current[f]
 if not r then return nil end
 return r
end
local function newRow(f)
 return {family=f,producer=Contract.producerForFamily(f),descriptors=0,
  regions=0,draws=0,shaderSourceReady=0,generatedReady=0,
  lastSource='',lastOwner='',lastMode=-1,failedDraws=0,
  pixelProof=false,reason='not-requested-in-this-frame'}
end
function M.beginFrame(descriptors)
 M.frame=M.frame+1
 M.current={};M.unknown=0
 for i=1,#order do M.current[order[i]]=newRow(order[i]) end
 for i=1,#(descriptors or {}) do
  local c=descriptors[i]
  local f=type(c)=='table' and tostring(c.cloudType or c.family or '') or ''
  local r=row(f)
  if r then r.descriptors=r.descriptors+1;r.reason='descriptor-without-3d-region'
  elseif f~='' then M.unknown=M.unknown+1 end
 end
end
function M.region(r)
 if type(r)~='table' then return false end
 local f=tostring(r.family or '')
 local x=row(f)
 if not x then M.unknown=M.unknown+1;return false end
 x.regions=x.regions+1;x.lastMode=tonumber(r.mode) or -1
 x.lastOwner=tostring(r.key or (r._S136CuOwner and (r._S136CuOwner.cloudID or r._S136CuOwner.id)) or '')
 x.reason='region-submitted-but-no-successful-gpu-draw'
 return true
end
function M.draw(r,state,drawOK,wasEmpty)
 if type(r)~='table' then return false end
 local x=row(tostring(r.family or ''))
 if not x then return false end
 if not drawOK then x.failedDraws=x.failedDraws+1;x.reason='gpu-draw-failed';return false end
 if wasEmpty then x.reason='region-conservative-empty';return false end
 x.draws=x.draws+1
 local source=state and state._S404SourceProfile
 x.lastSource=tostring(source or 'procedural-fallback')
 local native=state and state._S404DensityA~=nil and state._S404DensityB~=nil
 if native then x.shaderSourceReady=x.shaderSourceReady+1 end
 if type(source)=='string' and source=='s415:'..x.family and
      state and state._S418GeneratedUniformAck==true and native then
  x.generatedReady=x.generatedReady+1
 end
 if r.family=='nimbostratus' and state and state._s425LoggedSource==r._s424PhysicalNsSourceKey then
  -- Embedded Cb is still NOT separately proven visible. This is only metadata.
  local cb=row('cumulonimbus');if cb then cb.lastSource='embedded-s425-candidate' end
 end
 x.reason=native and 'source-backed-3d-draw-submitted-pixels-unverified'
    or 'procedural-3d-draw-submitted-pixels-unverified'
 return true
end
function M.snapshot()
 local out={frame=M.frame,unknownDescriptors=M.unknown,families={},
  nativePixelProof=false,artApproved=false}
 for i=1,#order do
  local f=order[i];local src=M.current[f] or newRow(f);local dst={}
  for k,v in pairs(src) do dst[k]=v end
  out.families[f]=dst
 end
 return out
end
return M
