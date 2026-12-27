-- S636: WMO Ns lower-surface trial. A bounded conservative remap of the
-- same existing S604 two-stratum scalar field, not a separate pannus owner.
-- https://cloudatlas.wmo.int/en/explanatory-remarks-nimbostratus.html
-- WMO describes an indefinite base and often ragged pannus beneath it.
-- These artistic model coefficients are not measured physical turbulence.
local M={}
local function once(s,a,b)
 local i,j=s:find(a,1,true)
 if not i or s:find(a,j+1,true) then return nil end
 return s:sub(1,i-1)..b..s:sub(j+1)
end
function M.compile(s,mode)
 if type(s)~='string' or (mode~=33 and mode~=34 and mode~=35) then return nil end
 if not s:find('float jac604=',1,true) or not s:find('float sigma598=.16*max(0.0,volumeOpacity);',1,true) then return nil end
 s=once(s,'      float s599Base=.025+.095*sheetMeso;',[[      // All fields use the same moving front-local coordinates and seed.
      // Add one correlated smaller scale to shape the lower transition.
      float relief636=wxNoise2(local604*4.3+vec2(23.61+ph*.019,-19.43-ph*.023));
      float lower636=.62*relief636+.38*mid604;
      float c636=.78*(2.0*lower636-1.0);
      float q636=clamp(s599LayerY,0.0,1.0);
      float t636=1.0-q636;
      s599LayerY=q636+c636*q636*t636*t636*t636;
      // Derivative of composed map >= .22 times the existing positive
      // Jacobian. Exact pre-clamp column mass by change of variables.
      jac604*=1.0+c636*t636*t636*(1.0-4.0*q636);
      float s599Base=.018+.132*lower636;]])
 if not s then return nil end
 return once(s,'      float s599LowerFull=s599Base+.18+.08*frontBreak;',
  '      float s599LowerFull=s599Base+.105+.065*frontBreak+.040*relief636;')
end
return M
