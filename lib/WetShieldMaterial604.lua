-- R15: conservative column transport on the actual connected Ns material.
-- Two independent persistent owner-space fields move lower and upper strata
-- differently. Positive Jacobian makes the normalized height map monotone.
-- The pre-clamp column integral is invariant by change of variables; the
-- renderer's final clamp/other contributions and finite samples are NOT.
-- No opacity gain, new weather owner, footprint or camera-dependent sculpt.
local M={}
local function replace(s,a,b)
 local i,j=s:find(a,1,true)
 if not i or s:find(a,j+1,true) then return nil end
 return s:sub(1,i-1)..b..s:sub(j+1)
end
function M.compile(s,mode,opt,phase,light,strata,proxy,depth,incident)
 if mode~=27 and mode~=28 and mode~=29 then return nil end
 s=incident.compile(s,mode==27 and 23 or (mode==28 and 24 or 26),opt,phase,light,strata,proxy,depth)
 if not s then return nil end
 -- Normalize horizontal morphology to the physical layer thickness, not
 -- the extinction coefficient or edition-specific legacy noise feature scale.
 -- Relief rides the same front-local frame and immutable owner phase as
 -- the authored shield. Do not use view coordinates, frame or screen UV.
 s=replace(s,'      float s599LayerY=(wp.y-frontShieldBase)/max(1.0,frontShieldTop-frontShieldBase);',[[      float depth604=max(1.0,frontShieldTop-frontShieldBase);
      float y604=(wp.y-frontShieldBase)/depth604;
      float h604=clamp(y604,0.0,1.0);
      vec2 local604=vec2(dot(frontRel,frontCross),dot(frontRel,frontDir))/depth604;
      // The broad field translates condensate vertically within the layer;
      // the independent shorter field compresses/expands the middle relative
      // to both ends. Value noise remains continuous in owner space.
      float broad604=wxNoise2(local604*.76+vec2(8.37+ph*.037,-13.21-ph*.051));
      float mid604=wxNoise2(local604*2.08+vec2(-6.91-ph*.029,4.83+ph*.043));
      float a604=.52*(2.0*broad604-1.0);
      float b604=.34*(2.0*mid604-1.0);
      float s599LayerY=h604+a604*h604*(1.0-h604)+b604*h604*(1.0-h604)*(1.0-2.0*h604);
      float jac604=1.0+a604*(1.0-2.0*h604)+b604*(1.0-6.0*h604+6.0*h604*h604);
      // Outside support the legacy kernels are zero at both endpoints.
      // Min Jacobian >= .14 analytically; no mass floor or brightness knob.
]])
 if not s then return nil end
 return replace(s,'      baseDensity=plan*internal*familyDepth*s599Profile;',[[      baseDensity=plan*internal*familyDepth*s599Profile*jac604;
]])
end
return M
