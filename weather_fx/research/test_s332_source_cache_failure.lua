-- S331 fail-closed source and light caches. No graphics hardware is needed.
local root=assert(os.getenv('WEATHER_FX_SOURCE_ROOT'))
local srcBytes=string.rep('*',256*192*32*2)
local lgtBytes=string.rep('*',128*96*32*8)
local reads,uploads,releases=0,0,0
local missing={}
local V={mod={read=function(self,path)
  reads=reads+1
  if missing[path] then error('private frame deliberately absent') end
  if path:find('front_s322_light_private') then return lgtBytes end
  if path:find('front_cb_s329_private') then return srcBytes end
  error('unexpected test file '..path)
 end}}
love={image={newImageData=function(w,h,format,raw)
 assert(format=='rgba16f' and #raw==w*h*8)
 return {}
end},graphics={newVolumeImage=function(images,opts)
 uploads=uploads+1
 local tex={}
 function tex:release() releases=releases+1 end
 function tex:setFilter(a,b) assert(a=='linear' and b=='linear') end
 return tex
end}}
local function fakeCatalog()return {unpackVolume=function(raw,x,y,z)
 assert(x==256 and y==192 and z==32 and #raw==#srcBytes)
 uploads=uploads+1
 return {release=function(self) releases=releases+1 end}
end}end
local src=assert(loadfile(root..'/lib/SourceConditioningS329.lua'))(V)
local sun=assert(loadfile(root..'/lib/SourceLightingS322.lua'))(V)
local cat=fakeCatalog()
local x=src.get(cat,8,144)
local l=sun.get(8,144,'s329')
assert(x and l and src.residentStats().resident==1 and sun.stats().resident==1)
assert(src.get(cat,8,144)==x and sun.get(8,144,'s329')==l,'cached textures should remain reused')
local afterRead=reads
assert(afterRead==2 and uploads==2,'initial uploads must be exactly one each')
local noSrc='assets/front_cb_s329_private/field_8/frame_192.r16f'
local noSun='assets/front_s322_light_private/s329/field_8/frame_192.rgba16f'
missing[noSrc]=true;missing[noSun]=true
assert(not src.get(cat,8,192) and not sun.get(8,192,'s329'))
assert(src.errors==1 and sun.stats().errors==1)
local failedReads=reads
for i=1,55 do assert(not src.get(cat,8,192) and not sun.get(8,192,'s329')) end
assert(reads==failedReads,'previously rejected source must NOT be re-read every render frame')
assert(sun.stats().failed==1,'record negative light cache entry')
assert(src.releaseAll()==1 and sun.releaseAll()==1)
assert(src.residentStats().resident==0 and sun.stats().resident==0 and releases==2)
missing[noSrc]=nil;missing[noSun]=nil
assert(src.get(cat,8,192) and sun.get(8,192,'s329'),'retry after explicit cache reset must work')
assert(src.releaseAll()==1 and sun.releaseAll()==1 and releases==4)
print('S332_BOTH_GPU_CACHE_FAIL_CLOSED_AND_RELEASE_PASS reads='..reads..' uploads='..uploads..' released='..releases)
