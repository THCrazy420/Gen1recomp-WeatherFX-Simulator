-- R15: connected world-owned ordinary rain-shield condensate.
-- Preserve horizontal support and rain owner; reorganize vertical density
-- into overlapping, locally varying strata. No new cloud, opacity floor or
-- screen-space mask. Only used in the verified software receiver derivative.
local M={}
local marker='    float baseDensity=plan*vertical*internal*familyDepth;'
function M.apply(s)
 if type(s)~='string' or s:find('s599LayerY',1,true) then return nil end
 local i,j=s:find(marker,1,true)
 if not i or s:find(marker,j+1,true) then return nil end
 return s:sub(1,j)..[[
    if (frontN>0.5 && frontConvective<=.01 && frontS88Core.w<.5) {
      // Two continuous, overlapping moisture strata on the actual authored
      // world-height interval. Existing persistent planform fields set each
      // local base, summit, thickness and partition. No repeated sine bands.
      float s599LayerY=(wp.y-frontShieldBase)/max(1.0,frontShieldTop-frontShieldBase);
      float s599Base=.025+.095*sheetMeso;
      float s599LowerFull=s599Base+.18+.08*frontBreak;
      float s599LowerFade=.39+.13*sheetDetail;
      float s599LowerTop=.70+.13*frontLobe;
      float s599UpperBase=.22+.12*macroField;
      float s599UpperFull=.40+.10*sheetMeso;
      float s599UpperFade=.69+.13*frontBreak;
      float s599UpperTop=.90+.09*frontLobe;
      // Both kernels have disjoint rise and fall transitions. Their exact
      // unit-height integrals equal half rise + plateau + half fall.
      float s599Low=smoothstep(s599Base,s599LowerFull,s599LayerY)*
          (1.0-smoothstep(s599LowerFade,s599LowerTop,s599LayerY));
      float s599High=smoothstep(s599UpperBase,s599UpperFull,s599LayerY)*
          (1.0-smoothstep(s599UpperFade,s599UpperTop,s599LayerY));
      float s599LowMass=.5*(s599LowerTop+s599LowerFade-s599LowerFull-s599Base);
      float s599HighMass=.5*(s599UpperTop+s599UpperFade-s599UpperFull-s599UpperBase);
      // Approximate legacy column budget, using its actual main envelope.
      // Not exact parity: old ragged base, clipping and downstream nonlinear
      // density terms are deliberately measured rather than assumed equal.
      float s599Budget=clamp((min(.30,top)-max(-.44,bot))/.74,0.0,1.0);
      float s599UpperShare=.54+.18*sheetMeso;
      float s599Profile=s599Budget*((1.0-s599UpperShare)*s599Low/max(.01,s599LowMass)
         +s599UpperShare*s599High/max(.01,s599HighMass));
      baseDensity=plan*internal*familyDepth*s599Profile;
    }
]]..s:sub(j+1)
end
function M.compile(s,mode,opt)
 if mode~=14 then return nil end
 s=M.apply(s);if not s then return nil end
 return opt.compile(s,10)
end
return M
