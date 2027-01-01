-- First-draw LLVM compilation of the 445 kB legacy all-material shader can
-- exhaust the software driver's memory. Compile its actual discrete inputs as
-- constants and replay every successfully bound uniform on the resulting GLSL.
-- The original shader owns the authoritative uniform values and source checks.
local V=...
local M={watched=setmetatable({},{__mode='k'}),pool={},clock=0,compiles=0,evictions=0,draws=0,failures=0,retiredMasters=0,retiredVariants=0,retireFailures=0,constantBuilds=0}
M._S671DesktopGPUTrial=false
M.desktop671={masters=0,validations=0,fallbacks=0,throttles=0}
-- The physical front has separate S16/S88/S122/S149/S168/S330 material
-- switches. Leaving these dynamic keeps all historic nested density/light
-- programs alive even after ambient-family and private mode flags are folded.
local frontContinuous={frontS86Blend=true,frontS87Blend=true,frontS88Blend=true,
  frontS173SolarDominant=true,frontS106ExtinctionGain=true,frontS149ColdLine=true}
local discrete={frontNativeDetachedOnly=true,s402Field8StormOwner=true,s453CiSubtractiveGuard=true,
  s228AllCloudRay24=true,s228AllCloudSunShading=true,s229CloudErosion=true}
local function allowed(g)
  -- Renderer ownership can change on a graphics reset. Revalidate only at
  -- shader registration, never on a draw. A failed query must fail closed.
  local ok,_,_,_,device=pcall(g.getRendererInfo)
  M.software=ok and tostring(device):lower():find('llvmpipe',1,true)~=nil
  return M.software
end
-- Independent of the setting so the menu can explain an unavailable option.
-- Never use the reflection-only receiver on GLES, translation or unknown
-- software renderers. The established llvmpipe route has its own contract.
local function desktopCaps(g)
  local api,version,vendor,device=g.getRendererInfo()
  if api~='OpenGL' or type(version)~='string' then return false,'desktop OpenGL required' end
  local major,minor=version:match('^(%d+)%.(%d+)')
  if not major or tonumber(major)<4 or (tonumber(major)==4 and tonumber(minor)<1) then
    return false,'OpenGL 4.1 required'
  end
  if type(device)~='string' or device=='' or type(vendor)~='string' or vendor=='' then
    return false,'unknown renderer'
  end
  local name=(vendor..' '..device):lower()
  for _,s in ipairs({'llvmpipe','softpipe','software','swiftshader','angle','virgl','svga3d','gdi generic','zink','lavapipe'}) do
    if name:find(s,1,true) then return false,'software or translated renderer' end
  end
  if not (name:find('nvidia',1,true) or name:find('amd',1,true) or name:find('radeon',1,true)
      or name:find('intel',1,true) or name:find('apple',1,true)) then return false,'unknown GPU family' end
  if type(g.validateShader)~='function' or type(g.newShader)~='function' or type(g.newVolumeImage)~='function'
     or not (love and love.timer and type(love.timer.getTime)=='function') then return false,'shader or volume API unavailable' end
  local support=g.getSupported()
  if not (support.glsl3 and support.pixelshaderhighp and g.getTextureTypes().volume and g.getImageFormats().r16f) then
    return false,'GLSL3 and R16F volumes required'
  end
  local limits=g.getSystemLimits()
  if not (limits.texturesize>=4096 and limits.volumetexturesize>=256) then return false,'texture limits' end
  return true,name
end
function M.supports671(g)
  local ok,supported,reason=pcall(desktopCaps,g or (love and love.graphics))
  if not ok then return false,'renderer capabilities unavailable' end
  return supported,reason
end
local function checkedProgram(g,source)
  M.desktop671.validations=M.desktop671.validations+1
  local valid,reason=g.validateShader(false,source)
  assert(valid,reason or 'S671 GLSL preflight failed')
  return assert(g.newShader(source))
end
-- The mixed-sky fixture needs nine hot programs. Allow that first population
-- plus three transient variants. Refill slowly with real seconds, independent
-- of frame rate. Share credits across all family masters on a device.
local budget
local exhausted={}
local function credit671(rec)
  local t=love.timer.getTime()
  if not budget or budget.device~=rec.device671 or t<budget.time then
    budget={device=rec.device671,time=t,left=12}
  end
  budget.left=math.min(12,budget.left+3*(t-budget.time))
  budget.time=t
  if budget.left<1 then
    M.desktop671.throttles=M.desktop671.throttles+1
    return false
  end
  budget.left=budget.left-1
  return true
end
local function isBranch(name)
  return name=='volumeMode' or name=='frontVolume' or discrete[name] or
    (name:match('^frontS%d') and not frontContinuous[name]) or
    (name:match('^s%d') and (name:match('Trial$') or name:match('Mode$') or
      name:match('Enabled$') or name:match('Valid$') or name:match('Debug$') or name:match('Probe$'))) or
    (name:match('^front') and (name:match('Mode$') or name:match('Valid$') or name:match('Enabled$')))
end
-- This published resident source has an independently measured active-uniform
-- contract. Its receiver can accept the same bindings without retaining the
-- very expensive generic Mesa shader alongside the actual source derivative.
-- The SHA guard restricts substitution to these exact source bytes.
local function register(g,shader,source,fixed,verified)
  if not shader or type(source)~='string' or #source<200000 or (not verified and not allowed(g)) or
      (not fixed and not source:find('uniform float frontVolume;',1,true)) then return end
  local branch={}
  for name in source:gmatch('uniform%s+float%s+([%w_]+)%s*;') do
    if isBranch(name) then branch[name]=true end
  end
  local names={};for name in pairs(branch)do names[#names+1]=name end;table.sort(names)
  local index,tokens={},{}
  for i,name in ipairs(names) do index[name]=i;tokens[i]='A' end
  M.watched[shader]={source=source,uniforms={},order675=verified and {} or nil,names=names,branch=branch,
    index=index,tokens=tokens,fixed=fixed}
end
function M.watch(g,shader,source,contour)
  register(g,shader,source)
  local rec=M.watched[shader]
  if rec then rec.genericContour698=contour end
end
local contractSha='a89291a6db1de76ec8ff4e66fac9881ada4ae83235f3971ee0d8d9a47fac72a5'
local cirrusSha='55193b994272bafd4304a4ea4180e0ec2778b5b4c82c3f13c5593e3a55d56adb'
local cirrusConstants={frontVolume=0,volumeMode=8}
-- S563: S562 changed the source body, not the binding declaration contract.
-- Register only the audited full GLSL digest and exact fixed-family forms.
-- The existing generic receiver declares all 344 inputs with matching types.
local s563GenericSha='99e4c3b495a2ad44f77ec8feeeece1d5527bc246fffad551628955fd4971e462'
local s563Fixed={
  ['0f4161ec4b4df5aab8aa9adda3c48f7e5a677b2b2eff73f55ee1690316071c83']=0,
  ['8d1f731b25c94e4491677fa8f9118de6d06abe7c764bfe2bc5d7f7baf0e1afbf']=1,
  ['fc1ccf7eb33a2c85bae2fe51fe2144ac07daa0d032a4a9b1acd05e29b909bf2b']=2,
  ['1ca9d75fdf3a54b501a1d0bf3f8cf3f21d9557d95154e5409e31d832b820dbfc']=3,
  ['ca949154df2f20ecc990d79410021b08a5998b7b10c71f4982a46f3e5629f073']=4,
  ['6e7bbf0b9c60ea5cafb5d2686729df8e245d899ae97fce4bac601e664ce60fad']=5,
  ['2db92cd9287de88f540cef8d0253de7dfaa6669d942bb472fcdcefbcb427faae']=6,
  ['0f12982cee59c1da14e4eb5474bc688d1f01d390b43201697e1d2e716fb4ba89']=7,
  ['f5f4387d1770eaf804efe1ddfd8bf127dde53fc9bb69e33772242e07ee28388f']=8,
  ['605d079f1004d3dcd31fc5d13b6fe4bc1c367d1e544770fcd48b5836514e97a8']=9,
  ['80dfc1f91a0ddeacbfda2cefb1aeda9e842c2707dff0b5fff30efe83cda7d87e']=10,
}

-- S631: exact non-S545 companions of the already admitted S563 variants.
-- The base ABI is unchanged (344 uniforms, names/types equal). Accept only
-- these immutable SHA-256 digests, never an arbitrary source of this length.
local s631GenericSha='4c5ec421a6a990c5a9c783b0ef11a359f524c4c515322be22f8c3ae613c1703b'
local s631Fixed={
  ['5d41db1e6ad22766d3921b256ea43e95bcb0f1a2f3564c2a52f778c29624b1c9']=0,
  ['0f97587d567e977a5863a28134067265434c8ce45561b69ff6a6cb92e1884dfc']=1,
  ['387295a034904b82ed1f59803593abe6eec557916410fe6fe22c1b566c8555ed']=2,
  ['2587322c13d1825d7cc86a6c0da6b4859ed4d975f5177a0bd6972cafb2e3778d']=3,
  ['861f84d3a746b636c98e8916e8f14679301488042b96b0d187886a2f898fe54d']=4,
  ['93a806285c8e446d95cbdd2fb7337f3b8b251ce602ecfe0d71a03c742334ef1d']=5,
  ['5d3406b43351328335a9355194c0567018730d56ef968e0affb68912d59c211a']=6,
  ['f7a23061a0510fd805af71726379827a5387d7fedcce624a925614e47aa3890a']=7,
  ['2dba96e6390539f574907ead18395ae29bbc2b15b4c7dd44272509cea65440aa']=8,
  ['96785234a4aca73ad324eb56fdd7c5f23422a3fdb4db81e48c821191e03f4a14']=9,
  ['12a243998e5f163424ce343bcd948766fe8b2411e5b83f7dc58e8afed272adec']=10,
}
function M.master(g,source,allow631,allowCompact)
  local length=#source
  local s631Length=allow631==true and (length==445859 or length==445867 or length==445868)
  if (not s631Length and length~=445380 and length~=445388 and length~=445912 and length~=445920 and length~=445921) or
      not (love.data and love.data.hash and love.data.encode) then return nil end
  local device,compact674
  if not allowed(g) then
    if allow631~=true then return nil end
    if M._S671DesktopGPUTrial~=true then
      -- Only the live renderer requests S631 for standard desktop optics.
      -- Reflection and draw must use the same graphics context.
      if allowCompact~=true or g~=love.graphics then return nil end
      compact674=true
    end
    local supported,why=M.supports671(g)
    if not supported then M.desktop671.reason=why;return nil end
    device=why
  end
  local digest=love.data.encode('string','hex',love.data.hash('sha256',source))
  if compact674 and digest~=s563GenericSha and s563Fixed[digest]==nil and
      digest~=s631GenericSha and s631Fixed[digest]==nil then return nil end
  local asset,fixed
  if digest==contractSha then
    asset='assets/clouds/resident_binding_555.glsl'
  elseif digest==s563GenericSha then
    asset='assets/clouds/resident_binding_555.glsl'
  elseif s563Fixed[digest]~=nil then
    asset='assets/clouds/resident_binding_555.glsl'
    fixed={frontVolume=0,volumeMode=s563Fixed[digest]}
  elseif allow631==true and (digest==s631GenericSha or s631Fixed[digest]~=nil) then
    asset='assets/clouds/resident_binding_555.glsl'
    if s631Fixed[digest]~=nil then fixed={frontVolume=0,volumeMode=s631Fixed[digest]} end
    print('[WX-S631-EXACT-RECEIVER] '..digest..' family='..tostring(s631Fixed[digest]))
  elseif digest==cirrusSha then
    -- The startup program fixes these two selectors in its own GLSL.
    -- Its separate receiver exposes exactly its reflected active inputs.
    asset='assets/clouds/resident_cirrus_binding_558.glsl'
    fixed=cirrusConstants
  else return nil end
  local ok,shader=pcall(function()
    local input=assert(V.mod:read(asset))
    if device then return checkedProgram(g,input) end
    return g.newShader(input)
  end)
  if not ok then
    if not M.lastMasterFailure then print('[WX-S555-RECEIVER] '..tostring(shader)) end
    M.lastMasterFailure=tostring(shader);return nil
  end
  register(g,shader,source,fixed,true)
  -- Existing optics and transfer experiments check bindingOnly. The
  -- standard path shares the compiler and receiver but none of these
  -- experiments. Never submit either reflection shader as a fallback.
  M.watched[shader].bindingOnly=not compact674
  M.watched[shader].compact674=compact674
  -- Only this SHA-verified S545 master is accepted by the software
  -- renderer both with and without the S631 fix. The desktop fallback
  -- owns a different program and must still honor its selected route.
  M.watched[shader].common723=not device and digest==s563GenericSha
  if device then
    local rec=M.watched[shader]
    rec.device671=device
    rec.original671=source
    M.desktop671.masters=M.desktop671.masters+1
  end
  return shader
end
-- Stored vectors and matrices must outlive reuse of the caller's scratch tables.
local function copy(previous,value)
  if type(value)~='table' then return value end
  if type(previous)~='table' then previous={} end
  for i=1,#value do previous[i]=copy(previous[i],value[i]) end
  for i=#previous,#value+1,-1 do previous[i]=nil end
  return previous
end
-- Reflection receivers are never drawn. Reuse only a previously successful
-- send to the same receiver, comparing against its private snapshot. Keep
-- textures, matrices and array arguments on the full validation path.
local function equalNumber(a,b)
  return a==b and (a~=0 or 1/a==1/b)
end
function M.same675(rec,name,...)
  if not rec.order675 or select('#',...)~=1 then return false end
  local item=rec.uniforms[name]
  if not item or item.n~=1 then return false end
  local value=...
  local old=item[1]
  if type(value)=='number' then return equalNumber(value,old) end
  if type(value)~='table' or type(old)~='table' or not getmetatable or getmetatable(value)~=nil then return false end
  local n=#value
  if n<2 or n>4 or n~=#old then return false end
  for i=1,n do
    if type(value[i])~='number' or not equalNumber(value[i],old[i]) then return false end
  end
  return true
end
function M.record(rec,name,...)
  if rec.fixed and rec.fixed[name]~=nil then return end
  local item=rec.uniforms[name]
  if not item then
    item={name=name,revision=0};rec.uniforms[name]=item
    local order=rec.order675
    if order then order[#order+1]=item end
  end
  local n=select('#',...)
  if n==1 then item[1]=copy(item[1],...)
  else for i=1,n do item[i]=copy(item[i],select(i,...)) end end
  for i=#item,n+1,-1 do item[i]=nil end
  item.n=n
  item.revision=item.revision+1
  local index=rec.index[name]
  if index then
    local x=item[1] or 0
    local token=type(x)=='number' and x>=0 and x<=35 and x==math.floor(x)
      and string.char(65+x) or 'x'
    if rec.tokens[index]~=token then
      rec.tokens[index]=token
      rec.key=nil
    end
  end
end
-- Released exact receiver masters can NEVER be reused by their compiled
-- derivatives: variant identity includes the receiver record. Remove their
-- derivatives immediately, and release references to textures in the record.
-- Caller retires only a master that it has removed from its own LRU.
function M.retire(master)
  local rec=M.watched[master]
  if not rec or not (rec.bindingOnly or rec.compact674) then return 0 end
  local n=0
  for i=#M.pool,1,-1 do
    local v=M.pool[i]
    if v.rec==rec then
      table.remove(M.pool,i)
      if v.shader then
        local ok=pcall(v.shader.release,v.shader)
        if not ok then M.retireFailures=M.retireFailures+1 end
      end
      n=n+1
    end
  end
  if rec.light695 then rec.light695.release(rec) end
  if rec.native671 and not pcall(rec.native671.release,rec.native671) then M.retireFailures=M.retireFailures+1 end
  rec.original671=nil;rec.native671=nil
  rec.entry691,rec.entry692,rec.generator691,rec.catalog691=nil,nil,nil,nil
  M.watched[master]=nil
  rec.uniforms={};rec.order675=nil;rec.source=nil;rec.key=nil
  M.retiredMasters=M.retiredMasters+1;M.retiredVariants=M.retiredVariants+n
  return n
end
function M.selector(rec,name)
  if rec.fixed and rec.fixed[name]~=nil then return rec.fixed[name] end
  local i=rec.index[name];local token=i and rec.tokens[i]
  if token and token~='x' then return token:byte()-65 end
  return nil
end
-- These generated families differ only by volumeMode within a group. Keep
-- Sc, fixed masters, probes, organized fronts and unknown programs separate.
local groups674={[0]='layer',[1]='layer',[3]='layer',[7]='layer',[8]='layer',[4]='thermal',[6]='thermal'}
-- Only the normal, generated desktop beauty pass has the same family
-- partition as S632. Keep special light integrals (e.g. S588 Ac), debug
-- outputs, physical fronts and unknown sources on their individual paths.
local function generated697(rec)
  local k=M.selector
  return rec.device671 and rec.order675 and rec.edgeControl688 and not rec.trace696
    and k(rec,'frontVolume')==0 and k(rec,'s415AmbientGeneratedValid')==1
    and k(rec,'frontNativeDetachedOnly')==0 and k(rec,'frontS100ProbeMode')==0
    and k(rec,'s533IncidentTransportTrial')==4 and k(rec,'s534NoDoubleWeatherToneTrial')==1
    and k(rec,'s228AllCloudSunShading')==1 and k(rec,'s533OpticalProbe')==0
    and k(rec,'s535PhysicalRayAuditMode')==0 and k(rec,'s198CirrusTraceMode')==0
    and k(rec,'s459CiSourcePixelProbe')==0
end
-- S717. The same verified sheet can enter the view as two different
-- families. Only the ordinary pass has this common storage contract.
-- Keep probes, dual lighting, fixed masters and eroding materials separate.
local function bank717(rec,dual,carrier,erosion,frontDecay)
  if dual or carrier or erosion or frontDecay or rec.fixed or rec.split674 or rec.trace696 or
     not (rec.order675 and rec.edgeControl688 and rec.index.volumeMode and rec.uniforms.volumeMode)
     or not (rec.bindingOnly or rec.compact674) then return end
  local k=M.selector
  local mode=k(rec,'volumeMode')
  if mode~=5 and groups674[mode]~='layer' then return end
  if k(rec,'frontVolume')~=0 or k(rec,'frontNativeDetachedOnly')~=0 or
     k(rec,'frontS100ProbeMode')~=0 or k(rec,'s533OpticalProbe')~=0 or
     k(rec,'s535PhysicalRayAuditMode')~=0 or k(rec,'s198CirrusTraceMode')~=0 or
     k(rec,'s459CiSourcePixelProbe')~=0 or k(rec,'frontS105Mode')~=0 or
     k(rec,'frontS96LightGate')~=0 then return end
  if k(rec,'s415AmbientGeneratedValid')==0 then
    if mode<=3 and rec.contour689 then return 'sheet717' end
    return
  end
  if k(rec,'s415AmbientGeneratedValid')~=1 or k(rec,'s533IncidentTransportTrial')~=4 or
     k(rec,'s534NoDoubleWeatherToneTrial')~=1 or k(rec,'s228AllCloudSunShading')~=1 or
     rec.noPair692 or rec.empty690~=V.require('CloudRange687').compile691 then return end
  -- These draws all use independent R16F ages. Never lend a program to
  -- an RG16F source retained from another lighting configuration.
  if not rec.entry692 and rec.sharedAges717 then return 'deck717' end
end
local function group674(rec,dual)
  local k=M.selector
  if rec.fixed or rec.split674 or not rec.index.volumeMode or not rec.uniforms.volumeMode then return end
  if (not dual and generated697(rec)) or (dual=='ambient' and k(rec,'frontVolume')==0
     and k(rec,'s415AmbientGeneratedValid')==1 and k(rec,'frontNativeDetachedOnly')==0
     and k(rec,'frontS100ProbeMode')==0 and k(rec,'s533OpticalProbe')==0) then
    return groups674[k(rec,'volumeMode')]
  end
end
-- A live light-quality change must not remove an already drawn bank for
-- several frames while the compiler allowance refills. Only ignore the
-- sampling method. Match the same receiver and exact remaining selectors,
-- including packed textures, depth, projection, erosion and family.
local function pendingLight696(rec,key,dual)
  if dual~='ambient' or rec.trace696 or V.require('CloudFragment646')._S646FragmentRegistryTrial then return end
  local plain=key:gsub(':stride696','',1):gsub(':half695','',1)
  local alternate
  for _,v in ipairs(M.pool) do
    if v.rec==rec and v.shader and v.dual=='ambient' then
      if v.key==plain then alternate=v;break end
      if (v.stride696 or v.light695) and v.key:gsub(':stride696','',1):gsub(':half695','',1)==plain then
        alternate=v
      end
    end
  end
  if alternate then
    alternate.used=M.clock
    M.retained696=(M.retained696 or 0)+1
    return alternate
  end
end
-- Match only exact generated selectors. A layer group's mode remains
-- a live uniform. A packed Sc pair is never lent to separate age textures.
local function family722(rec,mode,pair)
  local k=M.selector
  if not rec.bindingOnly or not rec.order675 or not rec.edgeControl688 or not rec.index.volumeMode or not rec.uniforms.volumeMode or
      rec.fixed or rec.split674 or rec.trace696 or rec.noShare722 or
      (groups674[mode]~='layer' and not (mode==5 and pair)) or
      k(rec,'frontVolume')~=0 or k(rec,'frontNativeDetachedOnly')~=0 or
      k(rec,'s415AmbientGeneratedValid')~=1 or k(rec,'frontS100ProbeMode')~=0 or
      k(rec,'s533IncidentTransportTrial')~=4 or k(rec,'s534NoDoubleWeatherToneTrial')~=1 or
      k(rec,'s228AllCloudSunShading')~=1 or k(rec,'s533OpticalProbe')~=0 or
      k(rec,'s535PhysicalRayAuditMode')~=0 or k(rec,'s198CirrusTraceMode')~=0 or
      k(rec,'s459CiSourcePixelProbe')~=0 then return end
  if pair then return rec.key end
  local i=rec.index.volumeMode
  return rec.key:sub(1,i-1)..'*'..rec.key:sub(i+1)
end
local function variant(rec,carrier,erosion,frontDecay,filament,dualPacket,wet634,probe634,wet635,wet636,wet637,wet638,sc642Requested,projection,noSmooth,pace)
  -- Materials cycle many times per camera frame. Rebuild the branch string
  -- only after a discrete binding changes and build GLSL constants on misses.
  local base=rec.key or table.concat(rec.tokens)
  rec.key=base
  -- The S632 packet changes continuously; it is NOT a variant key. Read
  -- only six discrete selectors before cache lookup. Rebuild the full table
  -- only on a miss, as in the original memory-bounded renderer.
  local dual=nil
  if rec.bindingOnly and dualPacket then
    local k=M.selector
    -- eligible() only reads these scalars during this call. Refill every
    -- selector, including cleared entries, before testing the live packet.
    local selection=rec.selection681
    if not selection then selection={};rec.selection681=selection end
    selection.frontVolume=k(rec,'frontVolume')
    selection.volumeMode=k(rec,'volumeMode')
    selection.frontS100ProbeMode=k(rec,'frontS100ProbeMode')
    selection.s533IncidentTransportTrial=k(rec,'s533IncidentTransportTrial')
    selection.s533OpticalProbe=k(rec,'s533OpticalProbe')
    selection.s415AmbientGeneratedValid=k(rec,'s415AmbientGeneratedValid')
    dual=V.require('CloudDualCelestial632').eligible(selection,dualPacket)
  end
  local sc642=sc642Requested==true and dual=='ambient' and M.selector(rec,'volumeMode')==5
  local optical634=false
  if wet634 and M.selector(rec,'frontVolume')==1 and M.selector(rec,'volumeMode')==2 then
    optical634=V.require('WetShieldExtinction634').eligible(rec,M.selector(rec,'frontS100ProbeMode'),wet634,dual,probe634)==true
  end
  local diffuse635=wet635==true and optical634 and dual=='wet'
  local relief636=wet636==true and optical634 and (diffuse635 or probe634==true)
  local pockets637=wet637==true and relief636
  local march638=wet638==true and pockets637
  local column702=march638 and dual=='wet' and not frontDecay and not carrier and
    M.selector(rec,'frontS105Mode')==0 and V.require('WetShieldColumn702').eligible(rec.uniforms)
  local group=bank717(rec,dual,carrier,erosion,frontDecay) or group674(rec,dual)
  if group then
    local i=rec.index.volumeMode
    local suffix=(group=='deck717' or group=='sheet717') and group or group..'674'
    base=base:sub(1,i-1)..'*'..base:sub(i+1)..':'..suffix
  end
  -- A packed Sc source has a distinct physical storage layout. Never
  -- lend its shader to an R16F pair, even during projected-light gaps.
  local pair692=rec.entry692 and not rec.noPair692 and M.selector(rec,'s415AmbientGeneratedValid')==1
  if pair692 then base=base..':rg692' end
  -- Do not build or load the additional light program unless explicitly
  -- selected. The plain variant stays usable when the setting is turned off.
  local budget696=rec.uniforms.s236AllCloudRaySteps
  local count696=budget696 and budget696[1]
  if rec.light695 and rec.light695.bytes>0 and type(count696)=='number' and count696>=32 then
    rec.light695.release(rec)
  end
  local stride696=dual=='ambient' and not rec.trace696 and type(count696)=='number' and count696>=48 and
    not rec.noStride696 and V.require('CloudDualCelestial632')._S696LightStrideTrial==true and
    not V.require('CloudFragment646')._S646FragmentRegistryTrial and
    M.selector(rec,'frontS100ProbeMode')==0 and M.selector(rec,'s535PhysicalRayAuditMode')==0 and
    M.selector(rec,'s198CirrusTraceMode')==0
  rec.stride722=stride696
  if stride696 then base=base..':stride696' end
  -- The two-pass receiver cannot run outside the low ray budgets. Avoid
  -- compiling it just because the option is still selected at high detail.
  local half695=pair692 and sc642 and not carrier and rec.want695 and not rec.noLight695 and
    type(count696)=='number' and count696>=12 and count696<32
  if half695 then base=base..':half695' end
  local key=base..(carrier and ':s607' or '')..(erosion==2 and ':s644' or erosion and ':s608' or '')..(frontDecay and ':s609' or '')..(frontDecay and filament and ':s612' or '')..(dual and ':s632-'..dual or '')..(optical634 and ':s634' or '')..(diffuse635 and ':s635' or '')..(relief636 and ':s636' or '')..(pockets637 and ':s637' or '')..(march638 and ':s638' or '')..(column702 and ':col702' or '')..(sc642 and ':s642' or '')
  local smooth=not noSmooth and dual=='ambient' and V.require('CloudDualCelestial632')._S669BContinuousRaysTrial
  local reuse
  if projection and dual then key=key..':s666'
  elseif dual=='ambient' and not dualPacket._s666 and not rec.noBypass674
      and (group=='layer' or M.selector(rec,'volumeMode')==5) then
    reuse=key..':s666'..(smooth and ':s669b' or '')
  end
  if smooth then key=key..':s669b' end
  -- Fragments must hand off to the same material. Retain the S642
  -- interpolation throughout a breakup session, including pending leases.
  local bank673=not rec.edgeControl688 and sc642 and V.require('CloudRadiance571').detail671()
    and not V.require('CloudFragment646')._S646FragmentRegistryTrial
  if bank673 then
    key=key..':bank673'
    if reuse then reuse=reuse..':bank673' end
  end
  local shared,layer699,alternative722
  local identity722
  if not carrier and not frontDecay and not half695 and not noSmooth and
     (dual=='ambient' or not dualPacket) and not (dualPacket and dualPacket._s666 and not projection) then
    identity722=family722(rec,M.selector(rec,'volumeMode'),pair692)
  end
  -- Each erosion derivative retains the original density for w=0. The
  -- remnant shader also retains the exact base erosion for w=1. Never
  -- promote a simpler program to optics it does not implement.
  local dissipation=rec.uniforms.s417AmbientDissipation
  local base723=erosion==1 and dissipation and type(dissipation[1])=='table' and dissipation[1][4]==1
  local plain699=not erosion and group=='layer' and dual=='ambient' and not rec.trace696
    and not carrier and dissipation and type(dissipation[1])=='table' and dissipation[1][4]==0
  for _,v in ipairs(M.pool) do
    if v.rec==rec and v.key==key then v.used=M.clock;return v end
    if base723 and v.rec==rec and v.base723==key and v.shader then layer699=v end
    if reuse and v.rec==rec and v.key==reuse and v.shader and v.projected683 then shared=v end
    if plain699 and v.rec==rec and v.plain699==key and v.shader then layer699=v end
    if identity722 and v.rec==rec and v.family722==identity722 and v.shader and
       (not sc642 or v.sc642) and (not projection or v.projected683) and
       (projection or not v.projected683 or not rec.noBypass674) and
       (v.erosion722==erosion or (dissipation and type(dissipation[1])=='table' and
         ((not erosion and dissipation[1][4]==0) or
          (base723 and v.erosion722==2)))) then
      alternative722=v
    end
  end
  if alternative722 then
    alternative722.used=M.clock
    M.reuses722=(M.reuses722 or 0)+1
    return alternative722
  end
  if layer699 then
    layer699.used=M.clock
    M.shared699=(M.shared699 or 0)+1
    return layer699
  end
  -- The original, exact plain key wins. Only lend an already resident
  -- projected program to the identical ambient material during a gap.
  if shared then
    local can=shared.projectedLayer674 and V.require('CloudProjectedLight666').canBypass674()
    if can or V.require('WeatherLightingState').holdProjection683() then
      shared.used=M.clock
      return shared
    end
  end
  -- Pace only *new* resident programs after entry and option changes.
  -- Hits, shared programs and the current program's compatibility retries
  -- must stay available. Defer before changing the cache or graphics state.
  if pace then
    local opening=V.peek and V.peek('ClearSky688')
    if opening and not opening.allowVariant() then
      M.deferred688=(M.deferred688 or 0)+1
      return pendingLight696(rec,key,dual)
    end
  end
  if rec.device671 and not credit671(rec) then
    local warm=pace and pendingLight696(rec,key,dual)
    if warm then return warm end
    error(exhausted)
  end
  -- The verified resident source cycled nine distinct programs on the captured
  -- mixed-sky route. Unknown experimental materials retain the original bound.
  local limit=(rec.bindingOnly or rec.compact674) and 9 or 3
  while #M.pool>=limit do
    local oldest=1
    for i=2,#M.pool do
      if M.pool[i].used<M.pool[oldest].used then oldest=i end
    end
    local removed=table.remove(M.pool,oldest)
    if removed.shader then removed.shader:release() end
    M.evictions=M.evictions+1
  end
  local constants={}
  if rec.fixed then
    for name,value in pairs(rec.fixed) do constants[name]=value end
  end
  for i,name in ipairs(rec.names) do
    local token=rec.tokens[i]
    if token~='x' then constants[name]=token:byte()-65 end
  end
  M.constantBuilds=M.constantBuilds+1
  -- New transfer variants are fail-closed and only compiled from the exact
  -- binding-only source accepted by the pre-existing SHA guard.
  local source=rec.source
  local wetMode=constants.frontS100ProbeMode
  -- The ambient transforms can otherwise each duplicate the complete
  -- 445 kB master several times. Use the same verified generated branch
  -- and keep the compacted copy local to this build. The depth carrier
  -- and older edge controls inspect comments; leave their order intact.
  local early693=false
  if rec.order675 and rec.edgeControl688 and (rec.bindingOnly or rec.compact674)
     and not carrier and not frontDecay and constants.frontVolume==0
     and constants.s415AmbientGeneratedValid==1 and constants.frontNativeDetachedOnly==0
     and wetMode==0 and not source:find('S671 source-local',1,true) then
    local compact=V.require('ResidentSourcePrune555')(source,constants,'prepare')
    if compact then source=compact;early693=true end
  end
  if rec.bindingOnly and constants.frontVolume==1 and constants.volumeMode==2 and
      (wetMode==7 or wetMode==8 or wetMode==9 or wetMode==10 or wetMode==11 or wetMode==12 or wetMode==13 or wetMode==14 or wetMode==15 or wetMode==16 or wetMode==17 or wetMode==18 or wetMode==19 or wetMode==20 or wetMode==21 or wetMode==22 or wetMode==23 or wetMode==24 or wetMode==25 or wetMode==26 or wetMode==27 or wetMode==28 or wetMode==29 or wetMode==30 or wetMode==31 or wetMode==32 or wetMode==33 or wetMode==34 or wetMode==35) then
    local transform=V.require('WetShieldOptics594')
    if wetMode==12 or wetMode==13 then
      source=V.require('WetShieldLight598').compile(source,wetMode,transform)
    elseif wetMode==14 then source=V.require('WetShieldStrata599').compile(source,wetMode,transform)
    elseif wetMode==15 or wetMode==16 then
      source=V.require('WetShieldPhase600').compile(source,wetMode,transform,V.require('WetShieldLight598'),V.require('WetShieldStrata599'))
    elseif wetMode==17 or wetMode==18 or wetMode==19 then
      source=V.require('WetShieldProxy601').compile(source,wetMode,transform,V.require('WetShieldPhase600'),V.require('WetShieldLight598'),V.require('WetShieldStrata599'))
    elseif wetMode==20 or wetMode==21 or wetMode==22 then
      source=V.require('WetShieldDepth602').compile(source,wetMode,transform,V.require('WetShieldPhase600'),V.require('WetShieldLight598'),V.require('WetShieldStrata599'),V.require('WetShieldProxy601'))
    elseif wetMode==23 or wetMode==24 or wetMode==25 or wetMode==26 then
      source=V.require('WetShieldIncident603').compile(source,wetMode,transform,V.require('WetShieldPhase600'),V.require('WetShieldLight598'),V.require('WetShieldStrata599'),V.require('WetShieldProxy601'),V.require('WetShieldDepth602'))
    elseif wetMode==27 or wetMode==28 or wetMode==29 then
      source=V.require('WetShieldMaterial604').compile(source,wetMode,transform,V.require('WetShieldPhase600'),V.require('WetShieldLight598'),V.require('WetShieldStrata599'),V.require('WetShieldProxy601'),V.require('WetShieldDepth602'),V.require('WetShieldIncident603'))
    elseif wetMode>=30 and wetMode<=35 then
      source=V.require('WetShieldComposite605').compile(source,wetMode,transform,V.require('WetShieldPhase600'),V.require('WetShieldLight598'),V.require('WetShieldStrata599'),V.require('WetShieldProxy601'),V.require('WetShieldDepth602'),V.require('WetShieldIncident603'),V.require('WetShieldMaterial604'))
    else source=transform.compile(source,wetMode) end
    if not source then return {rec=rec,key=key,active={},message='S594 wet optical source rejected'} end
  end
  if erosion then
    source=V.require('CloudDecay608').compile(source)
    if not source then return {rec=rec,key=key,active={},message='S608 exact erosion anchor rejected'} end
    if erosion==2 then
      source=V.require('CloudRemnant644').compile(source)
      if not source then return {rec=rec,key=key,active={},message='S644 exact remnant anchor rejected'} end
    end
  end
  if carrier then
    source=V.require('AmbientRayCarrier607').compile(source)
    if not source then return {rec=rec,key=key,active={},message='S607 exact shader anchor rejected'} end
  end
  if frontDecay then
    source=V.require('CloudRetirement609').compile(source,filament)
    if not source then return {rec=rec,key=key,active={},message='S609 exact erosion source rejected'} end
  end
  local single722
  if identity722 and dual=='ambient' and (group=='layer' or sc642) then
    single722=V.require('CloudLighting722').single(source)
  end
  if dual then
    source=V.require('CloudDualCelestial632').compile(source,dual,wetMode,constants.volumeMode)
    if not source then return {rec=rec,key=key,active={},message='S632 exact dual-light source rejected'} end
  end
  if sc642 then
    source=V.require('ScIncident642').compile(source,bank673)
    if not source then return {rec=rec,key=key,active={},message='S642 exact Sc incident anchor rejected'} end
  end
  if optical634 then
    source=V.require('WetShieldExtinction634').compile(source,wetMode)
    if not source then return {rec=rec,key=key,active={},message='S634 exact rain extinction source rejected'} end
  end
  if diffuse635 then
    source=V.require('WetShieldDiffuse635').compile(source,wetMode)
    if not source then return {rec=rec,key=key,active={},message='S635 exact diffuse source rejected'} end
  end
  if relief636 then
    source=V.require('WetShieldRelief636').compile(source,wetMode)
    if not source then return {rec=rec,key=key,active={},message='S636 exact relief source rejected'} end
  end
  if pockets637 then
    source=V.require('WetShieldLowerPockets637').compile(source,wetMode)
    if not source then return {rec=rec,key=key,active={},message='S637 exact lower-pockets source rejected'} end
  end
  if march638 then
    source=V.require('WetShieldOccupiedMarch638').compile(source,wetMode)
    if not source then return {rec=rec,key=key,active={},message='S638 exact occupied march source rejected'} end
  end
  if projection and dual then
    local ok,source666=pcall(projection.compile,source,dual,group=='layer')
    if not ok or type(source666)~='string' then return {rec=rec,key=key,active={},message=tostring(source666 or 'S666 rejected projection')} end
    source=source666
  end
  if smooth then
    source=V.require('CloudDualCelestial632').continuous669(source,false)
    if not source then return {rec=rec,key=key,active={},message='S669B phase anchor rejected'} end
  end
  if group then
    -- Leave the selector live in both the GLSL and the pruning pass.
    constants.volumeMode=nil
    if group=='layer' or group=='deck717' then
      source=source:gsub('if %(abs%(volumeMode%-4%.0%)<%.25 || abs%(volumeMode%-6%.0%)<%.25%) {','if (false) {')
    end
  end
  local function literal(name)
    if constants[name]~=nil then return 'const float '..name..' = '..tostring(constants[name])..'.0;' end
  end
  local scalar='uniform%s+float%s+([%w_]+)%s*;'
  local text=source:gsub(scalar,literal)
  local ok,program,projected694,light695,live722
  if rec.bindingOnly or rec.compact674 then
    -- Only this exact, reflected and versioned material receives lexical pruning.
    local prune=V.require('ResidentSourcePrune555')
    local shortened,range690=prune(text,constants,early693 and 'finish',group)
    local coverage=V.require('AmbientRayCarrier607').compile686(shortened)
    projected694=coverage~=shortened
    local function compileProgram(code)
      if rec.device671 then
        local accepted,result=pcall(checkedProgram,love.graphics,code)
        if not accepted and dual=='ambient' and generated697(rec) then
          -- Optional passes, packing and shading each have local retries.
          -- Bound the combined cost on a driver rejecting the entire light
          -- family. At four failures go directly to the plain receiver.
          rec.refusals697=(rec.refusals697 or 0)+1
          if rec.refusals697>=4 then error(result,0) end
        end
        return accepted,result
      end
      return pcall(love.graphics.newShader,code)
    end
    local retry696
    local function build(code)
      if single722 and (not sc642 or (code:find('ages692',1,true) and code:find('uniform float wxEdge688;',1,true))) then
        local live=V.require('CloudLighting722')
        local valid,sharedCode=pcall(live.compile,code,single722,sc642,erosion==2)
        if valid then
          local accepted,sh=compileProgram(sharedCode)
          if accepted and sh then
            live722=live
            return accepted,sh
          end
          M.failure722=tostring(sh)
        else M.failure722=tostring(sharedCode) end
        single722=nil
      end
      if stride696 then
        local valid,optimized=pcall(V.require('CloudLightStride696').compile,code)
        local accepted,result
        if valid and optimized then accepted,result=compileProgram(optimized) end
        if accepted and result then return accepted,result end
        -- Keep packing, depth and per-sample lighting after a rejected
        -- program. Only attempt the experiment once on this receiver.
        M.strideFailure696=tostring(result or (not valid and optimized) or 'unrecognized incident lighting layout')
        rec.noStride696=true
        -- Re-enter the normal cache lookup. A previous full-detail
        -- draw may already have compiled the exact fallback shader.
        retry696=variant(rec,carrier,erosion,frontDecay,filament,dualPacket,wet634,probe634,wet635,wet636,wet637,wet638,sc642Requested,projection,noSmooth)
        return false
      end
      return compileProgram(code)
    end
    local ranged=V.require('CloudRange687').compile(coverage,range690)
    local mode=constants.volumeMode
    local dynamic=rec.edgeControl688 and constants.frontVolume==0 and
      constants.s415AmbientGeneratedValid==1 and constants.frontS100ProbeMode==0 and
      (group=='thermal' or mode==4 or mode==6 or (mode==5 and sc642))
    local live=dynamic and V.require('CloudRadiance571').liveEdge688(ranged) or ranged
    local procedural=group=='sheet717' or rec.contour689 and mode and mode<=3 and
      ((constants.frontVolume==1 and mode==2) or
       (constants.frontVolume==0 and constants.s415AmbientGeneratedValid==0))
    local shaped=procedural and rec.contour689(live) or live
    local bounded=rec.empty690 and constants.frontVolume==0 and
      constants.s415AmbientGeneratedValid==1 and rec.empty690(shaped,mode,group) or shaped
    if pair692 then
      local paired=V.require('CloudPair692').compile(bounded,constants)
      if paired~=bounded then
        if half695 and projected694 then
          local renderer=V.require('CloudLight695')
          local code=renderer.compile(paired)
          if code then
            ok,program=build(code)
            if ok and program then
              light695=renderer;rec.light695=renderer
            else
              M.lightFailure695=tostring(program);rec.noLight695=true
              key=key:gsub(':half695','',1)
              for _,known in ipairs(M.pool) do
                if known.rec==rec and known.key==key and known.shader then
                  known.used=M.clock
                  return known
                end
              end
            end
          end
        end
        if not light695 then ok,program=build(paired) end
        if retry696 then return retry696 end
        if not (ok and program) then rec.noPair692=true;M.pairFailure692=tostring(program) end
      end
      pair692=ok==true and not not program
      if not pair692 then
        -- Keep the retry under the ordinary key. Reuse a warm separate
        -- program if available, including after a diagnostic selector.
        key=key:gsub(':rg692','',1):gsub(':half695','',1)
        for _,v in ipairs(M.pool) do
          if v.rec==rec and v.key==key then v.used=M.clock;return v end
        end
      end
    end
    if column702 and not pair692 and (wetMode==33 or wetMode==34) then
      local valid,code=pcall(V.require('WetShieldColumn702').compile,bounded)
      if valid then ok,program=build(code) end
      if not (ok and program) then M.columnFailure702=tostring(valid and program or code) end
    end
    local exact717=(group~='sheet717' or shaped~=live) and
      (group~='deck717' or (bounded:find('uniform vec3 wxCrop691;',1,true) and
       bounded:find('float scLightGain=',1,true)))
    if exact717 and not pair692 and not (ok and program) then ok,program=build(bounded) end
    if retry696 then return retry696 end
    -- A rejected shared program must retry the original per-family path
    -- before any fallback can remove the contour or texture remap.
    if (group=='sheet717' or group=='deck717') and not ok then
      rec.split674=true
      return variant(rec,carrier,erosion,frontDecay,filament,dualPacket,wet634,probe634,wet635,wet636,wet637,wet638,sc642Requested,projection,noSmooth)
    end
    if not ok and bounded~=shaped then
      M.emptyFailure690=tostring(program)
      ok,program=build(shaped)
    end
    if not ok and shaped~=live then
      M.contourFailure689=tostring(program)
      ok,program=build(live)
    end
    if not ok and live~=ranged then
      -- Driver rejection still has the physical seeded edge in its
      -- volume. Retry the compact base before any generic fallback.
      M.edgeFailure688=tostring(program)
      ok,program=build(ranged)
    end
    if not ok and ranged~=coverage then
      M.rangeFailure687=tostring(program)
      ok,program=build(coverage)
    end
    -- Rejecting the new vertex path must not force a giant shader retry.
    if not ok and coverage~=shortened then
      M.coverageFailure686=tostring(program)
      projected694=false
      ok,program=build(shortened)
    end
  end
  -- S598 deliberately avoids the large unpruned retry on rejected wet light
  -- derivatives; it would bypass the earlier memory-safety decision.
  if not ok and not rec.device671 and not dual and not carrier and not erosion and not frontDecay and wetMode~=12 and wetMode~=13 and wetMode~=14 and wetMode~=15 and wetMode~=16 and wetMode~=17 and wetMode~=18 and wetMode~=19 and wetMode~=20 and wetMode~=21 and wetMode~=22 and wetMode~=23 and wetMode~=24 and wetMode~=25 and wetMode~=26 and wetMode~=27 and wetMode~=28 and wetMode~=29 and wetMode~=30 and wetMode~=31 and wetMode~=32 and wetMode~=33 and wetMode~=34 and wetMode~=35 then
    -- This generic retry excludes every ambient transform. Restore
    -- the complete master, including its original comments and branches.
    if early693 then text=rec.source:gsub(scalar,literal) end
    projected694=false
    local generic=V.require('AmbientRayCarrier607').compile686(text)
    -- The unverified software receiver specializes the original source.
    -- Match its successful master's perimeter on procedural draws only.
    -- A refused specialization already falls back to the working master.
    local mode=constants.volumeMode
    if rec.genericContour698 and mode and mode<=3 and
       ((constants.frontVolume==1 and mode==2) or
        (constants.frontVolume==0 and constants.s415AmbientGeneratedValid==0)) then
      generic=rec.genericContour698(generic)
    end
    ok,program=pcall(love.graphics.newShader,generic)
  end
  local v={rec=rec,key=key,used=M.clock,active={},dual=dual,optical634=optical634,diffuse635=diffuse635,relief636=relief636,pockets637=pockets637,march638=march638,sc642=sc642}
  if group and not ok then
    rec.split674=true
    return variant(rec,carrier,erosion,frontDecay,filament,dualPacket,wet634,probe634,wet635,wet636,wet637,wet638,sc642Requested,projection,noSmooth)
  end
  v.pair692=pair692
  v.light695=light695
  if live722 then
    v.live722=live722
    v.family722=identity722
    v.erosion722=erosion
  end
  if ok and pace and not carrier and not rec.trace696 and not frontDecay and
      (live722 or (generated697(rec) and (group=='layer' or group=='deck717' or constants.volumeMode==5))) then
    local opening=V.peek and V.peek('ClearSky688')
    if opening then v.stage722=opening.stage722() end
  end
  v.stride696=stride696==true and ok==true
  v.projected694=projected694
  v.group674=group
  -- A single-light receiver can reuse its S644 derivative without
  -- requiring the optional dual-light compiler. Match every other key,
  -- including the texture format and active family, exactly.
  if ok and erosion==2 and not dual and not carrier and not frontDecay and not rec.trace696 and
      rec.bindingOnly and rec.order675 and constants.frontVolume==0 and
      constants.s415AmbientGeneratedValid==1 and constants.frontS100ProbeMode==0 and
      constants.s533OpticalProbe==0 and program:hasUniform('s417AmbientDissipation') then
    v.base723=key:gsub(':s644',':s608',1)
  end
  if ok and erosion and group=='layer' and dual=='ambient' and not carrier and
      not rec.trace696 and program:hasUniform('s417AmbientDissipation') then
    -- Keep every other discriminator including projection, storage,
    -- lighting stride and the continuous ray switch. No per-draw gsub.
    v.plain699=key:gsub(erosion==2 and ':s644:' or ':s608:',':',1)
  end
  v.projectedLayer674=group=='layer' and projection and dual=='ambient'
  v.projected683=projection and dual=='ambient' and (group=='layer' or constants.volumeMode==5)
  if ok then v.shader=program;M.compiles=M.compiles+1
  else v.message=tostring(program);M.failures=M.failures+1 end
  M.pool[#M.pool+1]=v
  return v
end
-- Each compiled shader owns its uniforms. Track revisions per variant so a
-- switch back to an older variant updates every value changed in between.
-- New inputs may first appear many draws after a variant was compiled.
local function replay675(v,order,sh)
  local active=v.inputs675
  if not active then
    active={};v.inputs675=active;v.sent675={};v.seen675=0
  end
  for i=v.seen675+1,#order do
    local item=order[i]
    if sh:hasUniform(item.name) then active[#active+1]=item end
    v.seen675=i
  end
  local sent=v.sent675
  for i=1,#active do
    local item=active[i]
    if sent[i]~=item.revision then
      local value=item[1]
      if item.n==1 then sh:send(item.name,value)
      else sh:send(item.name,unpack(item,1,item.n)) end
      -- Filaments can override opacity after replay. Samplers may be
      -- released or rebound and must still be validated at every draw.
      if item.name~='volumeOpacity' and (type(value)=='number' or type(value)=='table') then
        sent[i]=item.revision
      end
    end
  end
end
-- A protected call for each draw, without a new closure or captured
-- upvalues. All inputs stay local for nested retries and fallback draws.
local function bind681(v,rec,sh,projection,dualPacket,carrier,rect,frontDecay,frontPacket,filament,depthMode,g)
  if rec.check691 then rec.check691(rec,v,sh,M) end
  if rec.order675 then replay675(v,rec.order675,sh)
  else
    for name,values in pairs(rec.uniforms) do
      local active=v.active[name]
      if active==nil then active=sh:hasUniform(name);v.active[name]=active end
      if active then sh:send(name,unpack(values,1,values.n)) end
    end
  end
  local solo722=v.live722 and not dualPacket
  if v.live722 then
    local resolved=v.sc642 and rec.resolved722 and not solo722
    v.live722.bind(v,solo722,resolved,V.require('CloudDualCelestial632')._S669BContinuousRaysTrial,rec.stride722)
  end
  if v.projected683 and not projection then
    local light=V.require('CloudProjectedLight666')
    if v.projectedLayer674 and light.canBypass674() then light.bypass674(sh)
    else light.bypass683(sh) end
  end
  if v.dual and not solo722 then local bound,err=V.require('CloudDualCelestial632').bind(sh,dualPacket,projection,v);assert(bound,err) end
  if carrier then sh:send('s607Rect',rect) end
  if frontDecay then
    -- A synchronous shader send copies all four floats immediately.
    -- Keep one vector per receiver rather than one per fading front draw.
    local packet=rec.decay693
    if not packet then packet={0,0,0,0};rec.decay693=packet end
    packet[1],packet[2],packet[3]=frontPacket.t,frontPacket.phase,frontPacket.ceiling
    sh:send('s609DecayPacket',packet)
    if filament and frontPacket.single and rec.uniforms.volumeOpacity and sh:hasUniform('volumeOpacity') then
      local opacity=V.require('CloudRetirement609').singleAuthorityOpacity(rec.uniforms.volumeOpacity[1],frontPacket.part)
      if opacity then sh:send('volumeOpacity',opacity) end
    end
  end
  if not depthMode and not carrier then g.setShader(sh) end
end
-- The standard desktop receiver also projects a full world box. It has no
-- S632 light packet and cannot consume S607 depth, even when the host has
-- a depth attachment. Use the same guarded scissor on its beauty path.
local function window694(rec,v,ambient)
  if not (ambient and ambient.requested) then return false end
  if v.dual then return v.dual=='ambient' and rec.bindingOnly and not ambient.depth end
  if not (v.projected694 and rec.coverage686 and (rec.compact674 or (rec.bindingOnly and not ambient.depth))
      and M.selector(rec,'frontNativeDetachedOnly')==0 and M.selector(rec,'s535PhysicalRayAuditMode')==0) then return false end
  local mode=M.selector(rec,'volumeMode')
  return mode==5 or groups674[mode]~=nil
end
local function specialize(master,mesh,depthContext,traceCanvas,ambient,frontPacket,dualPacket,wet634,probe634,wet635,wet636,wet637,wet638)
  local g=love.graphics
  local rec=M.watched[master]
  if not rec then return V.safeCall(g.draw,mesh) end
  M.clock=M.clock+1
  local carrier,rect,why=false,nil,nil
  if ambient and rec.bindingOnly and ambient.requested and ambient.depth then
    local u=rec.uniforms
    rect,why=V.require('AmbientRayCarrier607').rect(u.vp and u.vp[2],u.volumeCenter and u.volumeCenter[1],u.volumeExtent and u.volumeExtent[1],ambient.depth.size)
    if rect==false then
      if type(M._S607Audit)=='function' then M._S607Audit(ambient,rec,rect,why,false) end
      return true -- exact final projected box wholly outside; retain owner
    end
    carrier=type(rect)=='table'
  end
  local d=rec.uniforms.s417AmbientDissipation
  local erosion=ambient~=nil and rec.bindingOnly and d and d[1] and
    (d[1][4]==2 and 2 or d[1][4]==1 and 1 or false)
  -- Only the audited ordinary beauty path; diagnostic and alternate wet modes are unchanged.
  local mode609=rec.uniforms.frontS100ProbeMode and rec.uniforms.frontS100ProbeMode[1]
  local frontDecay=frontPacket~=nil and rec.bindingOnly and mode609==0
  local filament=frontDecay and frontPacket.filament==true
  local sc642Requested=ambient~=nil and ambient.sc642==true
  rec.trace696=not not traceCanvas
  rec.want695=sc642Requested and ambient.light695==true and ambient.requested==true
    and not ambient.depth and not traceCanvas and mode609==0 and not V.require('CloudFragment646')._S646FragmentRegistryTrial
  rec.resolved722=sc642Requested and dualPacket~=nil
  local viewport722,x722,y722,w722,h722
  if rec.want695 and not rec.noLight695 and rec.entry692 and dualPacket then
    rec.want695,viewport722,x722,y722,w722,h722=V.require('CloudLight695').canShade722(g,mesh,rec,ambient.window695)
  end
  local projection=dualPacket and dualPacket._s666 and V.require('CloudProjectedLight666')
  if projection and not projection.ready(dualPacket) then projection=nil end
  local v=variant(rec,carrier,erosion,frontDecay,filament,dualPacket,wet634,probe634,wet635,wet636,wet637,wet638,sc642Requested,projection,nil,
    not traceCanvas and (not mode609 or mode609==0))
  if not v then return false,'S671 compile limit' end
  if v.stage722 and not traceCanvas then
    local opening=V.peek('ClearSky688')
    if opening and not opening.submit722(v.stage722) then
      M.staged722=(M.staged722 or 0)+1
      return false,'S671 compile limit'
    end
    v.stage722=nil
  end
  if rec.edgeControl688 then
    local k=M.selector(rec,'volumeMode')
    local relevant=k==4 or k==6 or (v.sc642 and (not v.live722 or rec.resolved722) and not V.require('CloudFragment646')._S646FragmentRegistryTrial)
    local edge=relevant and V.require('CloudRadiance571').detail671() and 1 or 0
    if not M.same675(rec,'wxEdge688',edge) then M.record(rec,'wxEdge688',edge) end
  end
  if not v.shader and v.key:find(':s669b',1,true) then
    M.last669BFailure=v.message
    v=variant(rec,carrier,erosion,frontDecay,filament,dualPacket,wet634,probe634,wet635,wet636,wet637,wet638,sc642Requested,projection,true)
  end
  if projection and not v.shader then
    local plain=variant(rec,carrier,erosion,frontDecay,filament,dualPacket,wet634,probe634,wet635,wet636,wet637,wet638,sc642Requested)
    -- A failure shared by both programs is not evidence of a bad light
    -- atlas. Avoid disabling all other families on an unrelated wet error.
    if plain.shader then
      projection.reject(v.message)
      projection=nil
      v=plain
    end
  end
  if not v.shader and wet634 and not probe634 and rec.bindingOnly and (mode609==33 or mode609==34) then
    -- Keep the real depth and Beer paths if a driver rejects optional wet
    -- relief. Preserve the calibrated coefficient and both beams first.
    -- All retries happen before any submission and retain the shader LRU.
    M.lastWetFailure=v.message
    if wet636 then
      v=variant(rec,carrier,erosion,frontDecay,filament,dualPacket,true,nil,wet635,false,false,false,false,projection)
    end
    if not v.shader then
      projection=nil
      v=variant(rec,carrier,erosion,frontDecay,filament,nil)
    end
  end
  -- Keep the prior valid cloud rather than losing its draw on a rejected trial.
  -- The remaining retries below compile without a projected field.
  if not v.shader then projection=nil end
  if sc642Requested and not v.shader then
    if type(M._S642Audit)=='function' then M._S642Audit(ambient,false,false,v.message) end
    v=variant(rec,carrier,erosion,frontDecay,filament,dualPacket,wet634,probe634,wet635,wet636,wet637,wet638)
  end
  if frontDecay and not v.shader then
    if type(M._S609Audit)=='function' then M._S609Audit(frontPacket,rec,false,v.message) end
    frontDecay=false;v=variant(rec,carrier,erosion,false,nil,dualPacket,wet634,probe634,wet635,wet636,wet637,wet638)
  end
  if erosion==2 and not v.shader then
    why=v.message;erosion=1;v=variant(rec,carrier,erosion,frontDecay,filament,dualPacket,wet634,probe634,wet635,wet636,wet637,wet638)
  end
  if erosion and not v.shader then
    why=v.message;erosion=false;v=variant(rec,carrier,false,frontDecay,filament,dualPacket,wet634,probe634,wet635,wet636,wet637,wet638)
  end
  if carrier and not v.shader then
    why=v.message;carrier=false;v=variant(rec,false,erosion,frontDecay,filament,dualPacket,wet634,probe634,wet635,wet636,wet637,wet638)
  end
  if ambient and type(M._S608Audit)=='function' then M._S608Audit(ambient,rec,erosion and true or false,v.message) end
  if ambient and type(M._S607Audit)=='function' then M._S607Audit(ambient,rec,rect,why,carrier) end
  if not v.shader then
    M.lastFailure=v.message
    if rec.bindingOnly or rec.compact674 then return false,v.message end
    return V.safeCall(g.draw,mesh)
  end
  local sh=v.shader
  local mode=rec.uniforms.frontS100ProbeMode and rec.uniforms.frontS100ProbeMode[1]
  local depthMode=mode==20 or mode==21 or mode==22 or mode==24 or mode==28 or mode==31 or mode==34
  if depthMode and (not depthContext or not rec.bindingOnly or (traceCanvas and mode~=22)) then
    return false,'S602 missing verified scene-depth contract'
  end
  local ok,why=pcall(bind681,v,rec,sh,projection,dualPacket,carrier,rect,frontDecay,frontPacket,filament,depthMode,g)
  if not ok then
    M.failures=M.failures+1;M.lastFailure=tostring(why)
    g.setShader(master)
    if v.live722 and not rec.noShare722 then
      -- No submission yet. Remove siblings too, so exact-key hits and
      -- pending-light fallbacks cannot reuse a rejected binding contract.
      rec.noShare722=true
      for i=#M.pool,1,-1 do
        local entry=M.pool[i]
        if entry.rec==rec and entry.live722 then
          table.remove(M.pool,i)
          pcall(entry.shader.release,entry.shader)
        end
      end
      return specialize(master,mesh,depthContext,traceCanvas,ambient,frontPacket,dualPacket,wet634,probe634,wet635,wet636,wet637,wet638)
    end
    if erosion==1 and v.base723 then
      v.base723=nil
      return specialize(master,mesh,depthContext,traceCanvas,ambient,frontPacket,dualPacket,wet634,probe634,wet635,wet636,wet637,wet638)
    end
    if not erosion and v.plain699 then
      -- No draw has been submitted. Stop lending this variant and bind
      -- the ordinary program before trying broader compatibility fallbacks.
      v.plain699=nil
      return specialize(master,mesh,depthContext,traceCanvas,ambient,frontPacket,dualPacket,wet634,probe634,wet635,wet636,wet637,wet638)
    end
    if v.pair692 and not rec.noPair692 then
      -- A validated shader can still reject a sampler at replay. Before
      -- any submission, retry once using both original R16F textures.
      rec.noPair692=true;M.pairFailure692=tostring(why)
      return specialize(master,mesh,depthContext,traceCanvas,ambient,frontPacket,dualPacket,wet634,probe634,wet635,wet636,wet637,wet638)
    end
    if v.projected683 and not projection and not rec.noBypass674 then
      rec.noBypass674=true
      return specialize(master,mesh,depthContext,traceCanvas,ambient,frontPacket,dualPacket,wet634,probe634,wet635,wet636,wet637,wet638)
    end
    if v.group674 and not rec.split674 then
      -- No submission has occurred. Retry with constant family selectors
      -- before considering any fallback that changes the requested light.
      rec.split674=true
      return specialize(master,mesh,depthContext,traceCanvas,ambient,frontPacket,dualPacket,wet634,probe634,wet635,wet636,wet637,wet638)
    end
    if projection then
      projection.reject(why)
      return specialize(master,mesh,depthContext,traceCanvas,ambient,frontPacket,dualPacket,wet634,probe634,wet635,wet636,wet637,wet638)
    end
    if carrier then
      if type(M._S607Audit)=='function' then M._S607Audit(ambient,rec,rect,why,false) end
      return specialize(master,mesh,depthContext,traceCanvas,nil,frontPacket,dualPacket,wet634,probe634,wet635,wet636,wet637,wet638)
    end
    if rec.bindingOnly or rec.compact674 then return false,why end
    return V.safeCall(g.draw,mesh)
  end
  local success,result,submitted
  if rec.device671 then rec.submitted671=true end
  if carrier then
    success,result,submitted=V.require('WetShieldDepth602').submit(g,sh,mesh,ambient.depth)
    if not success then
      g.setShader(master)
      -- Optional experimental failure never falsely claims a draw. Retry
      -- the original valid owner shader with the original scene attachment.
      if type(M._S607Audit)=='function' then M._S607Audit(ambient,rec,rect,result,false) end
      if rec.device671 and submitted~=false then return false,result end
      if rec.device671 then rec.submitted671=false end
      return specialize(master,mesh,depthContext,traceCanvas,nil,frontPacket,dualPacket,wet634,probe634,wet635,wet636,wet637,wet638)
    end
  elseif depthMode then
    success,result,submitted=V.require('WetShieldDepth602').submit(g,sh,mesh,depthContext,traceCanvas)
    if rec.device671 and submitted==false then rec.submitted671=false end
  elseif window694(rec,v,ambient)
      and not traceCanvas and M.selector(rec,'frontVolume')==0 and M.selector(rec,'s415AmbientGeneratedValid')==1
      and M.selector(rec,'frontS100ProbeMode')==0 and M.selector(rec,'s533OpticalProbe')==0
      and M.selector(rec,'s459CiSourcePixelProbe')==0 and M.selector(rec,'s198CirrusTraceMode')==0 then
    local clip=V.require('AmbientRayCarrier607')
    if v.light695 and rec.want695 then
      success,result=v.light695.submit(g,mesh,rec,v,clip,viewport722 or ambient.window695,viewport722~=nil,x722,y722,w722,h722)
    else
      success,result=clip.submit680(g,mesh,rec.uniforms,V.safeCall,ambient.window695)
    end
  else success,result=V.safeCall(g.draw,mesh) end
  g.setShader(master)
  if frontPacket and type(M._S609Audit)=='function' then M._S609Audit(frontPacket,rec,frontDecay and success==true,result) end
  if success then M.draws=M.draws+1 end
  -- Distinguish the actual submitted specialization from a requested flag,
  -- a geometric cull or the less capable fallback variant.
  if success and carrier and erosion==2 and v.sc642 and ambient.frame654 then
    V.require('CloudFragmentOptics654').ack(ambient.frame654,ambient.entry654,rec)
  end
  if ambient and type(M._S644Audit)=='function' then M._S644Audit(ambient,rec,erosion==2,success==true,result) end
  if sc642Requested and type(M._S642Audit)=='function' then M._S642Audit(ambient,v.sc642==true,success==true,result) end
  if wet638 and type(M._S638Audit)=='function' then M._S638Audit(v.march638==true,success==true,mode,probe634==true) end
  if wet637 and type(M._S637Audit)=='function' then M._S637Audit(v.pockets637==true,success==true,mode,probe634==true) end
  if wet636 and type(M._S636Audit)=='function' then M._S636Audit(v.relief636==true,success==true,mode,probe634==true) end
  if wet635 and type(M._S635Audit)=='function' then M._S635Audit(v.diffuse635==true,success==true,mode,result) end
  if wet634 and type(M._S634Audit)=='function' then M._S634Audit(v.optical634==true,success==true,mode,probe634==true,result) end
  if dualPacket and type(M._S632Audit)=='function' then M._S632Audit(v.dual,dualPacket,success==true,result) end
  return success,result
end
-- A registered receiver is a reflection-only shader. Never submit it as a
-- fallback. Lazily build the original hardware material, once per master.
-- Replay only active bindings and turn the wet-only branch selector back to
-- ordinary beauty. No extra depth attachment, carrier, or transfer ack.
local function buildNative687(g,rec,source)
  local code=rec.coverage686 and rec.coverage686(source) or source
  local ranged=V.require('CloudRange687').compile(code)
  local shaped=rec.contour689 and rec.contour689(ranged) or ranged
  local bounded=rec.empty690 and rec.empty690(shaped) or shaped
  local ok,shader=pcall(g.newShader,bounded)
  if not ok and bounded~=shaped then
    M.emptyFailure690=tostring(shader)
    ok,shader=pcall(g.newShader,shaped)
  end
  if not ok and shaped~=ranged then
    M.contourFailure689=tostring(shader)
    ok,shader=pcall(g.newShader,ranged)
  end
  if not ok and ranged~=code then
    M.rangeFailure687=tostring(shader)
    ok,shader=pcall(g.newShader,code)
  end
  return ok,shader,code
end
local function nativeDraw693(g,rec,mesh)
  if not rec.native671 then
    -- The old ordinary driver first tried the detailed program. Preserve
    -- that exact source if a compact variant is rejected, then retain
    -- the previous reduced-detail retry if the driver rejects it too.
    if rec.compact674 and rec.source:find('S671 source-local',1,true) then
      local built,program=buildNative687(g,rec,rec.source)
      if built and program then rec.native671=program end
    end
    if not rec.native671 then
      local source=V.require('CloudRadiance571').compile(rec.original671,true)
      local built,program,code=buildNative687(g,rec,source)
      if not built and code~=source then built,program=pcall(g.newShader,source) end
      assert(built,program)
      rec.native671=assert(program)
    end
    rec.nativeActive671={}
  end
  local sh=rec.native671
  if rec.check691 then rec.check691(rec,rec.nativeActive671,sh,M) end
  for name,values in pairs(rec.uniforms) do
    local active=rec.nativeActive671[name]
    if active==nil then active=sh:hasUniform(name);rec.nativeActive671[name]=active end
    if active then
      if name=='frontS100ProbeMode' and values[1]>=7 then sh:send(name,0)
      else sh:send(name,unpack(values,1,values.n)) end
    end
  end
  g.setShader(sh)
  g.draw(mesh)
end
local function ordinary(rec,master,mesh)
  local g=love.graphics
  if rec.native671==false then return false,rec.nativeError671 end
  local ok,why=pcall(nativeDraw693,g,rec,mesh)
  local restored,err=pcall(g.setShader,master)
  if not restored then return false,err end
  if not ok then
    if not rec.native671 then rec.native671=false;rec.nativeError671=tostring(why) end
    M.desktop671.nativeFailure=tostring(why)
    return false,why
  end
  M.desktop671.fallbacks=M.desktop671.fallbacks+1
  return true
end

function M.draw(master,mesh,depthContext,traceCanvas,...)
  local rec=M.watched[master]
  if not (rec and rec.device671) then return specialize(master,mesh,depthContext,traceCanvas,...) end
  local probe=rec.uniforms.frontS100ProbeMode
  local mode=probe and probe[1]
  -- Diagnostics and explicitly missing depth contracts must fail closed.
  if not depthContext and (mode==20 or mode==21 or mode==22 or mode==24 or mode==28 or mode==31 or mode==34) then
    return false,'S602 missing verified scene-depth contract'
  end
  if traceCanvas or mode==22 or mode==35 then
    local ran,ok,why=pcall(specialize,master,mesh,depthContext,traceCanvas,...)
    if ran then return ok,why end
    pcall(love.graphics.setShader,master)
    return false,ok==exhausted and 'S671 compile limit' or tostring(ok)
  end
  local enabled=rec.compact674 or M._S671DesktopGPUTrial==true
  -- A queued owner can outlive a change of desktop mode. Draw the
  -- ordinary generated material with all experimental packets removed
  -- during that handoff, without compiling the full native program.
  local handoff=not enabled and generated697(rec)
  if (enabled or handoff) and not rec.failed671 then
    rec.submitted671=false
    rec.refusals697=0
    local ran,ok,reason
    local family=M.selector(rec,'volumeMode')
    local plain=handoff or (rec.plain697 and rec.plain697[family] and generated697(rec))
    if plain then ran,ok,reason=pcall(specialize,master,mesh)
    else ran,ok,reason=pcall(specialize,master,mesh,depthContext,traceCanvas,...) end
    if ran and ok then return true,reason end
    if not ran then reason=ok end
    if reason==exhausted or reason=='S671 compile limit' then
      -- A temporary limit is not a driver rejection. The lookup stopped
      -- before eviction or shader binding. Leave ownership unclaimed and
      -- retry on the next draw instead of compiling the full master here.
      return false,'S671 compile limit'
    end
    -- A rejected lighting program need not invalidate a whole receiver.
    -- Reuse the regular pruned, single-light shader for this family. The
    -- renderer still binds both ages, honours packing and crop contracts,
    -- and issues no fragment-transfer acknowledgement. Never retry an
    -- ambiguous submission or a temporary compile-budget miss.
    if rec.bindingOnly and not plain and not rec.submitted671 and
        select(3,...) and (family==5 or groups674[family]) and generated697(rec) then
      local restored=pcall(love.graphics.setShader,master)
      if restored then
        local retry,drawn,why=pcall(specialize,master,mesh)
        if retry and drawn then
          rec.plain697=rec.plain697 or {}
          rec.plain697[family]=tostring(reason or 'lighting program unavailable')
          M.desktop671.compactFallbacks697=(M.desktop671.compactFallbacks697 or 0)+1
          return true,why
        end
        if drawn==exhausted or why=='S671 compile limit' then return false,'S671 compile limit' end
      end
    end
    rec.failed671=tostring(reason or 'S671 specialized draw failed')
    M.desktop671.reason=rec.failed671
    -- A submission may have reached the target even if state restoration
    -- failed. Retry only on the next owner draw in that case.
    if rec.submitted671 then
      pcall(love.graphics.setShader,master)
      return false,reason
    end
  end
  return ordinary(rec,master,mesh)
end
return M
