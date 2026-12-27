-- Source-only, zero-ROM S433 storm-edge QA; no claim of native screenshots.
local root=assert(os.getenv('WFX_S433_SOURCE'),'WFX_S433_SOURCE absent')
local load=function(n) return assert(loadfile(root..'/lib/'..n..'.lua'))({}) end
local Cells=load('RegionalConvectiveCells425')
local Morph=load('RegionalConvectiveMorph429')
local Split=load('RegionalConvectiveSupport431')
local Edge=load('RegionalStormEdgeAudit433')
local n=0
for i=1,1200 do
  local key='front:OLIVINE:'..i
  local front={front=true,mode=2,key=tostring(340000+i)..':8',convective=.93,fx=-1,fz=0}
  local f={sourceKey=key,ownerKey=front.key,worldOwned=true,coverage=.88,
    x=i*17,z=-i*13,rx=4500+i%25*60,rz=5700+i%23*43,low=225,high=485}
  local old=assert(Cells.build(f,front));local tower=assert(Morph.build(f,front,old))
  assert(Split.qualified(tower,old,front,{field=8},true,true,true))
  assert(Edge.qualified(tower,old,f,front,{field=8},true,true,true))
  assert(not Edge.qualified(tower,old,f,front,{field=2},true,true,true))
  assert(not Edge.qualified(tower,old,f,front,{field=8},false,true,true))
  assert(not Edge.qualified(tower,old,f,front,{field=8},true,false,true))
  assert(not Edge.qualified(tower,old,f,front,{field=8},true,true,false))
  local fake={sourceKey='wrong',ownerKey=front.key,worldOwned=true,coverage=.88,
    x=f.x,z=f.z,rx=f.rx,rz=f.rz,low=f.low,high=f.high}
  assert(not Edge.qualified(tower,old,fake,front,{field=8},true,true,true))
  local detached={front=true,mode=2,key=front.key,convective=.93,_detachedWispOnly=true}
  assert(not Edge.qualified(tower,old,f,detached,{field=8},true,true,true))
  for _,angle in ipairs{{-1,0},{0,1},{1,0},{.707,.707}} do
    local plan=assert(Edge.plan(f,tower,angle[1],angle[2],12))
    assert(#plan==6)
    for _,p in ipairs(plan) do
      local rr=((p.eye[1]-f.x)/f.rx)^2+((p.eye[3]-f.z)/f.rz)^2
      assert(math.abs(math.sqrt(rr)-p.ellipseRadius)<1e-9)
      assert(p.ellipseRadius>1.09)
      assert(p.bodyNsPath>=0 and p.anvilNsPath>=0)
      assert(p.pitchDeg>-90 and p.pitchDeg<90)
      assert(Edge.nsPath(f,p.eye,p.target)==p.anvilNsPath)
    end
  end
  n=n+1
end
local function close(a,b) assert(math.abs(a-b)<1e-10,tostring(a)..' != '..tostring(b)) end
local z=assert(Edge.account({{nsTau=0,cbTau=.7,daughter=true}}))
close(z.visible,z.potential);close(z.hidden,0); assert(z.daughterWon)
local a=assert(Edge.account({{nsTau=1.5,cbTau=0},{nsTau=0,cbTau=.7,daughter=true}}))
close(a.potential,1-math.exp(-.7));close(a.visible,math.exp(-1.5)*(1-math.exp(-.7)))
close(a.hidden,1-math.exp(-1.5));close(a.nsBeforeDaughter,1-math.exp(-1.5))
local m=assert(Edge.account({{nsTau=.5,cbTau=.7,daughter=true,order='mixed'}}))
close(m.visible,(1-math.exp(-1.2))*.7/1.2)
local ff=assert(Edge.account({{nsTau=.5,cbTau=.7,daughter=true,order='ns-first'}}))
close(ff.visible,math.exp(-.5)*(1-math.exp(-.7)))
local bb=assert(Edge.account({{nsTau=.5,cbTau=.7,daughter=true,order='cb-first'}}))
close(bb.visible,1-math.exp(-.7))
local none=assert(Edge.account({{nsTau=2,cbTau=2,daughter=false}}))
assert(not none.daughterWon and none.potential==0 and none.visible==0 and none.hidden==0)
assert(Edge.account({{nsTau=0/0,cbTau=.7,daughter=true}})==nil)
local code=assert(io.open(root..'/lib/voxel_atmos/CinematicAtmos.lua')):read('*a')
local function has(v) assert(code:find(v,1,true),'missing shader/owner gate: '..v) end
has('CinematicAtmos._S433StormEdgeAuditMode=0')
has('uniform float frontS433EdgeAuditMode;')
has('s433Audit=frontS433EdgeAuditMode>0.5 && frontNativeCbValid>0.5')
has('if (s426DaughterOwned && coreTau>0.00001)')
has('s433DaughterPotential+=s433CbOnlyTrans*cbA433;')
has('s433DaughterVisible+=rayTrans*cbPart433;')
has('s433NsBeforeDaughter=s433NsCumTau;')
has("V.safeCall(sh.send,sh,'frontS433EdgeAuditMode',s433Enabled and s433Mode or 0)")
local modeDeclaration=assert(code:find('local s433Mode=math.max',1,true))
local edgeLoad=assert(code:find("local Edge433=s433Mode>0 and cachedRequire",1,true))
assert(modeDeclaration<edgeLoad,'S433 local mode MUST be declared before being used in Edge433 require gate')
has('s433Mode>0 and s431Enabled and Edge433')
has('Edge433.qualified(f429,f425,r._s424PhysicalNs,')
has("print(('[WX-S433-EDGE-PLAN]")
local meta=assert(io.open(root..'/manifest.json')):read('*a')
assert(meta:find('8%.5%.7%-dev%.308'))
print('WFX_S433_EDGE_ATTRIBUTION_PASS',n,'source-bound six exterior geometry QA poses, true daughter vs Ns optical reference, mode 0 OFF')
