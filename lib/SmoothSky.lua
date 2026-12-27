-- SmoothSky — continuous voxel-sky presentation for Weather FX.
--
-- Voxel hosts intentionally paint the sky as a handful of flat 8-bit palette
-- bands with checkerboard dithering. That look is faithful to the source art,
-- but Weather FX's celestial/atmospheric system is aiming for a clear natural
-- sky. This module keeps the host/Weather-FX colours and horizon placement but
-- interpolates continuously between them on the GPU, eliminating the visible
-- horizontal stripes without editing the host mod on disk.
--
-- Fail-closed: if Mesh drawing is unavailable we use a bounded strip fallback;
-- if even that cannot draw, the caller simply keeps the host sky it already
-- painted.

local V = ...
local SmoothSky = {}

local mesh
local meshCount = 0
-- S280: immutable presentation signature of the contents currently uploaded
-- into `mesh`. Only exact, finite inputs permit a reuse; wind, world lighting,
-- weather family or camera inputs do NOT participate in a cached sky image.
local residentSignature
local residentMode,residentFov
local residentDeepWeight=0
local linearVertexScratch,worldVertexScratch={},{}
local meshBuilds,meshUploads,meshReuses=0,0,0

local function finiteSignatureNumber(x)
  return type(x)=="number" and x==x and x>-math.huge and x<math.huge
end

local function skySignatureEquals(w,h,edge,bands,alpha,ctx)
  local s=residentSignature
  if not (mesh and s and s.w==w and s.h==h and s.edge==edge and s.alpha==alpha) then return false end
  local world3d=ctx and ctx.world3d==true or false
  local horizon=ctx and tonumber(ctx.horizonY) or nil
  local fov=ctx and tonumber(ctx.fovY) or nil
  if not (s.world3d==world3d and s.horizon==horizon and s.fov==fov
      and s.s282DeepBlue==(ctx and ctx.s282DeepBlue==true or false)) then return false end
  local n=#bands
  if s.n~=n or not(finiteSignatureNumber(w) and finiteSignatureNumber(h)
      and finiteSignatureNumber(edge) and finiteSignatureNumber(alpha)) then return false end
  if horizon~=nil and not finiteSignatureNumber(horizon) then return false end
  if fov~=nil and not finiteSignatureNumber(fov) then return false end
  for i=1,n do
    local b=bands[i]
    if type(b)~='table' then return false end
    local j=(i-1)*3
    for k=1,3 do
      local v=b[k]
      if v~=nil and not finiteSignatureNumber(v) then return false end
      if s.colors[j+k]~=v then return false end
    end
  end
  return true
end

local function rememberSkySignature(w,h,edge,bands,alpha,ctx)
  local n=#bands
  local horizon=ctx and tonumber(ctx.horizonY) or nil
  local fov=ctx and tonumber(ctx.fovY) or nil
  if not(finiteSignatureNumber(w) and finiteSignatureNumber(h)
      and finiteSignatureNumber(edge) and finiteSignatureNumber(alpha))
      or (horizon~=nil and not finiteSignatureNumber(horizon))
      or (fov~=nil and not finiteSignatureNumber(fov)) then
    residentSignature=nil
    return
  end
  local s=residentSignature or {colors={}}
  for i=1,n do
    local b=bands[i]
    if type(b)~='table' then residentSignature=nil;return end
    local j=(i-1)*3
    for k=1,3 do
      local v=b[k]
      if v~=nil and not finiteSignatureNumber(v) then residentSignature=nil;return end
      s.colors[j+k]=v
    end
  end
  for i=n*3+1,#s.colors do s.colors[i]=nil end
  s.w,s.h,s.edge,s.alpha=w,h,edge,alpha
  s.world3d=ctx and ctx.world3d==true or false
  s.s282DeepBlue=ctx and ctx.s282DeepBlue==true or false
  s.horizon,s.fov,s.n=horizon,fov,n
  residentSignature=s
end

-- Update persistent vertex TABLES in place: the LÖVE Mesh copies their values
-- on creation/setVertices; these tables never escape the Mesh. No change to
-- draw topology or existing GPU shader/lighting is needed.
local function putVertex(out,k,x,y,r,g,b,a)
  local v=out[k]
  if not v then v={};out[k]=v end
  v[1],v[2],v[3],v[4]=x,y,0,0
  v[5],v[6],v[7],v[8]=r,g,b,a
end
local directionalShader
local directionalShaderFailed=false
local _uView={0,1}
local _uRight={1,0}
local _uSun={0,1}
local _uMoon={0,1}
local _uFront={0,0}
local _uScreen={160,144}
local _uSunward={1,1,1}
local _uAnti={.25,.45,.8}
local _uMoonward={.38,.49,.66}
local _uStorm={.30,.34,.40}
SmoothSky._S422RegionalNsVolumeTrial=false -- PRIVATE, source-qualified, OFF by default
SmoothSky._S428RegionalSkyRayParityTrial=false -- PRIVATE, source-owned analytic sky ray, OFF by default
SmoothSky._S430SingleRegionalPresentationTrial=false -- PRIVATE: prior-frame S108 source-lease prevents double Ns sky, OFF
-- S442: independent sky-composition A/B; never changes volumetric clouds.
-- Allowed ONLY in disposable native QA: false | host | gradient-only | regional-ns-off.
SmoothSky._S442SkyIsolationTrial=false
SmoothSky._S442LastNsSuppressed=false
-- S445: OFF-default, read-only submission ledger for every REAL SmoothSky
-- paint attempt. A cumulative drawSerial or cached sky path is not enough to
-- qualify an ablation: a host-sky skip must be distinguished from an old draw.
-- One reused table per frame; no textures, shaders or camera state are changed.
local paint445={attempt=0,mode='never',outcome='never',submitted=false,
  directionalBound=false,drawBefore=0,drawAfter=0,nativePixelProof=false}
local function beginPaint445()
  paint445.attempt=paint445.attempt+1
  paint445.mode=SmoothSky._S442SkyIsolationTrial or 'normal'
  paint445.outcome='pending';paint445.submitted=false
  paint445.directionalBound=false
  paint445.drawBefore=tonumber(SmoothSky._drawSerial) or 0
  paint445.drawAfter=paint445.drawBefore
  return paint445
end
local function endPaint445(p,outcome,drawn,directional)
  p.outcome=outcome;p.submitted=drawn==true
  p.directionalBound=directional==true
  p.drawAfter=tonumber(SmoothSky._drawSerial) or 0
end
local _s422Region={0,0,1,1}
local _s422Material={0,0,225,485}

local function clamp(x,a,b)
  if x<a then return a end
  if x>b then return b end
  return x
end

local function lerp(a,b,t) return a + (b-a)*t end

local function colorAt(bands,t)
  local n=#bands
  if n<=1 then
    local c=bands[1] or {0.35,0.62,0.88}
    return c[1] or 0,c[2] or 0,c[3] or 0
  end
  t=clamp(t,0,1)
  local p=t*(n-1)
  local i=math.floor(p)+1
  if i>=n then
    local c=bands[n]
    return c[1] or 0,c[2] or 0,c[3] or 0
  end
  local f=p-(i-1)
  local a,b=bands[i],bands[i+1]
  return lerp(a[1] or 0,b[1] or 0,f),
         lerp(a[2] or 0,b[2] or 0,f),
         lerp(a[3] or 0,b[3] or 0,f)
end

local WORLD_STRIPS=64
local DEFAULT_WORLD_FOVY=math.rad(65)
-- S282 PRIVATE: the original host-projected Crystal sky should keep a clear
-- dark-blue upper atmosphere without losing its exact world-space horizon.
-- Atmospheric haze is strongest at LOW elevation; use the original host's
-- authored RGB palette but spend more of its dark-blue shades above the haze.
-- Angular (not screen-row) lookup means tilting the camera never moves bands.
local DEEP_DAY_BLUE_ELEVATION=math.rad(13.5)
local function daylightBlueWeight(bands,ctx)
  if not(ctx and ctx.s282DeepBlue==true) then return 0 end
  local c=type(bands)=='table' and bands[1]
  if type(c)~='table' then return 0 end
  local r,g,b=tonumber(c[1]),tonumber(c[2]),tonumber(c[3])
  if not(finiteSignatureNumber(r) and finiteSignatureNumber(g) and finiteSignatureNumber(b)) then return 0 end
  -- Bounded continuous gate: noon blue gets the deeper dome, red/gold dawn,
  -- dark storm decks and night mostly retain their exact S281 tone curve.
  local blue=clamp((b-math.max(r,g*.95)-.08)/.21,0,1)
  local day=clamp((g-.10)/.16,0,1)
  return blue*day
end

local function finite(x)
  return type(x)=="number" and x==x and x>-math.huge and x<math.huge
end

local function normalizeFovY(v)
  v=tonumber(v)
  if not finite(v) then return nil end
  if v>math.pi then v=math.rad(v) end
  if v<=0.05 or v>=3.05 then return nil end
  return math.max(math.rad(15),math.min(math.rad(150),v))
end

-- Convert a canvas row into the authored sky ramp coordinate. In a real 3D
-- view the ramp belongs to the WORLD: t=0 is the zenith and t=1 is the true
-- horizon. The old implementation simply used y/edge, which made the top of
-- the CAMERA the zenith on every frame. Pitching the camera therefore dragged
-- the gradient with it and eventually exposed the host sky underneath.
local function worldRampT(y,h,horizonY,fovY,deepBlueWeight)
  if not (finite(horizonY) and finite(fovY) and fovY>0.05 and fovY<3.05 and h>0) then return nil end
  local focal=(h*0.5)/math.tan(fovY*0.5)
  if not finite(focal) or focal<=0 then return nil end
  local cy=h*0.5
  local ray=math.atan((cy-y)/focal)
  local horizonRay=math.atan((cy-horizonY)/focal)
  local elevation=ray-horizonRay
  -- Below the ground-plane horizon the sky buffer is still painted before
  -- terrain. Hold the final haze colour there so no older host sky can bleed
  -- through gaps; depth-tested world geometry replaces it immediately after.
  local e=clamp(elevation,0,math.pi*0.5)
  local originalT=1-e/(math.pi*0.5)
  if deepBlueWeight and deepBlueWeight>0 then
    local deepT=math.exp(-e/DEEP_DAY_BLUE_ELEVATION)
    return lerp(originalT,deepT,deepBlueWeight)
  end
  return originalT
end

local function buildLinearVerts(w,edge,bands,alpha)
  local out=linearVertexScratch
  local n=#bands
  if n<2 then
    local c=bands[1] or {0.35,0.62,0.88}
    bands={c,c}; n=2
  end
  local k=0
  local function push(x,y,c)
    k=k+1
    putVertex(out,k,x,y,c[1] or 0,c[2] or 0,c[3] or 0,alpha)
  end
  for i=1,n-1 do
    local y0=edge*((i-1)/(n-1))
    local y1=edge*(i/(n-1))
    local c0,c1=bands[i],bands[i+1]
    push(0,y0,c0); push(w,y0,c0); push(w,y1,c1)
    push(0,y0,c0); push(w,y1,c1); push(0,y1,c1)
  end
  for i=k+1,#out do out[i]=nil end
  return out,"screen"
end

local function buildWorldVerts(w,h,bands,alpha,horizonY,fovY,deepBlueWeight)
  if worldRampT(0,h,horizonY,fovY,deepBlueWeight)==nil then return nil end
  local out=worldVertexScratch
  local k=0
  local function push(x,y,r,g,b)
    k=k+1
    putVertex(out,k,x,y,r,g,b,alpha)
  end
  local r0,g0,b0=colorAt(bands,worldRampT(0,h,horizonY,fovY,deepBlueWeight))
  for i=0,WORLD_STRIPS-1 do
    local y0=h*(i/WORLD_STRIPS)
    local y1=h*((i+1)/WORLD_STRIPS)
    -- Shared strip boundaries have identical world y/ramp/color. S279
    -- recomputed each boundary twice (and made temporary RGB tables).
    local r1,g1,b1=colorAt(bands,worldRampT(y1,h,horizonY,fovY,deepBlueWeight))
    push(0,y0,r0,g0,b0); push(w,y0,r0,g0,b0); push(w,y1,r1,g1,b1)
    push(0,y0,r0,g0,b0); push(w,y1,r1,g1,b1); push(0,y1,r1,g1,b1)
    r0,g0,b0=r1,g1,b1
  end
  return out,"world"
end

local function buildVerts(w,h,edge,bands,alpha,ctx)
  local horizonY=ctx and tonumber(ctx.horizonY) or nil
  local world3d=ctx and ctx.world3d==true
  local fovY=normalizeFovY(ctx and ctx.fovY)
  -- Gen2/Crystal hosts do not all publish Voxel3D.fovY even though their
  -- Sky.paint horizon is a real 3D projected horizon. Falling back to the old
  -- edge-sized camera overlay here is what made Smooth Sky slide upward and
  -- reveal the original Crystal sky. A 3D caller therefore gets the same
  -- conservative vertical FOV used by the celestial projector when the host
  -- omits its FOV field.
  if not fovY and world3d then fovY=DEFAULT_WORLD_FOVY end
  local verts,mode=buildWorldVerts(w,h,bands,alpha,horizonY,fovY,daylightBlueWeight(bands,ctx))
  if verts then return verts,mode,fovY end
  -- Fail closed for 3D sky ownership: even if projection metadata is damaged,
  -- cover the entire pre-world framebuffer instead of painting only to the
  -- moving Sky.region edge. World geometry is submitted afterward and remains
  -- authoritative over this background.
  if world3d then
    local out,m=buildLinearVerts(w,h,bands,alpha)
    return out,"camera-full",fovY
  end
  local out,m=buildLinearVerts(w,edge,bands,alpha)
  return out,m,fovY
end

-- S683. Compile only directional light while the private regional
-- receiver is disabled. Choose the full program by trial, never by the
-- presence of a cloud: an approaching storm must not trigger compilation.
local regionalShader683,regionalFailed683
local function directionalSource683(regional)
  return [[
#ifdef PIXEL
uniform vec2 screenSize;
uniform vec2 viewForward;
uniform vec2 viewRight;
uniform vec2 sunDir;
uniform vec2 moonDir;
uniform vec2 frontDir;
uniform vec3 sunwardColor;
uniform vec3 antisolarColor;
uniform vec3 moonwardColor;
uniform vec3 stormColor;
uniform float tanHalfFovX;
uniform float sunwardScatter;
uniform float sunSkyWeight;
uniform float moonSkyWeight;
uniform float humidity;
uniform float aerosol;
uniform float antisolarStrength;
uniform float frontDarkness;
uniform float frontClearing;
uniform float horizonY;
]] ..
    (regional and [[
// S422: source-owned 3D regional nimbostratus, not a generic storm tint.
uniform vec4 ns422Region;    // same world cell center RELATIVE to canonical observer; rx/rz
uniform vec4 ns422Material;  // physical cover / seeded identity / world Y base / top
uniform float ns422EyeY;     // actual host eye height; no camera-attached altitude
uniform float ns422FocalY;
uniform float ns428SkyRayParity; // S428 per-draw 0 unless the S422 world source and geometry qualify
float wxS422Density(vec3 p) {
  vec2 uv=(p.xz-ns422Region.xy)/max(ns422Region.zw,vec2(1.0));
  float radius=length(uv);
  float footprint=1.0-smoothstep(0.79,1.09,radius);
  if (footprint<0.0001) return 0.0;
  // One persistent source genome: broad nonrepeating cloud bands, true 3D
  // billows below them, and spatially distinct negative gaps. All noise is
  // evaluated at actual WORLD XYZ, never screen UV or elapsed camera frames.
  float seed=ns422Material.y*6.28318;
  vec3 w=p*vec3(0.0067,0.010,0.0061);
  float broad=sin(w.x*.46+sin(w.z*.56+seed)*1.5)
            +.64*sin(w.z*.72-w.x*.23+seed*.55)
            +.36*sin((w.x+w.z)*1.35+seed*1.13);
  float billow=sin(w.x*2.15+w.z*.71+w.y*.43+seed)
              *sin(w.z*1.65-w.x*.55+w.y*.58);
  float fold=.53+.20*broad+.13*billow;
  float h=(p.y-ns422Material.z)/max(1.0,ns422Material.w-ns422Material.z);
  float lower=.11+.11*sin(w.x*.85+w.z*.32+seed)+.060*sin(w.z*1.6-w.x*.29);
  float upper=.91-.065*sin(w.z*.80+w.x*.64+seed*.7);
  float v=smoothstep(lower,lower+.17,h)*(1.0-smoothstep(upper-.20,upper,h));
  float gaps=1.0-smoothstep(.22,.47,fold);
  return clamp(footprint*v*(.29+.71*smoothstep(.20,.64,fold))*(1.0-.65*gaps),0.0,1.0);
}
vec3 wxS422RegionalCloud(vec2 horizontal,vec2 screenPoint,vec3 underSky) {
  if (ns422Material.x<=.06) return underSky;
  // Reconstruct world elevation from the EXACT same projected horizon used
  // by the sky mesh; map seams and pitch cannot move individual billows.
  float angle=atan((screenSize.y*.5-screenPoint.y)/max(1.0,ns422FocalY))
    -atan((screenSize.y*.5-horizonY)/max(1.0,ns422FocalY));
  if (angle<=.012) return underSky;
  vec3 ray=normalize(vec3(horizontal.x, tan(angle), horizontal.y));
  if (ray.y<=.01 || ns422EyeY>=ns422Material.w) return underSky;
  float nearT=max(0.0,(ns422Material.z-ns422EyeY)/ray.y);
  float farT=min(9500.0,(ns422Material.w-ns422EyeY)/ray.y);
  if (nearT>=farT) return underSky;
  float trans=1.0;
  vec3 cloud=vec3(0.0);
  float stepT=(farT-nearT)/6.0;
  for (int i=0;i<6;i++) {
    float t=nearT+(float(i)+.5)*stepT;
    vec3 p=vec3(ray.x*t,ns422EyeY+ray.y*t,ray.z*t);
    float rho=wxS422Density(p);
    float tau=rho*stepT/260.0*ns422Material.x;
    float a=1.0-exp(-min(6.0,tau));
    float high=clamp((p.y-ns422Material.z)/max(1.0,ns422Material.w-ns422Material.z),0.0,1.0);
    // Deep wet underdeck with gradual ambient bounce toward upper billows.
    // No camera-facing highlights and no added emissive surface.
    float l=clamp(.34+.42*high+.13*sin(p.x*.004+p.z*.005+ns422Material.y*6.283),.18,.88);
    vec3 lit=mix(vec3(.115,.130,.148),vec3(.44,.464,.483),l);
    cloud+=trans*a*lit;
    trans*=1.0-a;
    if (trans<.015) break;
  }
  return cloud+underSky*trans;
}
// S428 PRIVATE: integrate ONLY the existing S422 world-owned Ns density, in
// the sky-background presentation, over the actual finite XYZ storm volume.
// The S422 six-midpoint path above is preserved verbatim for OFF/A-B runs.
// A finite cylinder/slab intersection prevents the old 9,500-unit truncation
// boundary and the abrupt .012-radian artificial horizon cutoff. Nothing is
// synthesized below the real world cloud, and no second alpha layer is drawn.
vec2 wxS428NsRaySupport(vec3 ray) {
  float lo=0.0,hi=200000.0; // conservative numeric ceiling; ellipse is the TRUE world bound
  if (abs(ray.y)>0.000001) {
    float nearY=(ns422Material.z-ns422EyeY)/ray.y;
    float farY=(ns422Material.w-ns422EyeY)/ray.y;
    lo=max(lo,min(nearY,farY));
    hi=min(hi,max(nearY,farY));
  } else if (ns422EyeY<ns422Material.z || ns422EyeY>ns422Material.w) {
    return vec2(hi,hi);
  }
  if (hi<=lo) return vec2(hi,hi);
  vec2 invSize=1.0/max(ns422Region.zw,vec2(1.0));
  vec2 origin=-ns422Region.xy*invSize;
  vec2 d=ray.xz*invSize;
  float a=dot(d,d), b=dot(origin,d);
  float c=dot(origin,origin)-1.09*1.09;
  if (a<1.0e-12) return c<0.0 ? vec2(lo,hi) : vec2(hi,hi);
  float disc=b*b-a*c;
  if (disc<=0.0) return vec2(hi,hi);
  float center=-b/a,offset=sqrt(max(0.0,disc))/a;
  return vec2(max(lo,center-offset),min(hi,center+offset));
}
vec3 wxS428RegionalCloud(vec2 horizontal,vec2 screenPoint,vec3 underSky) {
  if (ns422Material.x<=.06) return underSky;
  float angle=atan((screenSize.y*.5-screenPoint.y)/max(1.0,ns422FocalY))
    -atan((screenSize.y*.5-horizonY)/max(1.0,ns422FocalY));
  vec3 ray=normalize(vec3(horizontal.x,tan(angle),horizontal.y));
  vec2 hit=wxS428NsRaySupport(ray);
  if (hit.y<=hit.x+0.0001) return underSky;
  float stepT=(hit.y-hit.x)/12.0;
  float trans=1.0;
  vec3 cloud=vec3(0.0);
  // Twelve view-independent midpoint sites; unlike 6 original sites, these
  // do not abruptly sample a different part of a kilometre-wide horizon ray.
  // Deterministic across frames; no screen UV noise, jitter or ghosting.
  for (int i=0;i<12;i++) {
    float t=hit.x+(float(i)+.5)*stepT;
    vec3 p=vec3(ray.x*t,ns422EyeY+ray.y*t,ray.z*t);
    float rho=wxS422Density(p);
    float tau=rho*stepT/260.0*ns422Material.x;
    float a=1.0-exp(-min(6.0,tau));
    float high=clamp((p.y-ns422Material.z)/max(1.0,ns422Material.w-ns422Material.z),0.0,1.0);
    float l=clamp(.34+.42*high+.13*sin(p.x*.004+p.z*.005+ns422Material.y*6.283),.18,.88);
    vec3 lit=mix(vec3(.115,.130,.148),vec3(.44,.464,.483),l);
    cloud+=trans*a*lit;
    trans*=1.0-a;
    if (trans<.015) break;
  }
  return cloud+underSky*trans;
}
]] or "") ..
    [[
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
  float nx=clamp((sc.x/max(1.0,screenSize.x))*2.0-1.0,-1.0,1.0);
  vec2 ray=normalize(viewForward+viewRight*(nx*tanHalfFovX));
  float sunDot=clamp(dot(ray,sunDir),-1.0,1.0);
  float hdist=abs(sc.y-horizonY)/max(1.0,screenSize.y*0.78);
  float horizon=1.0-clamp(hdist,0.0,1.0);
  float directionalWeight=0.34+0.66*horizon;
  float broad=clamp(humidity*0.58+aerosol*0.80,0.0,1.0);
  float spread=mix(4.6,1.55,broad);
  float sunward=pow(max(0.0,(sunDot+0.05)/1.05),spread)*directionalWeight;
  float anti=pow(max(0.0,(-sunDot+0.03)/1.03),2.1)*directionalWeight;
  float sa=clamp(sunward*(0.06+0.38*sunwardScatter)*sunSkyWeight,0.0,0.48);
  vec3 rgb=mix(color.rgb,sunwardColor,sa);
  float aa=clamp(anti*(0.035+0.22*antisolarStrength+0.07*(1.0-aerosol))*sunSkyWeight,0.0,0.28);
  rgb=mix(rgb,antisolarColor,aa);
  // S165: lunar sky direction is independent of the Sun, with a strict
  // astronomical night + Moon-above-horizon gate and bounded scattering.
  float moonDot=clamp(dot(ray,moonDir),-1.0,1.0);
  float moonward=pow(max(0.0,(moonDot+0.02)/1.02),2.8)*horizon;
  float ma=clamp(moonward*moonSkyWeight*0.16,0.0,0.16);
  rgb=mix(rgb,moonwardColor,ma);
  float fl=length(frontDir);
  if(fl>0.001 && frontDarkness>0.001) {
    vec2 fd=frontDir/fl;
    float frontFacing=max(0.0,dot(ray,fd));
    float dark=clamp(pow(frontFacing,2.4)*horizon*frontDarkness*0.58,0.0,0.62);
    rgb=mix(rgb,stormColor,dark);
    float opening=clamp(pow(frontFacing,2.0)*horizon*frontClearing*0.20*sunSkyWeight,0.0,0.24);
    rgb=mix(rgb,sunwardColor,opening);
  }
]] ..
    (regional and [[
  // S422 retains ALL original sky directional light until the world-owned
  // regional volume is explicitly enabled by a qualified live storm.
  if (ns422Material.x>.06) {
    rgb=ns428SkyRayParity>.5 ?
      wxS428RegionalCloud(ray,sc,rgb) : wxS422RegionalCloud(ray,sc,rgb);
  }
]] or "") ..
    [[
  return vec4(rgb,color.a);
}
#endif
]]
end

local function ensureDirectionalShader(g)
  local regional=SmoothSky._S422RegionalNsVolumeTrial==true
  if not regional and directionalShader then return directionalShader,false end
  if regionalShader683 then return regionalShader683,true end
  if not (g and g.newShader) then return nil end
  if not regional and not directionalShaderFailed then
    local ok,sh=pcall(g.newShader,directionalSource683(false))
    if ok and sh then directionalShader=sh;return sh,false end
    directionalShaderFailed=true
  end
  -- An incompatible driver can still use the original, complete program.
  -- When it serves a disabled trial the material is explicitly cleared.
  if not regionalFailed683 then
    local ok,sh=pcall(g.newShader,directionalSource683(true))
    if ok and sh then regionalShader683=sh;return sh,true end
    regionalFailed683=true
  end
  -- If an opt-in upgrade fails, retain a working directional pass. No
  -- regional source may be claimed by this program.
  return directionalShader,false
end

local function directionalSkyShader(g,w,h,ctx)
  if not (ctx and ctx.world3d==true) then return nil end
  local vx,vz=tonumber(ctx.viewX),tonumber(ctx.viewZ)
  if not (vx and vz) then return nil end
  local vl=math.sqrt(vx*vx+vz*vz);if vl<1e-6 then return nil end;vx,vz=vx/vl,vz/vl
  local okL,L=pcall(V.require,"WeatherLightingState");local st=okL and L and L.peek and L.peek() or nil
  if type(st)~="table" then return nil end
  local sh,full=ensureDirectionalShader(g);if not sh then return nil end
  local skySunWeight,skyMoonWeight=1,0
  if L and L.skyDirectionalWeights then skySunWeight,skyMoonWeight=L.skyDirectionalWeights() end
  local sx,sz=tonumber(st.sunDirection and st.sunDirection[1]) or 0,tonumber(st.sunDirection and st.sunDirection[3]) or 0
  local sl=math.sqrt(sx*sx+sz*sz);if sl<1e-6 then sx,sz=0,1 else sx,sz=sx/sl,sz/sl end
  _uView[1],_uView[2]=vx,vz;_uRight[1],_uRight[2]=vz,-vx;_uSun[1],_uSun[2]=sx,sz
  local mx,mz=tonumber(st.moonDirection and st.moonDirection[1]) or 0,tonumber(st.moonDirection and st.moonDirection[3]) or 0
  local ml=math.sqrt(mx*mx+mz*mz)
  if ml<1e-6 then mx,mz=0,1 else mx,mz=mx/ml,mz/ml end
  _uMoon[1],_uMoon[2]=mx,mz
  _uFront[1],_uFront[2]=tonumber(st.frontDirectionX) or 0,tonumber(st.frontDirectionZ) or 0
  _uScreen[1],_uScreen[2]=w,h
  local sc=st.sunwardColor or _uSunward;_uSunward[1],_uSunward[2],_uSunward[3]=tonumber(sc[1]) or 1,tonumber(sc[2]) or 1,tonumber(sc[3]) or 1
  local ac=st.antisolarColor or _uAnti;_uAnti[1],_uAnti[2],_uAnti[3]=tonumber(ac[1]) or .25,tonumber(ac[2]) or .45,tonumber(ac[3]) or .8
  local mc=st.moonwardColor or _uMoonward;_uMoonward[1],_uMoonward[2],_uMoonward[3]=tonumber(mc[1]) or .38,tonumber(mc[2]) or .49,tonumber(mc[3]) or .66
  local fc=st.fogColor or _uStorm;_uStorm[1],_uStorm[2],_uStorm[3]=(tonumber(fc[1]) or .62)*.48,(tonumber(fc[2]) or .66)*.51,(tonumber(fc[3]) or .72)*.57
  local fovY=normalizeFovY(ctx.fovY) or DEFAULT_WORLD_FOVY
  local tanHalfFovX=math.tan(fovY*.5)*(w/math.max(1,h))
  local can422=nil
  local activeCin=nil -- EXACT shared physical source owner, never new renderer
  -- Leave shader choice tied to the setting. A restored regional deck and
  -- the distant front grade fade in through the existing uniforms.
  local clear=V.peek and V.peek("ClearSky688")
  local weight=clear and clear.weight() or 1
  if weight>0 and full and SmoothSky._S422RegionalNsVolumeTrial==true and ctx.eyeY~=nil then
    local okS,S=pcall(V.require,'StormCells')
    -- CinematicAtmos is owned by the voxel bridge's PRIVATE namespace,
    -- not by V.require at the root. Resolve the ACTUAL live shared instance
    -- used by S421; otherwise the trial silently fails in real gameplay.
    local okBridge,Bridge=pcall(V.require,'DramalessAtmos')
    local C=okBridge and Bridge and Bridge._cin or nil
    activeCin=C
    if okS and S and S._S420RegionalStormTrial==true and
       C and C._S421RegionalOvercastTrial==true then
      local okD,D=pcall(V.require,'DistantWeather')
      local okM,M=pcall(V.require,'RegionalNsVolume422')
      if okD and okM and D and M and D.items and D.observerWorld then
        local items,n=D.items()
        local ox,oz=D.observerWorld()
        local p=M.choose(items,n,ox,oz)
        if p then
          local area,mat=M.uniforms(p)
          if area and mat then
            for i=1,4 do _s422Region[i]=area[i];_s422Material[i]=mat[i] end
            can422=p
          end
        end
      end
    end
  end
  if not can422 then _s422Material[1]=0 end
  SmoothSky._S430LastSingleEnabled=false
  SmoothSky._S430LastSingleSource=nil
  SmoothSky._S422LastSourceKey=can422 and can422.sourceKey or nil
  SmoothSky._S422LastCoverage=can422 and can422.coverage or 0
  local focalY=(h*.5)/math.tan(fovY*.5)
  local enabled428=false
  if can422 and SmoothSky._S428RegionalSkyRayParityTrial==true then
    local ok,Ray=pcall(V.require,'RegionalSkyRay428')
    enabled428=ok and Ray and Ray.qualified and Ray.qualified(can422,_s422Region,_s422Material,
      tonumber(ctx.eyeY),tonumber(focalY)) or false
  end
  -- S430 PRIVATE: the S422 sky presentation and S424 physical S108 Ns
  -- are two integrations of THE SAME world-owned water. The sky pass is
  -- painted BEFORE the voxel renderer, so it cannot use a future-frame
  -- success claim. Instead the live S108 owner issues a ONE-SKY-DRAW lease
  -- after source/VDB qualification; this draw consumes only the exact
  -- previous successful sky draw serial, source, world radii and coverage.
  -- Missing/mismatched leases leave the original S422 sky untouched.
  local s430Single=false
  if enabled428 and can422 and SmoothSky._S430SingleRegionalPresentationTrial==true
      and activeCin and activeCin._S430LastRegionalPhysicalTicket then
    local okOwn,Own=pcall(V.require,'RegionalSinglePresentation430')
    if okOwn and Own and Own.qualified and
        activeCin._S430PhysicalTrialStates then
      s430Single=Own.qualified(can422,activeCin._S430LastRegionalPhysicalTicket,
        tonumber(SmoothSky._drawSerial) or 0,activeCin._S430PhysicalTrialStates())
    end
  end
  SmoothSky._S430LastSingleSource=s430Single and can422.sourceKey or nil
  SmoothSky._S430LastSingleEnabled=s430Single==true
  if s430Single then
    -- Sky base, sunlight/moon and front grade are still rendered normally;
    -- ONLY the duplicated S422 water optical contribution is eliminated.
    -- The owned S108 3D Ns + three Cb cells remain the single cloud medium.
    _s422Material[1]=0
    if SmoothSky._S430LoggedSource~=can422.sourceKey then
      SmoothSky._S430LoggedSource=can422.sourceKey
      print(('[WX-S430-REGIONAL-SINGLE-PRESENTATION] physical S108 owns source=%s, suppress duplicate S422 sky Ns, sky gradient retained PRIVATE'):format(can422.sourceKey))
    end
  end
  SmoothSky._S428LastQualifiedSource=enabled428 and can422.sourceKey or nil
  if SmoothSky._S442SkyIsolationTrial=='regional-ns-off' then
    -- Remove only the S422/S428 regional Ns material, not the directional
    -- illumination or smooth sky ramp. Do not mutate the world-owned source.
    SmoothSky._S442LastNsSuppressed=can422~=nil and _s422Material[1]>.06
    _s422Material[1]=0
  end
  SmoothSky._S428LastEnabled=enabled428==true
  if enabled428 and SmoothSky._S428PrintedSource~=can422.sourceKey then
    SmoothSky._S428PrintedSource=can422.sourceKey
    print(('[WX-S428-SKY-PHYSICAL-RAY] source=%s world-owned XYZ slab+ellipse 12-step sky Ns, no horizon distance cutoff PRIVATE'):format(can422.sourceKey))
  end
  -- Keep independent protected sends without allocating a list per frame.
  local send=sh.send
  if full then
    _s422Material[1]=_s422Material[1]*weight
    pcall(send,sh,"ns422Region",_s422Region)
    pcall(send,sh,"ns422Material",_s422Material)
    pcall(send,sh,"ns422EyeY",tonumber(ctx.eyeY) or 0)
    pcall(send,sh,"ns422FocalY",focalY)
    pcall(send,sh,"ns428SkyRayParity",enabled428 and 1 or 0)
  end
  pcall(send,sh,"screenSize",_uScreen)
  pcall(send,sh,"viewForward",_uView)
  pcall(send,sh,"viewRight",_uRight)
  pcall(send,sh,"sunDir",_uSun)
  pcall(send,sh,"moonDir",_uMoon)
  pcall(send,sh,"frontDir",_uFront)
  pcall(send,sh,"sunwardColor",_uSunward)
  pcall(send,sh,"antisolarColor",_uAnti)
  pcall(send,sh,"moonwardColor",_uMoonward)
  pcall(send,sh,"stormColor",_uStorm)
  pcall(send,sh,"tanHalfFovX",tanHalfFovX)
  local humidity,aerosol,scatter=st.humidity,st.aerosolConcentration,st.sunwardScatter
  if weight<1 and L.skyScattering then humidity,aerosol,scatter=L.skyScattering(weight) end
  pcall(send,sh,"sunwardScatter",tonumber(scatter) or 0)
  pcall(send,sh,"sunSkyWeight",skySunWeight)
  pcall(send,sh,"moonSkyWeight",skyMoonWeight)
  pcall(send,sh,"humidity",tonumber(humidity) or .45)
  pcall(send,sh,"aerosol",tonumber(aerosol) or .05)
  pcall(send,sh,"antisolarStrength",tonumber(st.antisolarStrength) or 0)
  pcall(send,sh,"frontDarkness",(tonumber(st.frontDarkness) or 0)*weight)
  pcall(send,sh,"frontClearing",(tonumber(st.frontClearing) or 0)*weight)
  pcall(send,sh,"horizonY",tonumber(ctx.horizonY) or h)
  return sh
end

local function drawMesh(g,w,h,edge,bands,alpha,ctx)
  if not (g.newMesh and g.draw) then return false,nil,nil end
  if skySignatureEquals(w,h,edge,bands,alpha,ctx) then
    meshReuses=meshReuses+1
    return pcall(g.draw,mesh),residentMode,residentFov
  end
  local verts,mode,resolvedFov=buildVerts(w,h,edge,bands,alpha,ctx)
  local count=#verts
  local ok=false
  if mesh and meshCount~=count then
    if mesh.release then pcall(mesh.release,mesh) end
    mesh=nil; meshCount=0; residentSignature=nil
  end
  if mesh and meshCount==count and mesh.setVertices then
    ok=pcall(mesh.setVertices,mesh,verts)
    if not ok and mesh.release then pcall(mesh.release,mesh) end
    if not ok then mesh=nil; meshCount=0; residentSignature=nil end
    if ok then meshUploads=meshUploads+1 end
  end
  if not mesh then
    local made,m=pcall(g.newMesh,verts,"triangles","dynamic")
    if not (made and m) then residentSignature=nil;return false,nil,resolvedFov end
    mesh,meshCount=m,count;meshBuilds=meshBuilds+1
  end
  residentMode,residentFov=mode,resolvedFov
  rememberSkySignature(w,h,edge,bands,alpha,ctx)
  local drew=pcall(g.draw,mesh)
  return drew,mode,resolvedFov
end

local function drawFallback(g,w,h,edge,bands,alpha,ctx)
  if not (g.rectangle and g.setColor) then return false end
  -- Bounded fallback: enough strips that even a full-height 1080p sky has
  -- ~11px transitions, and each strip samples the continuous palette rather
  -- than exposing the host's six large colour blocks/checker rows.
  local strips=96
  local world3d=ctx and ctx.world3d==true
  local fovY=normalizeFovY(ctx and ctx.fovY)
  if not fovY and world3d then fovY=DEFAULT_WORLD_FOVY end
  local deepBlueWeight=daylightBlueWeight(bands,ctx)
  local world=worldRampT(0,h,ctx and tonumber(ctx.horizonY) or nil,fovY,deepBlueWeight)~=nil
  local cover=(world or world3d) and h or edge
  local stripH=cover/strips
  for i=0,strips-1 do
    local y=(i+0.5)*stripH
    local t
    if world then t=worldRampT(y,h,tonumber(ctx.horizonY),fovY,deepBlueWeight) end
    if t==nil then t=clamp(y/math.max(edge,1),0,1) end
    local r,gg,b=colorAt(bands,t)
    g.setColor(r,gg,b,alpha)
    g.rectangle("fill",0,i*stripH,w,stripH+1)
  end
  return true,world and "world" or (world3d and "camera-full" or "screen"),fovY
end

function SmoothSky.draw(w,h,sky,edge,ctx)
  local paint=beginPaint445()
  -- The live player setting is authoritative. Reading Config alone was too
  -- indirect: on some host/menu orders CONFIG overrides had not yet been
  -- mirrored into Config when Sky.paint ran, so the row could say ON while the
  -- old checker-banded host sky remained. ON/OFF is now read directly here;
  -- CONFIG falls through to the authored config default.
  local enabled=nil
  local okSet,Set=pcall(V.require,"Settings")
  if okSet and Set and Set.get then
    local okChoice,choice=pcall(Set.get,"smoothSky")
    choice=okChoice and tostring(choice or "config"):lower() or "config"
    if choice=="on" then enabled=true elseif choice=="off" then enabled=false end
  end
  if enabled==nil then
    local okCfg,Cfg=pcall(V.require,"Config")
    if okCfg and Cfg and Cfg.get then
      local okData,data=pcall(Cfg.get)
      local cel=okData and data and data.celestial
      if cel and cel.smoothSky~=nil then enabled=cel.smoothSky~=false end
    end
  end
  if enabled==nil then enabled=true end
  SmoothSky._S442LastNsSuppressed=false
  if SmoothSky._S442SkyIsolationTrial=='host' then
    -- Host sky is already painted. This is a presentation-only QA ablation;
    -- do not call the GPU, change depth/blend state, or advance sky serial.
    SmoothSky._lastEnabled=enabled
    SmoothSky._lastPath='host-s442-isolated'
    SmoothSky._lastMode='host'
    SmoothSky._S422LastSourceKey=nil;SmoothSky._S422LastCoverage=0
    SmoothSky._S428LastEnabled=false;SmoothSky._S430LastSingleEnabled=false
    endPaint445(paint,'host-skip',false,false)
    return false
  end
  SmoothSky._lastEnabled=enabled
  if not enabled then
    SmoothSky._lastPath="host";endPaint445(paint,'disabled',false,false)
    return false
  end
  local bands=sky and sky.bands
  if not (type(bands)=="table" and bands[1]) then
    endPaint445(paint,'invalid-bands',false,false);return false
  end
  if not (w and h and w>0 and h>0) then
    endPaint445(paint,'invalid-size',false,false);return false
  end
  edge=math.min(h,math.max(1,tonumber(edge) or h))

  local loveObj=rawget(_G,"love")
  local g=loveObj and loveObj.graphics
  if not g then
    endPaint445(paint,'missing-graphics',false,false);return false
  end

  -- Smooth Sky is a replacement for the host's banded background in voxel
  -- presentation, not a translucent effect layered over it. Some Gen2 sky
  -- tables use slot [4] for host blend/grade semantics rather than replacement
  -- opacity. Respecting that value here lets the original sky bleed through.
  local alpha=(ctx and (ctx.opaque==true or ctx.world3d==true)) and 1 or clamp(tonumber(sky[4]) or 1,0,1)
  residentDeepWeight=daylightBlueWeight(bands,ctx)
  local prevShader=g.getShader and g.getShader() or nil
  local cmp,write
  if g.getDepthMode then cmp,write=g.getDepthMode() end
  local blend,blendAlpha
  if g.getBlendMode then blend,blendAlpha=g.getBlendMode() end
  local cr,cg,cb,ca
  if g.getColor then cr,cg,cb,ca=g.getColor() end

  if g.setDepthMode then pcall(g.setDepthMode,"always",false) end
  if g.setBlendMode then pcall(g.setBlendMode,"alpha") end
  if g.setShader then pcall(g.setShader) end
  if g.setColor then pcall(g.setColor,1,1,1,1) end
  local dirShader=nil
  if SmoothSky._S442SkyIsolationTrial~='gradient-only' then
    dirShader=directionalSkyShader(g,w,h,ctx)
  end
  local directionBound=false
  if dirShader and g.setShader then
    directionBound=pcall(g.setShader,dirShader)
  end

  local ok,mode,resolvedFov=drawMesh(g,w,h,edge,bands,alpha,ctx)
  local path=ok and "mesh" or nil
  if not ok then ok,mode,resolvedFov=drawFallback(g,w,h,edge,bands,alpha,ctx); if ok then path="fallback" end end
  SmoothSky._lastPath=path or "host"
  SmoothSky._lastMode=mode or "host"
  SmoothSky._lastHorizon=ctx and tonumber(ctx.horizonY) or edge
  SmoothSky._lastFov=resolvedFov or normalizeFovY(ctx and ctx.fovY)
  SmoothSky._lastOpaque=(ctx and (ctx.opaque==true or ctx.world3d==true)) and true or false
  if ok then SmoothSky._drawSerial=(SmoothSky._drawSerial or 0)+1 end
  endPaint445(paint,path or 'draw-failed',ok,directionBound)

  if g.setColor then
    if cr then pcall(g.setColor,cr,cg,cb,ca or 1) else pcall(g.setColor,1,1,1,1) end
  end
  if g.setBlendMode and blend then pcall(g.setBlendMode,blend,blendAlpha) end
  if g.setDepthMode then pcall(g.setDepthMode,cmp or "always",write or false) end
  if g.setShader then pcall(g.setShader,prevShader) end
  return ok
end

function SmoothSky.status()
  return {enabled=SmoothSky._lastEnabled~=false,path=SmoothSky._lastPath or "never",mode=SmoothSky._lastMode or "never",horizon=SmoothSky._lastHorizon,fovY=SmoothSky._lastFov,opaque=SmoothSky._lastOpaque==true,directional=(directionalShader~=nil or regionalShader683~=nil),s422Source=SmoothSky._S422LastSourceKey,s422Coverage=SmoothSky._S422LastCoverage or 0,s428Active=SmoothSky._S428LastEnabled==true,s428Source=SmoothSky._S428LastQualifiedSource,s430Single=SmoothSky._S430LastSingleEnabled==true,s430Source=SmoothSky._S430LastSingleSource,drawSerial=tonumber(SmoothSky._drawSerial) or 0,meshBuilds=meshBuilds,meshUploads=meshUploads,meshReuses=meshReuses,deepBlueWeight=residentDeepWeight,
    s442SkyIsolation=SmoothSky._S442SkyIsolationTrial or false,
    s442NsSuppressed=SmoothSky._S442LastNsSuppressed==true,
    s445Paint={attempt=paint445.attempt,mode=paint445.mode,
      outcome=paint445.outcome,submitted=paint445.submitted,
      directionalBound=paint445.directionalBound,
      drawBefore=paint445.drawBefore,drawAfter=paint445.drawAfter,
      nativePixelProof=false}}
end
function SmoothSky.invalidate()
  if regionalShader683 and regionalShader683.release then pcall(regionalShader683.release,regionalShader683) end
  regionalShader683,regionalFailed683=nil,false
  if mesh and mesh.release then pcall(mesh.release,mesh) end
  if directionalShader and directionalShader.release then pcall(directionalShader.release,directionalShader) end
  mesh=nil; meshCount=0;residentSignature=nil;residentMode=nil;residentFov=nil;meshBuilds=0;meshUploads=0;meshReuses=0;directionalShader=nil;directionalShaderFailed=false;SmoothSky._lastPath="never";SmoothSky._lastMode="never";SmoothSky._lastHorizon=nil;SmoothSky._lastFov=nil;SmoothSky._lastOpaque=false;SmoothSky._drawSerial=0;SmoothSky._S428LastEnabled=false;SmoothSky._S428LastQualifiedSource=nil;SmoothSky._S428PrintedSource=nil;SmoothSky._S430LastSingleEnabled=false;SmoothSky._S430LastSingleSource=nil;SmoothSky._S430LoggedSource=nil;SmoothSky._S442LastNsSuppressed=false
  paint445.attempt=0;paint445.mode='never';paint445.outcome='never'
  paint445.submitted=false;paint445.directionalBound=false
  paint445.drawBefore=0;paint445.drawAfter=0
end

return SmoothSky
