-- SourceLightingS322 independent ROM-free GL/Lua contract checks.
local formats={}
local released={}
local uploads=0
love={
 image={newImageData=function(w,h,fmt,raw)
   assert(fmt=='rgba16f')
   assert(#raw==w*h*8)
   formats[fmt]=true
   return {w=w,h=h,data=raw}
 end},
 graphics={newVolumeImage=function(images,opts)
   uploads=uploads+1
   local tex={images=images,id=uploads,format='rgba16f'}
   function tex:release()released[self.id]=true end
   function tex:setFilter(a,b) assert(a=='linear' and b=='linear') end
   return tex
 end}
}
local good=string.rep(string.char(0),64*48*24*8)
local high=string.rep(string.char(0),128*96*32*8)
local read_calls=0
local invalid=false
local V={mod={read=function(self,path)
  read_calls=read_calls+1
  if invalid then return 'bad' end
  if path:find('/s316/') or path:find('/s326/') then return high end
  if path:find('/s318/') or path:find('/original/') then return good end
  error('unexpected path '..path)
end}}
local path=assert(os.getenv('WX_S322_MODULE'))
local fn=assert(loadfile(path))
local M=fn(V)
local a=M.get(8,48,'original')
assert(a and M.get(8,48,'original')==a and read_calls==1, 'LRU miss or stale read')
local b=M.get(8,72,'original')
local c=M.get(8,96,'original')
local d=M.get(8,120,'original')
assert(M.stats().resident==4 and M.stats().bytes==4*#good)
local e=M.get(8,144,'original')
assert(e and M.stats().resident==4 and released[a.id], 'LRU does not release oldest GPU resource')
assert(M.get(8,48,'s316') and formats.rgba16f, 'expanded bank upload failed')
assert(M.stats().bytes<=4*#high, 'GPU budget exceeded')
assert(M.get(8,48,'s326'),'new root-loft profile upload failed')
assert(M.stats().resident<=4 and M.stats().bytes<=4*#high,'S326 LRU overflow')
invalid=true
assert(M.get(8,192,'s318')==nil and M.stats().errors==1,'malformed asset did not fail closed')
assert(M.get(8,192,'no-profile')==nil,'bad profile passed')
local n=M.releaseAll()
assert(n==4 and M.stats().resident==0 and M.stats().bytes==0, 'resource leak')
invalid=false
assert(M.get(8,48,'original'), 'released cache did not rehydrate')
assert(M.stats().resident==1,'rehydration bad')
assert(M.releaseAll()==1)
print('S322_SOURCE_GPU_CACHE_TEST_PASS loads='..M.loads..' errors='..M.errors..' gpuUploads='..uploads)
