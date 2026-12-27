local base=(os.getenv('WEATHER_FX_SOURCE_ROOT') or '.')..'/lib/'
local function loadmodule(name) return assert(loadfile(base..name..'.lua'))({}) end
local old=loadmodule('FarStormBounds274')
local new=loadmodule('FarStormBounds320')
local vp={1,0,0,0, 0,1,0,0, 0,0,1,0, 0,0,0,1}
local eye={0,0,-2}
local function equal(a,b)
 for i=1,4 do for j=1,3 do assert(math.abs(a[i][j]-b[i][j])<1e-13,'VP ray parity failed') end end
end
local a=old.rays(vp,eye)
local b=new.rays(vp,eye);equal(a,b)
for i=1,20 do equal(old.rays(vp,eye),new.rays(vp,eye)) end
local c=new.status();assert(c.rayCacheHits>=20 and c.rayCacheMisses==1,'cache hit/miss')
vp[4]=vp[4]+.1;equal(old.rays(vp,eye),new.rays(vp,eye))
eye[1]=eye[1]+.4;equal(old.rays(vp,eye),new.rays(vp,eye))
local d=new.status();assert(d.rayCacheMisses==3,'matrix or eye mutation should invalidate cache')
assert(new.shaderSource()==old.shaderSource(),'glsl optics must remain byte identical')
print('S320 native-GPU-independent Lua parity PASS rayHits='..d.rayCacheHits..' misses='..d.rayCacheMisses)
local sizes={SourceConditioningS316=256*192*32*2,SourceConditioningS326=256*192*32*2,SourceConditioningS318=128*96*24*2}
for name,sz in pairs(sizes) do
 local mod={read=function(self,path) return string.rep('!',sz) end}
 local V={mod=mod}
 local M=assert(loadfile(base..name..'.lua'))(V)
 local releases=0
 local cat={unpackVolume=function(raw,x,y,z)
  assert(#raw==sz);return {release=function(self) releases=releases+1 end}
 end}
 local field=(name=='SourceConditioningS316' or name=='SourceConditioningS326') and 8 or 6
 for _,frame in ipairs({60,90,120,150,180,210}) do
  assert(M.get(cat,field,frame),'atlas bind failed')
  assert(M.residentStats().resident<=M.maxResident,'bank leak')
 end
 assert(M.maxResident==4 and M.residentStats().resident==4)
 assert(releases==2,'LRU unload did not release old texture')
 local last=M.releaseAll()
 assert(last==4 and M.residentStats().resident==0 and releases==6,'releaseAll incomplete')
 assert(M.get(cat,field,240),'re-load after invalidation failed')
 assert(M.releaseAll()==1 and releases==7)
 print(name..' LRU release/rebind PASS')
end
