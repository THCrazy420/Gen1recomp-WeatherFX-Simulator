-- Integrate smooth stretches of diffuse illumination at their absorption-weighted
-- center. All extinction, directional and discharge terms retain their own bins.
local M={}

local function replace(source,old,new)
  local first,last=source:find(old,1,true)
  assert(first and not source:find(old,last+1,true),'unexpected diffuse integration shader layout')
  return source:sub(1,first-1)..new..source:sub(last+1)
end

function M.apply(source)
  -- The tower shader extends the material box above the original texture.
  local height=source:find('uniform float parentFraction549;',1,true) and
    'halfSize.z*parentFraction549' or 'halfSize.z'
  local state=[[
    float pendingWeight554=0., pendingT554=0., pendingWater554=0.;
    int pendingIndex554=-2;
    // Length in voxels of the underlying 144 x 144 x 80 density material.
    float voxelsPerUnit554=length(d*vec3(72./halfSize.x,72./halfSize.y,40./(HEIGHT)));
]]
  state=state:gsub('HEIGHT',height)
  source=replace(source,'float T=1.;vec3 L=vec3(0.);','float T=1.;vec3 L=vec3(0.);\n'..state)
  source=replace(source,'vec3 radiance=skyDiffuse553(p);','vec3 radiance=vec3(0.);')
  -- One physical sky probe loop, including the final unpaired sample.
  source=replace(source,'for(int i=0;i<N;i++) {',[[
    for(int i=0;i<=N;i++) {
        float sampleT554=pendingT554;
        float sampleWeight554=0.;
        vec3 direct721=vec3(0.);
        bool ending721=i>=N || T<.012;
        if(ending721) {
            sampleWeight554=pendingWeight554;
        } else {]])
  local integrate=[[
            float weight554=T*a*(1.-haze*.57);
            float nextWeight554=weight554;
            if(pendingWeight554>0.) {
                sampleWeight554=pendingWeight554;
                float lowerWater554=min(pendingWater554,w);
                float span554=t-pendingT554;
                if(i==pendingIndex554+1 && span554*voxelsPerUnit554<=2.5 &&
                   lowerWater554>.018 && abs(w-pendingWater554)<.025+.45*lowerWater554) {
                    // Linear diffuse variation integrates exactly about this
                    // centroid. Keep separate samples across a broken water band.
                    float sumWeight554=pendingWeight554+weight554;
                    float center554=pendingT554+span554*(weight554/sumWeight554);
                    if(rho(o+d*center554)>=.5*lowerWater554) {
                        sampleT554=center554;
                        sampleWeight554=sumWeight554;
                        nextWeight554=0.;
                    }
                }
            }
            pendingWeight554=nextWeight554;
            pendingT554=t;
            pendingWater554=w;
            pendingIndex554=i;
            direct721=T*a*radiance;T*=1.-a;]]
  source=replace(source,'L+=T*a*radiance;T*=1.-a;',integrate)
  return replace(source,[[            if(T<.012) break;
        }
    }]],[[        }
        }
        if(sampleWeight554>0.) L+=sampleWeight554*skyDiffuse553(o+d*sampleT554);
        if(ending721) break;
        L+=direct721;
    }]])
end

return M
