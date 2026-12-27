-- Paired A/B lighting textures must be all or nothing; no per-frame churn.
local uploads,reads,releases={}, {}, {}
love={image={newImageData=function(w,h,fmt,raw) assert(fmt=='rgba16f' and #raw==w*h*8);return {} end},
 graphics={newVolumeImage=function(images) local id=#uploads+1;local tex={id=id};
  function tex:release() releases[self.id]=true end
  function tex:setFilter(a,b) assert(a=='linear' and b=='linear') end
  uploads[id]=tex;return tex end}}
local data=string.rep('\0',128*96*32*8)
local missing=false
local V={mod={read=function(_,p)
 reads[p]=(reads[p] or 0)+1
 if missing and p:find('frame_168') then error('intentional missing frame') end
 return data
end}}
local M=assert(loadfile(assert(os.getenv('WX_S322_MODULE'))))(V)
local a,b=M.getPair(8,144,144,'s329');assert(a and b==a)
local c,d=M.getPair(8,144,168,'s329');assert(c==a and d and d~=a)
assert(#uploads==2 and M.stats().resident==2)
M.releaseAll();assert(releases[1] and releases[2]);assert(M.stats().resident==0)
missing=true
local x,y=M.getPair(8,144,168,'s329');assert(not x and not y,'one-sided binding')
local count=reads['assets/front_s322_light_private/s329/field_8/frame_168.rgba16f']
for k=1,36 do assert(not M.getPair(8,144,168,'s329')) end
assert(reads['assets/front_s322_light_private/s329/field_8/frame_168.rgba16f']==count,
 'missing source disk thrash after negative caching')
assert(M.stats().failed==1,'negative cache not held')
M.releaseAll();missing=false
assert(M.getPair(8,144,168,'s329'))
assert(M.releaseAll()>=1)
print('S336_TRANSACTIONAL_A_B_LIGHT_PASS uploads='..#uploads..' failures='..count)
