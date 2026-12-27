-- S608: world-owned visual support and selective material erosion. PRIVATE OFF.
-- No rain-rate, lightning, atmospheric seed, source identity or camera state changes.
local M={_S608FrontErosionTrial=false,_S608AmbientErosionTrial=false}
local min,max,abs,sin=math.min,math.max,math.abs,math.sin
local function clamp(x)return max(0,min(1,tonumber(x) or 0))end
local function smooth(x)x=clamp(x);return x*x*(3-2*x)end
function M.part(u)return 1-smooth((clamp(u)-.72)/.28)end
-- Keep mature cloud support while the precipitation ellipse recedes. The
-- physical rx/rz, influence and particle paths still use the original radius.
function M.frontVisual(c,p)
 local u=clamp(p.lifeU);local radius=tonumber(p.lifeRadius) or 1
 local v={rx=p.rx,rz=p.rz,bankX=p.bankX,bankZ=p.bankZ,cross=p.cloudFootprintCross,along=p.cloudFootprintAlong,part=M.part(u)}
 if u>.72 then
  v.rx=max(p.rx,tonumber(c.rx) or p.rx);v.rz=max(p.rz,tonumber(c.rz) or p.rz)
  if not p.systemRegime then v.bankX=p.x+p.vx*v.rx;v.bankZ=p.z+p.vz*v.rx end
  if v.cross then v.cross=v.cross/max(.001,radius) end
  if v.along then v.along=v.along/max(.001,radius) end
 end
 return v
end
-- Earlier, longer, owner-specific dissolving interval; no change to seed,
-- birth, expiry, wind or registry. At expiry the optical contribution is zero.
function M.ambientErosion(o,age)
 local duration=min(max(1,o.life-o.grow),max(1,o.dissolve)*(1.25+.35*clamp(o.humidity)))
 return smooth((age-(o.life-duration))/duration)
end
-- Reference for the GPU's material-space erosion: susceptibility is larger
-- in weak tissue and spatially different pockets. Every voxel vanishes
-- continuously, but at a different age. This is an entrainment proxy, not CFD.
function M.survival(rho,x,y,z,t,phase,gap)
 t=clamp(t);rho=clamp(rho);gap=clamp(gap)
 local a=sin(x*13.1+y*7.3+z*11.7+phase)*sin(x*-6.9+y*15.3+z*8.1-phase*.63)
 local b=sin(x*23.7-y*9.1+z*17.4+phase*.47)
 local n=clamp(.5+.29*a+.21*b)
 local vulnerability=clamp((.46+.16*gap)*n+(.54-.16*gap)*(1-rho))
 local start=.08+.45*(1-vulnerability)
 local finish=.63+.37*(1-vulnerability)
 return 1-smooth((t-start)/max(.001,finish-start))
end
-- Adapt an exact guarded ordinary ambient shader. Preserve all old programs.
function M.compile(src)
 if type(src)~="string" or src:find("s417AmbientDissipation.w>0.5",1,true) then return nil end
 local anchor=[=[      if (s417AmbientDissipation.x>0.0001) {
        float n=sin(dot(sourceUv,vec3(15.1,9.3,12.7))+s417AmbientDissipation.z)*]=]
 local replacement=[=[      if (s417AmbientDissipation.w>0.5) {
        float t=clamp(s417AmbientDissipation.x,0.0,1.0);
        float a=sin(dot(sourceUv,vec3(13.1,7.3,11.7))+s417AmbientDissipation.z)*
                sin(dot(sourceUv,vec3(-6.9,15.3,8.1))-s417AmbientDissipation.z*.63);
        float b=sin(dot(sourceUv,vec3(23.7,-9.1,17.4))+s417AmbientDissipation.z*.47);
        float n=clamp(.5+.29*a+.21*b,0.0,1.0);
        float g=clamp(s417AmbientDissipation.y,0.0,1.0);
        float v=clamp((.46+.16*g)*n+(.54-.16*g)*(1.0-clamp(genuine,0.0,1.0)),0.0,1.0);
        float survival=1.0-smoothstep(.08+.45*(1.0-v),.63+.37*(1.0-v),t);
        // Cancel only the chronological fade that the owner already supplied;
        // retain its separate formation and physical distance weights.
        genuine*=survival/max(.00001,1.0-t);
      } else if (s417AmbientDissipation.x>0.0001) {
        float n=sin(dot(sourceUv,vec3(15.1,9.3,12.7))+s417AmbientDissipation.z)*]=]
 local i,j=src:find(anchor,1,true);if not i or src:find(anchor,j+1,true) then return nil end
 return src:sub(1,i-1)..replacement..src:sub(j+1)
end
return M
