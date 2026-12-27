-- S437 exact source, OFF-state and original-storm gates; real native GPU visual test separately.
local root=assert(os.getenv('WFX_S437_SOURCE'))
local function load(n) return assert(loadfile(root..'/lib/'..n..'.lua'))({}) end
local Cells=load('RegionalConvectiveCells425')
local Morph=load('RegionalConvectiveMorph429')
local Split=load('RegionalConvectiveSupport431')
local Shape=load('RegionalConvectiveShape437')
local n=0
for i=1,900 do
 local source='front:OLIVINE:'..i; local owner=tostring(340000+i)..':8'
 local region={sourceKey=source,ownerKey=owner,worldOwned=true,
  coverage=.88,x=i*17,z=-i*13,rx=4500+i%25*60,rz=5700+i%23*43,low=225,high=485}
 local front={front=true,mode=2,key=owner,convective=.93}
 local f425=assert(Cells.build(region,front))
 local f429=assert(Morph.build(region,front,f425))
 assert(Split.qualified(f429,f425,front,{field=8},true,true,true))
 assert(Shape.qualified(f429,f425,front,{field=8},true,true,true,true))
 assert(not Shape.qualified(f429,f425,front,{field=8},true,true,false,true))
 assert(not Shape.qualified(f429,f425,front,{field=8},true,true,true,false))
 assert(not Shape.qualified(f429,f425,front,{field=8},false,true,true,true))
 assert(not Shape.qualified(f429,f425,front,{field=8},true,false,true,true))
 assert(not Shape.qualified(f429,f425,front,{field=2},true,true,true,true))
 local detached={front=true,mode=2,key=owner,_detachedWispOnly=true}
 assert(not Shape.qualified(f429,f425,detached,{field=8},true,true,true,true))
 local wrong={worldOwned=true,ownerKey=owner,sourceKey='wrong',band=f429.band,
  cell0=f429.cell0,cell1=f429.cell1,cell2=f429.cell2}
 assert(not Shape.qualified(wrong,f425,front,{field=8},true,true,true,true))
 local stale={worldOwned=true,ownerKey=owner,sourceKey=source,band=f429.band,
  cell0={f429.cell0[1]+1,f429.cell0[2],f429.cell0[3],f429.cell0[4]},
  cell1=f429.cell1,cell2=f429.cell2}
 assert(not Shape.qualified(stale,f425,front,{field=8},true,true,true,true))
 local badFront={front=true,mode=4,key=owner}
 assert(not Shape.qualified(f429,f425,badFront,{field=8},true,true,true,true))
 n=n+1
end
local code=assert(io.open(root..'/lib/voxel_atmos/CinematicAtmos.lua')):read('*a')
local function has(v)assert(code:find(v,1,true),'missing '..v)end
has('CinematicAtmos._S437NaturalAnvilTrial=false')
has('uniform float frontS437NaturalAnvil;')
has('float wxS437OneCell(vec3 p,vec4 c)')
has('if (frontS437NaturalAnvil>.5) return wxS437OneCell(p,c);')
has('float capTop=.972-.112*capDist*capDist+capRipple+')
has('float capBase=.648+.091*capDist*capDist+')
has('float anvil=ice*edge*max(.20,fibrous);')
has('float rho=(5.0*wxS429OneCell') -- same S431 Beer volume, NOT new pass
has('s437Enabled=s431Enabled and s427Enabled and')
has('Shape437.qualified(f429,f425,r,owner,valid>0,')
has("V.safeCall(sh.send,sh,'frontS437NaturalAnvil',s437Enabled and 1 or 0)")
local m=assert(io.open(root..'/manifest.json')):read('*a')
assert(m:find('"version": "8.5.7%-dev%.312"'))
print('S437_NATURAL_CROWN_SOURCE_PASS',n,'source-qualified seeds, Field8/owner/stale/reversion and one physical ray')
