-- S495 private 3-program / 2-WMO-genus bounded shader selection.
-- This is a source contract. It does NOT claim 3 shader programs were drawn.
-- Runs with original host-loaded weather_fx CinematicAtmos; no mock clouds in game.
return function(C)
  local count=0
  local function eq(label,got,want)
    assert(got==want,label..': got '..tostring(got)..' expected '..tostring(want))
    count=count+1
  end
  local function scene(modes,opts)
    local rs={}
    for i,m in ipairs(modes) do
      rs[i]={mode=m,n=1,key='world:owner:'..tostring(i),
        family=C._S494ModeFamily[m],_frontBlendWeight=1}
    end
    for i,values in pairs(opts or {}) do for k,v in pairs(values) do rs[i][k]=v end end
    return rs
  end
  local valid=scene({10,8,4,8})
  eq('OFF S495',C._S495ThreeModeTwoFamilySelection(valid,false),nil)
  eq('S495 defaults false',C._S495ThreeModeTwoFamilyTrial,false)
  C._S493HomogeneousFamilyShaderTrial=true
  C._S494TwoFamilyShaderTrial=true
  eq('still OFF S495',C._S495ThreeModeTwoFamilySelection(valid,false),nil)
  C._S495ThreeModeTwoFamilyTrial=true
  local got=C._S495ThreeModeTwoFamilySelection(valid,false)
  eq('valid first appearance 10',got and got[1],10)
  eq('valid second appearance 8',got and got[2],8)
  eq('valid third appearance 4',got and got[3],4)
  eq('no duplicated mode',got and got[4],nil)
  eq('original order untouched',valid[1].mode,10)
  eq('original owner untouched',valid[4].key,'world:owner:4')
  for _,m in ipairs({0,1,3,5,6,7,8}) do
    for _,order in ipairs({{4,10,m},{m,4,10},{10,m,4},{10,4,m}}) do
      local list=C._S495ThreeModeTwoFamilySelection(scene(order),false)
      eq('accept ordered 2-genus 3-mode '..m..':'..table.concat(order,','),list and #list,3)
      for i=1,3 do eq('original shader order '..m..':'..i,list[i],order[i]) end
    end
  end
  for a=0,10 do
    for b=0,10 do
      local rs=scene({a,b,8})
      local expected=(a==4 and b==10 or a==10 and b==4) and 8~=a and 8~=b
      eq('other modes fail closed '..a..':'..b,C._S495ThreeModeTwoFamilySelection(rs,false)~=nil,expected)
    end
  end
  local cases={
    {name='storm Ns',r=scene({4,10,2})},
    {name='storm Cb',r=scene({4,10,9})},
    {name='front owned',r=scene({4,10,8}, {[1]={front=true}})},
    {name='detached owned',r=scene({4,10,8}, {[2]={_detachedWispOnly=true}})},
    {name='wrong family label',r=scene({4,10,8},{[3]={family='cumulus'}})},
    {name='third actual genus',r=scene({4,10,8,6})},
    {name='no Cu near',r=scene({10,8})},
    {name='no Cu far',r=scene({4,8})},
    {name='single Cu genus',r=scene({4,10,4})},
    {name='invalid fractional mode',r=scene({4,10,8},{[1]={mode=4.5}})},
    {name='invalid unknown mode',r=scene({4,10,8},{[1]={mode=42}})},
    {name='zero third',r=scene({4,10,8},{[3]={n=0}})},
    {name='disabled blend',r=scene({4,10,8},{[3]={_frontBlendWeight=0}})},
    {name='empty queue',r={}},
  }
  for _,t in ipairs(cases) do eq(t.name,C._S495ThreeModeTwoFamilySelection(t.r,false),nil) end
  eq('detached global',C._S495ThreeModeTwoFamilySelection(valid,true),nil)
  C._S494TwoFamilyShaderTrial=false
  eq('requires S494',C._S495ThreeModeTwoFamilySelection(valid,false),nil)
  C._S494TwoFamilyShaderTrial=true
  C._S493HomogeneousFamilyShaderTrial=false
  eq('requires S493',C._S495ThreeModeTwoFamilySelection(valid,false),nil)
  C._S493HomogeneousFamilyShaderTrial=true
  C._S495ThreeModeTwoFamilyTrial=false
  eq('turning S495 off removes 3-mode path',C._S495ThreeModeTwoFamilySelection(valid,false),nil)
  C._S493HomogeneousFamilyShaderTrial=false
  C._S494TwoFamilyShaderTrial=false
  -- Native-host source cache contract. Only shadow module state during this
  -- isolated check; restore the genuine GPU state before returning to game.
  if type(C._ensureResidentStratiformVolumeRenderer)=='function' then
    local realState,realTriple=C._residentStratiformVolumeState,C._s495Triple
    local released={}
    local function shader(id)
      return {release=function(self) released[id]=(released[id] or 0)+1 end}
    end
    local shaders={['family:4']=shader(4),['family:8']=shader(8),['family:10']=shader(10)}
    local fake={mesh={},shader=shaders['family:10'],_s493Mode=10,
       _s493ShaderPool=shaders,_s493ShaderOrder={'family:4','family:8','family:10'}}
    C._residentStratiformVolumeState=fake;C._s495Triple=nil
    eq('leaving triple keeps active state',C._ensureResidentStratiformVolumeRenderer(10),fake)
    eq('inactive variant reduced to 2',#fake._s493ShaderOrder,2)
    eq('oldest shader released',released[4],1)
    eq('active shader retained',released[10],nil)
    eq('active shader remains pooled',fake._s493ShaderPool['family:10'],fake.shader)
    C._residentStratiformVolumeState=realState;C._s495Triple=realTriple
  end
  return count
end
