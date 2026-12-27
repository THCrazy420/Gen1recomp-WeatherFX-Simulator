-- Full S415 low/mid layers only. Preserve the 128 x 96 x 24 logical
-- coordinate system and both original phases. A texel outside the
-- retained grid is dry, as is the adjacent linear-filter guard texel.
local M={}
local W,H,D=128,96,24
local bytes=W*H*2
local zero=string.rep('\0',bytes)
local function drySides(s)
  for start=1,bytes,W*2 do
    -- Check both the two discarded columns and the two retained guards.
    local a,b,c,d=s:byte(start,start+3)
    local i=start+W*2-4
    local e,f,g,h=s:byte(i,i+3)
    if a+b+c+d+e+f+g+h~=0 then return false end
  end
  return true
end
local function compact(a,b)
  local lo,hi=D+1,0
  local p={a={},b={},bytes=0}
  for phase=1,2 do
    local src,dst=phase==1 and a or b,phase==1 and p.a or p.b
    for i=1,D do
      local s=src[i]
      if type(s)~='string' or #s~=bytes then return end
      if s~=zero then
        if not drySides(s) then return end
        lo,hi=math.min(lo,i),math.max(hi,i)
        local z=love.data.compress('string','lz4',s)
        if type(z)~='string' or #z<=4 then return end
        dst[i]=z
        p.bytes=p.bytes+#z
      end
    end
  end
  if lo>hi then return end
  local first,last=math.max(1,lo-1),math.min(D,hi+1)
  local count=last-first+1
  if count==4 or count==8 or count==16 then
    if last<D then last=last+1 else first=first-1 end
    count=count+1
  end
  -- No second GPU copy. Keep the lossless CPU fallback only if the
  -- combined storage still saves at least 64 KiB on the original pair.
  if p.bytes+count*(W-2)*H*4+65536>2*bytes*D then return end
  return {offset=first-1,depth=count,inset699=1},p,lo,hi
end
function M.prepare(e,a,b)
  if not (love and love.data and love.data.compress and love.data.decompress) then return end
  local ok,c,p,lo,hi=pcall(compact,a,b)
  if ok and c then
    e.dims={W,D,H}
    e.firstLayer690,e.lastLayer690=lo,hi
    e.backup699=p
    return c
  end
end
local function restoreAge(p)
  local out={}
  for k=1,D do
    local z=p[k]
    if z then
      local a,b,c,d=z:byte(1,4)
      assert(a+256*(b+256*(c+256*d))==bytes,'invalid cloud layer header')
      local s=love.data.decompress('string','lz4',z)
      assert(type(s)=='string' and #s==bytes,'invalid cloud layer size')
      out[k]=s
    else out[k]=zero end
  end
  return out
end
function M.restore(p)
  return restoreAge(p.a),restoreAge(p.b)
end
return M
