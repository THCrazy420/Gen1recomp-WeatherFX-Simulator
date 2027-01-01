-- Source-level trimming avoids constructing large compiler IR for nested,
-- unreachable physical transport. Preserve else association and directives.
local predicates={['>']=function(a,b)return a>b end,['<']=function(a,b)return a<b end,
  ['>=']=function(a,b)return a>=b end,['<=']=function(a,b)return a<=b end,
  ['==']=function(a,b)return a==b end,['!=']=function(a,b)return a~=b end}
local function closedDirectives(body)
  local depth=0
  for word in body:gmatch('\n%s*#%s*(%w+)')do
    if word=='if' or word=='ifdef' or word=='ifndef' then depth=depth+1
    elseif word=='endif' then depth=depth-1
    elseif (word=='else' or word=='elif') and depth==0 then return false end
    if depth<0 then return false end
  end
  return depth==0
end
-- On the SHA-verified native path, every live generated pair returns
-- from the first branch of wxS243OriginalDensityAt. The legacy code
-- after it is 2,000 lines of unreachable storm, puff and atlas work.
-- Only remove it when the whole balanced function and exit are present.
local function generated674(s,c)
  if c.frontVolume~=0 or c.s415AmbientGeneratedValid~=1 or
     c.frontNativeDetachedOnly~=0 or not s:find('#define WX_S16_SOURCE_VOLUME 1',1,true) then return s end
  local signature='float wxS243OriginalDensityAt(vec3 wp, out float towerMaterialDensity) '
  local a,b=s:find(signature,1,true)
  if not a or s:find(signature,b+1,true) then return s end
  local _,endFn=s:find('^%b{}',b+1)
  if not endFn then return s end
  local start,open=s:find('if (s415AmbientGeneratedValid>0.5 && frontVolume<0.5) ',b,true)
  if not start or open>=endFn then return s end
  local _,close=s:find('^%b{}',open+1)
  if not close or close>=endFn or not s:sub(open,close):find('return sourceRho;%s*}$')
      or not s:sub(close+1,close+10):find('^%s*#endif') then return s end
  -- This material is already preprocessed for WX_S16. Keep its original
  -- q transform, generated reads and the nested early returns as written.
  local body=s:sub(open+1,close)
  if not closedDirectives(body) then return s end
  local replacement=[[{
    towerMaterialDensity=0.0;
    vec3 q=(wp-volumeCenter)/max(volumeExtent,vec3(0.001));
    ]]..body..'\n  }'
  return s:sub(1,b)..replacement..s:sub(endFn+1),true
end
-- In the verified procedural shader, one of two adjacent branches always
-- returns for a fixed mode 4..10. Keep the original setup and complete
-- selected block, including all early exits. Never specialize a live mode.
local function proceduralDensity721(s,mode)
  if not s:find('#define WX_S16_SOURCE_VOLUME 1',1,true)
      or not s:find('const float volumeMode = '..mode..'.0;',1,true)
      or not s:find('float wxMode(float lo,float hi) { return step(lo,volumeMode)*(1.0-step(hi,volumeMode)); }',1,true) then return s end
  local signature='float wxS243OriginalDensityAt(vec3 wp, out float towerMaterialDensity) '
  local _,b=s:find(signature,1,true)
  if not b or s:find(signature,b+1,true) then return s end
  local _,last=s:find('^%b{}',b+1)
  local first,open=s:find('if (cb>0.5) ',b,true)
  if not last or not open or open>=last then return s end
  local setup=s:sub(b+1,first-1)
  if not setup:find('float cb=wxMode(3.5,4.5)+wxMode(8.5,9.5);',1,true)
      or not setup:find('float cuDistant=wxMode(9.5,10.5);',1,true) then return s end
  local _,close=s:find('^%b{}',open+1)
  if not close or close>=last then return s end
  local exit='return clamp%(plan%*vertical%*internal%*1%.12,0%.0,1%.0%);%s*}$'
  if mode~=4 and mode~=9 then
    _,open=s:find('^%s*if %(volumeMode>4%.5 && volumeMode<8%.5 || cuDistant>0%.5%) ',close+1)
    if not open then return s end
    _,close=s:find('^%b{}',open+1)
    if not close or close>=last then return s end
    exit='return clamp%(sourceDensity,0%.0,1%.0%);%s*}$'
  end
  local body=s:sub(open+1,close)
  if not body:find(exit) or not closedDirectives(body) or not closedDirectives(s:sub(first,last)) then return s end
  return s:sub(1,first-1)..body..'\n  '..s:sub(last)
end
-- Drop singleton declarations only. Any reference, even in an inactive
-- preprocessor branch, keeps its declaration. Arrays, compound declarations
-- and initializers other than the selector literals are left untouched.
local function declarations675(source,range690)
  -- S534 folds away the last read of the disabled optical probe. Count
  -- its later use by CloudRange687 so the existing selector survives.
  -- Never create a missing selector or alter a probe's value.
  local names={}
  for name in source:gmatch('[%w_]+') do names[name]=(names[name] or 0)+1 end
  range690=range690 and names.s533OpticalProbe==1 and source:find('float jA=0.0;',1,true)~=nil
  if range690 then names.s533OpticalProbe=2 end
  local function unused(name) if names[name]==1 then return '' end end
  source=source:gsub('%f[%w_]uniform%s+[%w_]+%s+([%w_]+)%s*;',unused)
  source=source:gsub('%f[%w_]const%s+float%s+([%w_]+)%s*=%s*%d+%.0%s*;',unused)
  return source,range690
end
-- Fold only the audited generated paths. Any different shader transform
-- keeps the original S676 blocks intact.
local function region677(s,first,last,keys)
  local a=s:find(first,1,true)
  if not a then return end
  local b=s:find(last,a+#first,true)
  local key=b and keys[b-a]
  if not key then return end
  local block=s:sub(a,b-1)
  local data=love and love.data
  if data and data.hash and data.encode and
     data.encode('string','hex',data.hash('sha256',block))==key then return a,b,block end
end
local function transport677(s,c)
  if c.s533IncidentTransportTrial~=4 or c.s534NoDoubleWeatherToneTrial~=1
     or c.s535PhysicalRayAuditMode~=0 or c.s228AllCloudSunShading~=1
     or c.s533OpticalProbe~=0 or c.s198CirrusTraceMode~=0 then return s end
  -- The ordinary desktop material has a fixed selector and two exclusive
  -- shadow integrations. Keep the selected loop verbatim. Do not touch the
  -- variable-mode dual celestial path.
  if c.volumeMode then
    local a,b,body=region677(s,
      'if (s533IncidentTransportTrial>0.5 && s415AmbientGeneratedValid>0.5 && frontVolume<0.5 &&',
      'float sunT=exp(-clamp(sunTau,0.0,10.0));',
      {[1199]='982a88fef2a1cd26506109c962e2e4ae8b7a7193f97c66128f2f2d677737ec03'})
    if body then
      local thermal=(c.volumeMode==4 or c.volumeMode==6)
      local branch=thermal and body:match('%b{}') or body:match('(%b{})%s*$')
      if branch then s=s:sub(1,a-1)..branch..'\n        '..s:sub(b) end
    end
  end
  -- The active incident transport overwrites the legacy sun tint. Its
  -- only live input from that stage is the crown term.
  local a,b=region677(s,'float viewPhase=.74+',
    'if (s533IncidentTransportTrial>0.5 &&\n            s415AmbientGeneratedValid>0.5 && frontVolume<0.5) {',
    {[2242]='bdb38e1a5a4467bdf4b46839c08a7a2e7ff485a00236f5faa9139905508b9479',
     [2288]='b2becac25fcb4fbb035411d573d26625ae4888a15efe96f783247cbb8c95c1a0',
     [2412]='184438af8da6b11a15c291d5b9cd01bddac2c8c41f6ccf4ceb7181da20eb1622'})
  if a then
    s=s:sub(1,a-1)..[[float crown=smoothstep(.22,.92,h);
        vec3 lightColor=vec3(0.0);
        ]]..s:sub(b)
  end
  -- S105 is disabled. Any surviving pixel has alpha above .002, hence
  -- transmittance below .999. It always uses integrated incident color.
  local first,last,tail=region677(s,'float meanH=heightSum','\n  }\n#endif',
    {[7816]='aa77ff2cce6204361159586763d5c94ef3640fe1a012a20a2cb966c4356f2f7c',
     [7578]='46bf18195892fcb36aa8783b4548a4e8f62c8e8f4bf986b41622c446c506341e'})
  if first then
    local sc=tail:match('if %(volumeMode>4%.5 && volumeMode<5%.5 && frontVolume<0%.5%) %b{}') or ''
    if #tail==7816 and sc=='' then return s end
    s=s:sub(1,first-1)..[[float familyAlphaCap=0.84*str+0.72*alt+0.90*nim+0.50*cir+0.96*cb;
    float sourceAlpha=clamp(1.0-s216Trans,0.0,0.988);
    float accA=min(familyAlphaCap,sourceAlpha);
    if (accA<=0.002) discard;
    vec3 outC=clamp(s216Radiance/max(sourceAlpha,0.001),vec3(0.0),vec3(1.25));
    ]]..sc.."\n"..[[
#ifndef LOVE_GAMMA_CORRECT
    if(s533IncidentTransportTrial>3.5)
      outC=linearToGammaPrecise(max(outC,vec3(0.0)));
#endif
    return vec4(outC,accA)*color;]]..s:sub(last)
  end
  return s
end
-- Called only for the exact generated ambient path below.
local function ambient676(s,c)
  -- This exact post-pruning wrapper only forwards world-space density.
  -- All atlas/membership operations have already folded away. Its remaining
  -- detail, override and diagnostic branches must also be disabled.
  if c.s524ScMember3DTrial==0 and c.s525ScMemberOpticalProbe==0
     and c.s246FamilySourceEnabled==0 and c.s249UnderfaceEnabled==0
     and c.s244True3DDetailMode==0 and c.s243FamilyFinishMode==0 then
    local signature='float densityAt(vec3 wp, out float towerMaterialDensity, out vec3 s528Stages) '
    local a,b=s:find(signature,1,true)
    local last=b and s:match('^%b{}()',b+1)
    local data=love and love.data
    if last and last-a==7903 and data and data.hash and data.encode
       and data.encode('string','hex',data.hash('sha256',s:sub(a,last-1)))==
        '0cc85a5a9bd2ac7846ad24ff28597766955c44e9c31048eee4ce7f83b770b525' then
      s=s:sub(1,b)..[[{
    s528Stages=vec3(0.0);
    return wxS243OriginalDensityAt(wp,towerMaterialDensity);
  }]]..s:sub(last)
    end
  end
  -- S644 and S608 multiply existing density. After deformation, sampling
  -- and edge feathering, exact zero stays zero for a nonnegative cutoff.
  -- Do not skip even faint nonzero samples or alter the camera step count.
  local erosion=s:find('if (s417AmbientDissipation.w>1.5) {',1,true)
  if erosion then
    -- Before dissolution starts, both S644 survival curves evaluate to
    -- one and the chronological factor is exactly one. Skip the noise
    -- field on every view and shadow tap. Keep the same material, uniform
    -- and transition for the first positive age, even on reused programs.
    local a,b,body=region677(s,'if (s417AmbientDissipation.w>1.5) {',
      '} else if (s417AmbientDissipation.w>0.5)',
      {[1075]='1f8f219453cb0dba26407542f8b738bf4e3804041c140c5f6d330f5164ffa14e'})
    if a then
      s=s:sub(1,a-1)..body:gsub('float ph644=', 'if (t644>0.0) {\n        float ph644=')..
        '}\n      '..s:sub(b)
    end
    s=s:sub(1,erosion-1)..[[if (genuine==0.0 && s416AmbientLifecycleEnvelope.y>=0.0 &&
          s417AmbientDissipation.w>0.5) return 0.0;
      ]]..s:sub(erosion)
  end
  return s
end
-- S693. On verified generated materials, discard the same inactive code
-- before editing the ambient lighting and lifecycle branches. Those edits
-- use the retained generated block. Strip any new comments afterward.
local function prune(source,constants,stage693,group)
  if source:find('/*',1,true) then source=source:gsub('/%*.-%*/',' ') end
  source=source:gsub('//[^\n]*','')
  local generated=stage693=='finish'
  if not generated then source,generated=generated674(source,constants) end
  if stage693=='prepare' then
    if generated then return source end
    return nil
  end
  local ambient=generated and constants.frontS100ProbeMode==0
    and constants.frontS105Mode==0 and constants.frontS96LightGate==0
  -- Procedural ambient clouds use the same main march. None of its
  -- three front-only submarch results can contribute at frontVolume=0.
  -- Keep the selected procedural density, including any flank deformation.
  local procedural721=constants.frontVolume==0 and constants.s415AmbientGeneratedValid==0
    and constants.frontNativeDetachedOnly==0 and constants.frontS100ProbeMode==0
    and constants.frontS105Mode==0 and constants.frontS96LightGate==0
  local mode=constants.volumeMode
  local sheet699=procedural721 and (group=='sheet717' or mode==0 or mode==1 or mode==3)
  local cloud721=procedural721 and (mode==4 or mode==5 or mode==6 or mode==7 or mode==8 or mode==9 or mode==10)
  if cloud721 then source=proceduralDensity721(source,mode) end
  -- These modes have neither an ordinary Cb nor a distant Cu
  -- aggregate. This also holds for the physical nimbostratus shader.
  local deck699=sheet699 or (constants.frontVolume==1 and constants.volumeMode==2
    and constants.frontNativeDetachedOnly==0 and constants.s415AmbientGeneratedValid==0)
  local out,start,scan={},1,1
  while true do
    local a,b=source:find('%f[%w_]if%s*%b()',scan)
    if not a then break end
    local condition=source:sub(a,b)
    local n,op,number,tail=condition:match('^if%s*%(%s*([%w_]+)%s*([<>=!]+)%s*([%d.]+)%s*(.*)%)$')
    local check=predicates[op];local x=constants[n]
    local simple=tail and (tail=='' or (tail:sub(1,2)=='&&' and not tail:find('||',1,true)))
    -- This exact front-only guard also contains a parenthesized OR.
    local core674=constants.frontVolume==0 and condition==[[if (frontS105Mode>0.5 && frontS100ProbeMode<0.5 &&
        (frontS94AnatomyValid>0.5 || s283GeneralNativeVdbTrial>0.5) && frontS88Core.w>0.5 && frontVolume>0.5)]]
    -- frontVolume=0 forces macroPotential and s89CoreOn to zero.
    -- Clipped shield depth feeds only the front mix (weight zero) or
    -- the disabled S96 and S105 cores. Elide three nested density calls.
    local dormant=(ambient or sheet699 or cloud721) and (condition=='if (macroPotential>0.025)'
      or condition=='if (s89CoreOn>0.5)' or condition=='if (shieldSegDt>0.0005)'
      or condition=='if (false)')
    -- In these procedural families the cirrus source experiments share
    -- a compound guard. Only discard an exact conjunction whose trial
    -- selector is a known zero. Keep live, missing or enabled selectors.
    if cloud721 and not condition:find('||',1,true) then
      local trial=condition:match('^if %(wispy>0%.5 && frontVolume<0%.5 && s415AmbientGeneratedValid<0%.5%s+&& (s4%d%d%w+)>0%.5')
      if trial and constants[trial]==0 then dormant=true end
    end
    if deck699 then
      dormant=dormant or condition=='if (cb>0.5)'
        or condition=='if (volumeMode>4.5 && volumeMode<8.5 || cuDistant>0.5)'
        or (constants.frontMacroValid==0 and
          condition=='if ((frontN>0.5 || frontFlankGate>0.01) && frontConvective>0.01 && frontMacroValid>0.5)')
    end
    if dormant or core674 or (simple and x~=nil and check and tonumber(number) and not check(x,tonumber(number))) then
      local first,last=source:find('^%s*%b{}',b+1)
      if first and closedDirectives(source:sub(first,last)) then
        out[#out+1]=source:sub(start,a-1);out[#out+1]='if(false){}';start=last+1;b=last
      end
    end
    scan=b+1
  end
  out[#out+1]=source:sub(start);source=table.concat(out)
  if ambient then source=transport677(ambient676(source,constants),constants) end
  -- Only remove complete, uncalled function definitions. Keep overloads sharing
  -- a reachable name and conservatively preserve cross-directive definitions.
  local definitions,byName={},{};scan=1
  while true do
    local a,b,ret,name=source:find('%f[%w_]([%w_]+)%s+([%w_]+)%s*%b()%s*{',scan)
    if not a then break end
    if ret=='float' or ret=='vec2' or ret=='vec3' or ret=='vec4' or ret=='bool' or ret=='void' then
      local _,last=source:find('^%b{}',b)
      if not last then return source end
      local d={name=name,first=a,last=last};definitions[#definitions+1]=d
      byName[name]=byName[name] or {};table.insert(byName[name],d);scan=last+1
    else scan=a+#ret end
  end
  local needed={}
  local function visit(n)
    if needed[n] then return end;needed[n]=true
    for _,d in ipairs(byName[n] or {})do
      local body=source:sub(d.first,d.last)
      for candidate in body:gmatch('%f[%w_]([%w_]+)%s*%(')do if byName[candidate]then visit(candidate)end end
    end
  end
  visit('position');visit('effect');out={};start=1
  for _,d in ipairs(definitions)do
    if not needed[d.name] and closedDirectives(source:sub(d.first,d.last)) then
      out[#out+1]=source:sub(start,d.first-1);start=d.last+1
    end
  end
  out[#out+1]=source:sub(start)
  return declarations675(table.concat(out),ambient and constants.s534NoDoubleWeatherToneTrial==1
    and constants.s533OpticalProbe==0)
end
return prune
