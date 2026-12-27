-- S637: redistribute a bounded fraction of the original lower condensate
-- into ragged, patch-correlated pockets inside the existing world-height
-- interval. WMO pannus inspiration, not independent pannus lifecycle.
-- No added condensate, enlarged support, separate cloud or lighting boost.
local M={}
local function once(s,a,b)
 local i,j=s:find(a,1,true)
 if not i or s:find(a,j+1,true) then return nil end
 return s:sub(1,i-1)..b..s:sub(j+1)
end
function M.compile(s,mode)
 if type(s)~='string' or (mode~=33 and mode~=34 and mode~=35) then return nil end
 if not s:find('float relief636=',1,true) then return nil end
 -- S636 lower-base displacement and remap partially cancelled each other.
 -- Align the direction of the two effects rather than adding more noise.
 s=once(s,'float c636=.78*(2.0*lower636-1.0);','float c636=-.78*(2.0*lower636-1.0);')
 if not s then return nil end
 return once(s,'      baseDensity=plan*internal*familyDepth*s599Profile*jac604;',[[      float pocket637=smoothstep(.40,.78,.60*relief636+.40*broad604);
      float base637=.004+.022*(1.0-mid604);
      float full637=base637+.055+.025*relief636;
      float fade637=.120+.040*mid604;
      float top637=.220+.090*broad604;
      float kernel637=smoothstep(base637,full637,s599LayerY)*
          (1.0-smoothstep(fade637,top637,s599LayerY));
      float mass637=.5*(top637+fade637-full637-base637);
      float share637=(1.0-s599UpperShare)*.68*pocket637;
      s599Profile=s599Budget*((1.0-s599UpperShare-share637)*s599Low/max(.01,s599LowMass)
        +s599UpperShare*s599High/max(.01,s599HighMass)+share637*kernel637/max(.01,mass637));
      baseDensity=plan*internal*familyDepth*s599Profile*jac604;]])
end
return M
