-- S644: sparse residual material during ambient cloud evaporation.
-- No new density where rho=0, no camera dependence, no new cloud identity.
-- At fixed source and birth conditions, final extinction is monotonically
-- nonincreasing and bounded by the existing owner's chronological envelope.
-- This is an entrainment-inspired local optical proxy, NOT fluid advection.
local M={_S644AmbientRemnantTrial=false}
local sin,cos,min,max=math.sin,math.cos,math.min,math.max
local function clamp(x)return max(0,min(1,x))end
local function smooth(x)x=clamp(x);return x*x*(3-2*x)end
function M.profile(morph,gap)
 if not morph then return clamp(gap or .5) end
 -- Diffuse stable/ice clouds retain subtler variation than rough convective clouds.
 return clamp(.16+.42*(morph.rough or .5)+.30*(1-(morph.humidity or .6)))
end
function M.survival(rho,x,y,z,t,phase,rough)
 rho=clamp(rho);t=clamp(t);rough=clamp(rough)
 local u=x*cos(phase)+z*sin(phase);local v=-x*sin(phase)+z*cos(phase)
 local n=clamp(.5+.31*sin(5.7*u+9.3*y+6.1*v+phase)*sin(7.2*u-6.4*y+4.6*v-.61*phase)+.19*sin(13.2*u+9.8*y-8.5*v+.41*phase))
 local resistance=clamp(.56*rho+.44*n)
 local core=1-smooth((t-(.06+.32*resistance))/(.49+.34*resistance-(.06+.32*resistance)))
 local ridge=sin(4.3*u+17.6*v+12.1*y+phase+1.7*sin(5.1*u-3.2*y+6.4*v))
 local thread=smooth((ridge-.25)/.60)*smooth((n-.24)/.55)
 local remnant=1-smooth((t-(.34+.10*resistance))/(.91+.09*resistance-(.34+.10*resistance)))
 local w=(.15+.40*rough)*thread
 -- Terminal limit matches the existing scalar fade, so renderer admission
 -- thresholds cannot remove an unexpectedly opaque residual cloud.
 return min(1-t,(1-w)*core+w*remnant)
end
local anchor='      if (s417AmbientDissipation.w>0.5) {'
local body=[=[      if (s417AmbientDissipation.w>1.5) {
        float t644=clamp(s417AmbientDissipation.x,0.0,1.0);
        float ph644=s417AmbientDissipation.z;
        float rough644=clamp(s417AmbientDissipation.y,0.0,1.0);
        float u644=sourceUv.x*cos(ph644)+sourceUv.z*sin(ph644);
        float v644=-sourceUv.x*sin(ph644)+sourceUv.z*cos(ph644);
        float y644=sourceUv.y;
        float n644=clamp(.5+.31*sin(5.7*u644+9.3*y644+6.1*v644+ph644)*sin(7.2*u644-6.4*y644+4.6*v644-.61*ph644)+.19*sin(13.2*u644+9.8*y644-8.5*v644+.41*ph644),0.0,1.0);
        float r644=clamp(.56*clamp(genuine,0.0,1.0)+.44*n644,0.0,1.0);
        float core644=1.0-smoothstep(.06+.32*r644,.49+.34*r644,t644);
        float ridge644=sin(4.3*u644+17.6*v644+12.1*y644+ph644+1.7*sin(5.1*u644-3.2*y644+6.4*v644));
        float thread644=smoothstep(.25,.85,ridge644)*smoothstep(.24,.79,n644);
        float rem644=1.0-smoothstep(.34+.10*r644,.91+.09*r644,t644);
        float s644=min(1.0-t644,mix(core644,rem644,(.15+.40*rough644)*thread644));
        // The owner supplies the chronological envelope. Only replace that
        // factor, preserving its world-distance and growth contributions.
        genuine*=s644/max(.00001,1.0-t644);
      } else if (s417AmbientDissipation.w>0.5) {]=]
function M.compile(src)
 if type(src)~='string' or src:find('s644=min',1,true) then return nil end
 local i,j=src:find(anchor,1,true);if not i or src:find(anchor,j+1,true) then return nil end
 return src:sub(1,i-1)..body..src:sub(j+1)
end
return M
