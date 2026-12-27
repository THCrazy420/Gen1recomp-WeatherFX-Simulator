-- S522 private source-invariance checks, designed for original host LuaJIT.
-- This only tests the bounded world-Y inverse map. True renderer/color
-- acceptance requires the original Yellow AND Crystal game screenshots.
local abs,min,max=math.abs,math.min,math.max
local function smoothstep(a,b,x)
 local t=max(0,min(1,(x-a)/(b-a)))
 return t*t*(3-2*t)
end
local function remap(y,cy,hy,low,roof,trial)
 if trial~=1 and trial~=2 then return y end
 if roof<=low+10 then return y end
 local originalFoot=cy-hy*.72
 local memberFoot=max(cy-hy*1.46,min(originalFoot-1.0,low))
 local originalSpan=max(8,cy-originalFoot)
 local memberSpan=max(originalSpan+1.0,cy-memberFoot)
 local ratio=max(.55,min(.94,originalSpan/memberSpan))
 local strength=(trial==1 and .49 or .82)
 ratio=1+(ratio-1)*strength
 local qy=(y-cy)/max(1.0,hy)
 local t=1-smoothstep(-.24,.14,qy)
 return y+(cy+(y-cy)*ratio-y)*t
end
local count=0
local function check(cond,msg)
 assert(cond,msg);count=count+1
end
for _,hy in ipairs({24,30,32,45,76}) do
 for _,cy in ipairs({140,164,185}) do
  for _,low in ipairs({cy-55,cy-46,cy-37,cy-29,cy-12}) do
   for _,trial in ipairs({0,1,2,3}) do
    local last=nil
    for i=0,128 do
     local y=cy-hy*1.46+i*(hy*2.6)/128
     local v=remap(y,cy,hy,low,cy+24,trial)
     check(v==v and v<1e8 and v>-1e8,'finite mapped world-Y')
     if last then check(v>=last-1e-5,'world-Y mapping folded itself') end
     last=v
     if trial==0 or trial==3 then check(v==y,'OFF byte-level identity') end
    end
    check(abs(remap(cy+hy*.5,cy,hy,low,cy+24,trial)-(cy+hy*.5))<1e-5,
      'world-Y upper deck must remain unchanged')
    if trial==1 or trial==2 then
     local foot=min(cy-hy*.72-1,low)
     check(remap(foot,cy,hy,low,cy+24,trial)>=foot,
       'lower supported source must move inward, not outward')
    end
   end
  end
 end
end
print('S522_WORLD_Y_SOURCE_SUPPORT_PASS',count)
