-- R18/R20: normalize the inherited phase by angular mean, not side value.
-- HG is 4*pi times the physical phase function. Its sphere mean is one.
-- Isotropic mixture conserves that mean; diffuse closure is unchanged.
-- Still a relative game radiance convention, not calibrated SI radiometry.
local M={}
function M.compile(s,mode,opt,light,strata)
 if mode~=15 and mode~=16 then return nil end
 if mode==16 then s=strata.apply(s);if not s then return nil end end
 s=light.compile(s,12,opt);if not s then return nil end
 local a='float phase598=clamp(.28+.72*hg598/max(side598,.01),.24,2.4);'
 local i,j=s:find(a,1,true)
 if not i or s:find(a,j+1,true) then return nil end
 return s:sub(1,i-1)..'float phase598=.28+.72*hg598;'..s:sub(j+1)
end
return M
