-- S434 strict state gates and optical single-bin order. SOURCE ONLY; no game.
local root=assert(os.getenv('WFX_S434_SOURCE'),'WFX_S434_SOURCE missing')
local Strict=assert(loadfile(root..'/lib/RegionalStormEdgeAudit434.lua'))({})
local Edge=assert(loadfile(root..'/lib/RegionalStormEdgeAudit433.lua'))({})
local n=0
local function sky(i,key)
  return {enabled=true,path='mesh',directional=true,s428Active=true,
    s430Single=true,s422Source=key,s428Source=key,s430Source=key,
    drawSerial=i+1}
end
local all={s427=true,skyTrial=true,combined=true,
  ablation=true,nativeTrace=true,e1=true}
local function clone(t)
  local c={};for k,v in pairs(t) do c[k]=v end;return c
end
for i=1,1500 do
  local source='front:OWNED:'..i
  local owner='340202603:'..i..':8'
  local morph={sourceKey=source,ownerKey=owner,worldOwned=true}
  local front={front=true,mode=2,key=owner}
  local st=sky(i,source)
  assert(Strict.qualified(morph,front,st,all))
  for _,f in ipairs({'s427','skyTrial','combined','ablation','nativeTrace','e1'}) do
    local flags=clone(all);flags[f]=false
    assert(not Strict.qualified(morph,front,st,flags),f..' incorrectly accepted')
  end
  for _,f in ipairs({'s422Source','s428Source','s430Source'}) do
    local bad=clone(st);bad[f]='front:OTHER:'..i
    assert(not Strict.qualified(morph,front,bad,all),f..' mismatched')
  end
  for _,f in ipairs({'enabled','directional','s428Active','s430Single'}) do
    local bad=clone(st);bad[f]=false
    assert(not Strict.qualified(morph,front,bad,all),f..' missing')
  end
  for _,v in ipairs({'host','never'}) do
    local bad=clone(st);bad.path=v
    assert(not Strict.qualified(morph,front,bad,all),'sky path invalid')
  end
  local bad=clone(st);bad.drawSerial=0
  assert(not Strict.qualified(morph,front,bad,all),'missing sky draw')
  bad=clone(st);bad.drawSerial=0/0
  assert(not Strict.qualified(morph,front,bad,all),'nan sky draw')
  bad=clone(morph);bad.sourceKey='front:WRONG:'..i
  assert(not Strict.qualified(bad,front,st,all),'wrong region')
  bad=clone(front);bad.key='wrong'
  assert(not Strict.qualified(morph,bad,st,all),'wrong owner')
  bad=clone(front);bad._detachedWispOnly=true
  assert(not Strict.qualified(morph,bad,st,all),'detached')
  bad=clone(front);bad.mode=4
  assert(not Strict.qualified(morph,bad,st,all),'mode4')
  n=n+1
end
local geometricField={x=0,z=0,rx=5000,rz=5300,low=225,high=485}
local sampleMorph={band={225,2112,0.57,0.9},cell0={230,1800,600,.9},
 cell1={350,2500,750,.8},cell2={-350,3000,540,.75}}
local sights=assert(Strict.observe(geometricField,sampleMorph,{0,12,0},Edge))
assert(#sights==3 and sights[1].id==0 and sights[3].id==2)
for i,p in ipairs(sights) do
 assert(p.rangeWorld>0 and p.diameterWorldDeg>0 and p.diameterWorldDeg<180)
 assert(p.nsTopWorld>=0 and p.nsBodyWorld>=0)
 assert(p.pitchWorldDeg>-90 and p.pitchWorldDeg<90)
 assert(p.nsTopWorld==Edge.nsPath(geometricField,p.eye,p.target))
end
assert(Strict.observe(geometricField,sampleMorph,{0/0,12,0},Edge)==nil)
local function close(a,b)
  assert(math.abs(a-b)<1e-11, ('%.12g vs %.12g'):format(a,b))
end
local n1,c1=.65,.83
local before=Edge.account({{nsTau=n1,cbTau=c1,daughter=true,order='ns-first'}})
close(before.nsBeforeDaughter,1-math.exp(-n1))
close(before.visible,math.exp(-n1)*(1-math.exp(-c1)))
local mixed=Edge.account({{nsTau=n1,cbTau=c1,daughter=true,order='mixed'}})
close(mixed.nsBeforeDaughter,0)
local after=Edge.account({{nsTau=n1,cbTau=c1,daughter=true,order='cb-first'}})
close(after.nsBeforeDaughter,0)
local b2=Edge.account({{nsTau=.4,cbTau=.3,daughter=false},{nsTau=n1,cbTau=c1,daughter=true,order='ns-first'}})
close(b2.nsBeforeDaughter,1-math.exp(-(.4+n1)))
local b3=Edge.account({{nsTau=.4,cbTau=.3,daughter=false},{nsTau=n1,cbTau=c1,daughter=true,order='cb-first'}})
close(b3.nsBeforeDaughter,1-math.exp(-.4))
local b4=Edge.account({{nsTau=0,cbTau=.4,daughter=false},{nsTau=0,cbTau=.5,daughter=true}})
close(b4.hidden,0)
local cin=assert(io.open(root..'/lib/voxel_atmos/CinematicAtmos.lua')):read('*a')
local manifest=assert(io.open(root..'/manifest.json')):read('*a')
local function has(str) assert(cin:find(str,1,true),'source contract absent '..str) end
has('CinematicAtmos._S433StormEdgeAuditMode=0')
has('local s427Enabled=Ns427 and Ns427.qualified and')
has("V.safeCall(sh.send,sh,'frontS427NsIntegrate',s427Enabled and 1 or 0)")
has('local Strict434=s433Mode>0 and cachedRequire(\'RegionalStormEdgeAudit434\')')
has('s433Enabled=s433Mode>0 and s431Enabled and Edge433 and s427Enabled')
has('Strict434.qualified(f429,r,sky434,{')
has('skyTrial=Sky431._S430SingleRegionalPresentationTrial==true')
has('combined=(tonumber(CinematicAtmos._S409ChannelIsolationMode) or 0)==0')
has('ablation=(tonumber(CinematicAtmos._S151MaterialAblation) or 0)==0')
has('s433NsBeforeDaughter+=nsTau;')
has('local sight=Strict434.observe(r._s424PhysicalNs,f429,cam,Edge433)')
has("print(('[WX-S434-REAL-CAMERA]")
has("V.safeCall(sh.send,sh,'frontS433EdgeAuditMode',s433Enabled and s433Mode or 0)")
local atNs=assert(cin:find('local s427Enabled=Ns427 and Ns427.qualified',1,true))
local atAudit=assert(cin:find('local s433Enabled=s433Mode>0',1,true))
assert(atNs<atAudit,'S427 MUST be evaluated before the audit and sent to the same shader draw')
assert(manifest:find('8%.5%.7%-dev%.309'))
print('WFX_S434_STRICT_SOURCE_PASS',n,'live owner and current-S430 presentation gates; first daughter same-segment Ns accounting; mode OFF')
