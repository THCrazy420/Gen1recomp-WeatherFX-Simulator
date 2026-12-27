-- S494 private source contract, no ROM/saves, no fake Director sky.
-- Must be run with the original host's loaded Weather FX CinematicAtmos table.
return function(C)
  assert(C._S493HomogeneousFamilyShaderTrial==false)
  assert(C._S494TwoFamilyShaderTrial==false)
  local checks=0
  local function test(label,result,expected)
    assert(result==expected,label..' got '..tostring(result)..' expected '..tostring(expected))
    checks=checks+1
  end
  local regions={{n=3,mode=8,key='world:ci'},{n=2,mode=5,key='world:sc'},
    {n=1,mode=8,key='world:ci-next'}}
  test('default disabled A',select(1,C._S494TwoFamilySelection(regions,false)),nil)
  test('default disabled B',select(2,C._S494TwoFamilySelection(regions,false)),nil)
  C._S493HomogeneousFamilyShaderTrial=true
  test('S494 still off',select(1,C._S494TwoFamilySelection(regions,false)),nil)
  C._S494TwoFamilyShaderTrial=true
  local family=C._S494ModeFamily
  for a=0,10 do
    for b=0,10 do
      local one,two=C._S494TwoFamilySelection({{n=2,mode=a,key='a'},
        {n=1,mode=b,key='b'}, {n=1,mode=a,key='a2'}},false)
      local twoActual=(a~=b and family[a]~=family[b] and
        a~=2 and a~=9 and b~=2 and b~=9)
      test('distinct-genus A '..a..':'..b,one,twoActual and a or nil)
      test('distinct-genus B '..a..':'..b,two,twoActual and b or nil)
    end
  end
  local old1,old2=regions[1],regions[2]
  local a,b=C._S494TwoFamilySelection(regions,false)
  test('order first',a,8);test('order second',b,5)
  test('preserved owner 1',regions[1],old1)
  test('preserved owner 2',regions[2],old2)
  -- Critical native-source edge case: mode 10 is *distant cumulus*,
  -- not a second WMO genus next to original cumulus mode 4.
  test('cumulus LOD not second genus A',select(1,C._S494TwoFamilySelection({
    {n=2,mode=4,family='cumulus'},
    {n=6,mode=10,family='cumulus'}},false)),nil)
  test('cumulus LOD not second genus B',select(2,C._S494TwoFamilySelection({
    {n=2,mode=4,family='cumulus'},
    {n=6,mode=10,family='cumulus'}},false)),nil)
  test('mismatched mode-fam rejected',select(1,C._S494TwoFamilySelection({
    {n=2,mode=8,family='cumulus'},
    {n=2,mode=6,family='altocumulus'}},false)),nil)
  test('third GPU mode rejected even only two genera',select(1,C._S494TwoFamilySelection({
    {n=2,mode=4,family='cumulus'},{n=1,mode=8,family='cirrus'},
    {n=2,mode=10,family='cumulus'}},false)),nil)
  test('no ambient Ns with two modes',select(1,C._S494TwoFamilySelection({
    {n=2,mode=2,family='nimbostratus'},{n=1,mode=8,family='cirrus'}},false)),nil)
  test('no ambient Cb with two modes',select(1,C._S494TwoFamilySelection({
    {n=2,mode=9,family='cumulonimbus'},{n=1,mode=8,family='cirrus'}},false)),nil)
  local excludes={
    {{n=1,mode=8},{n=1,mode=5},{n=1,mode=3}},
    {{n=1,mode=8},{n=1,mode=2,front=true}},
    {{n=1,mode=8},{n=1,mode=5,_detachedWispOnly=true}},
    {{n=1,mode=8},{n=1,mode=19}},
    {{n=1,mode=8},{n=1,mode=5.25}},
    {{n=1,mode=8},{n=1}},
  }
  for i,scene in ipairs(excludes) do
    test('reject invalid scene '..i,select(1,C._S494TwoFamilySelection(scene,false)),nil)
    test('reject invalid scene B '..i,select(2,C._S494TwoFamilySelection(scene,false)),nil)
  end
  test('reject detached',select(1,C._S494TwoFamilySelection(regions,true)),nil)
  test('empty scene',select(1,C._S494TwoFamilySelection({},false)),nil)
  test('zero count no pair',select(1,C._S494TwoFamilySelection({{n=0,mode=5},{n=3,mode=8}},false)),nil)
  test('opacity zero ignored',select(1,C._S494TwoFamilySelection({
    {n=1,mode=8},{n=1,mode=3,_frontBlendWeight=0},{n=1,mode=5}},false)),8)
  local missing=0;local sends={}
  local shader={hasUniform=function(self,key) return key~='optimizedOut' end,
    send=function(self,key,...) sends[#sends+1]=key end}
  test('optimized-out guarded',C._S494SendActive(shader,'optimizedOut'),true)
  test('optimized-out not sent',#sends,0)
  test('active send',C._S494SendActive(shader,'activeValue',3),true)
  test('active sent',sends[1],'activeValue')
  C._S494BindShared(shader,{}, {}, {}, {},1,{}, {},{},.6,1,{})
  test('shared camera/lighting bound',#sends,12)
  C._S494TwoFamilyShaderTrial=false
  test('OFF reverts',select(1,C._S494TwoFamilySelection(regions,false)),nil)
  C._S493HomogeneousFamilyShaderTrial=false
  return checks
end
