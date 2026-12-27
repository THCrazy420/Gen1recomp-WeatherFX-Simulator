-- CPU-deterministic cache, negative read, pair and source bank cleanup.
local uploadCount,releaseCount={},{}
local reads,missing={},false
love={image={newImageData=function(w,h,fmt,bytes)
 assert(fmt=='r16f' and #bytes==w*h*2)
 return {}
 end},graphics={newVolumeImage=function(slices)
  local id=#uploadCount+1
  local t={id=id}
  uploadCount[id]=true
  function t:release() releaseCount[self.id]=true end
  function t:setFilter(a,b)assert(a=='linear' and b=='linear')end
  return t
 end}}
local data=string.rep('\0',128*96*32*2)
local original=string.rep('\0',64*48*24*2)
local V={mod={read=function(_,p)
 reads[p]=(reads[p] or 0)+1
 if missing and p:find('frame_168') then error('deliberate missing frame') end
 if p:find('/s329/') then return data end
 if p:find('/original/') then return original end
 error('unsupported profile')
end}}
local m=assert(loadfile(assert(os.getenv('WX_S337_MODULE'))))(V)
assert(m.stats().resident==0)
local a,b=m.getPair(8,144,168,'s329')
assert(a and b and a~=b)
assert(m.stats().resident==2 and m.stats().bytes==2*#data)
assert(m.getPair(8,144,168,'s329')==a)
assert(#uploadCount==2)
local c=m.get(8,48,'s329')
local d=m.get(8,72,'s329')
assert(c and d and m.stats().resident==4)
local e=m.get(8,96,'s329')
assert(e and m.stats().resident==4 and releaseCount[a.id])
assert(m.get(8,144,'s329')~=a,'evicted frame must reload')
m.releaseAll()
assert(m.stats().resident==0 and m.stats().bytes==0)
missing=true
local x,y=m.getPair(8,144,168,'s329')
assert(not x and not y,'must not bind half-lighted source')
local key='assets/front_s337_zenith_private/s329/field_8/frame_168.r16f'
local count=reads[key]
for i=1,50 do assert(not m.getPair(8,144,168,'s329'))end
assert(reads[key]==count,'failed source retried every frame')
assert(m.stats().failed==1)
m.releaseAll();missing=false
assert(m.getPair(8,144,168,'s329'))
assert(m.get(3,12,'original'))
local st=m.stats()
assert(st.resident==3 and st.bytes==2*#data+#original)
assert(m.releaseAll()==3 and m.stats().bytes==0)
print('S337_REAL_3D_SOURCE_CACHE_TEST_PASS uploads='..#uploadCount..' errors='..m.stats().errors)
