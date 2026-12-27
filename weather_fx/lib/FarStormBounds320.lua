-- Weather FX S320 / 8.5.7-dev.210 (PRIVATE, OFF): conservative projected storm-volume scissor for unchanged S273 GLSL.
-- Based on protected S274 (unchanged), no extra opacity gain or camera-local precipitation.
-- Correct Beer-Lambert integration: authoritative physical flux scales density,
-- not a final post-extinction opacity ceiling. One StormCell x/z footprint,
-- true world-space clipping and depth, same source cloud dock, no camera cloud.
-- Keep S267 and S269 far shaders byte-for-byte for exact rollback comparisons.
-- Rasterized clip-space geometry is ONLY a depth-tested receiver for physical
-- world-ray sampling; all storm density is evaluated from persistent StormCell
-- coordinates. It never moves the weather or affects simulation/wetness.
local V=...
local M={_S269ProbeMode=0}
local state={mesh=nil,shader=nil,failed=false,reason=nil,draws=0,skips=0,scissorDraws=0,scissorFallback=0,scissorPixels=0,scissorAreaSamples=0,eye=nil,corner=nil}
local abs,max,min,sqrt=math.abs,math.max,math.min,math.sqrt
local SHADER=[[
varying vec2 vUv;
#ifdef VERTEX
vec4 position(mat4 transform_projection,vec4 vertex_position){
  vUv=vertex_position.xy*.5+.5;
  return vec4(vertex_position.xy,0.9995,1.0);
}
#endif
#ifdef PIXEL
uniform vec3 eyePos;
uniform vec3 rayBL;
uniform vec3 rayBR;
uniform vec3 rayTL;
uniform vec3 rayTR;
uniform vec2 stormCenter;
uniform vec2 stormForward;
uniform vec2 stormCross;
uniform vec2 stormRadii;
uniform vec2 stormHeight;
uniform vec3 stormTint;
uniform float stormPhase;
uniform float stormAlpha;
uniform float farPlane;
uniform float s269ProbeMode; // diagnostic ONLY; false by default
uniform float stormKind;
uniform float stormTime;
uniform float updraftAlong;
float ss(float a,float b,float x){float t=clamp((x-a)/max(.0001,b-a),0.0,1.0);return t*t*(3.0-2.0*t);}
float hash21(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453123);}
float blob(vec2 n,vec2 c,vec2 rad){vec2 q=(n-c)/rad;return 1.0-ss(.08,1.0,length(q));}
float stormFootprint(vec2 n){
  float warped=1.0+.070*sin(n.x*3.1+stormPhase)+.061*sin(n.y*4.3-stormPhase*.7)
    +.040*sin((n.x+n.y)*5.9+stormPhase*.3);
  float edge=1.0-ss(.32,1.01,length(n)/clamp(warped,.81,1.19));
  float up=blob(n,vec2(updraftAlong,-.10),vec2(.32,.30));
  float clear=blob(n,vec2(.34,-.38),vec2(.28,.24));
  float shower=blob(n,vec2(.10,.08),vec2(.62,.58));
  return pow(max(0.0,edge),1.22)*clamp(.43+.88*shower-.43*up-.36*clear,.04,1.16);
}
float rainShafts(vec3 wp,vec2 n){
  // Three actual scales of world-owned falling rain. Horizontal core strips
  // vary by hashed StormCell lane and bend with the wind through altitude.
  // Vertical interruptions fall through space rather than moving with camera.
  float crossCoord=n.y*12.6+.27*sin(n.x*4.9+stormPhase*.17)
    +.13*sin(n.x*9.7-n.y*2.3+stormPhase*.069);
  float laneId=floor(crossCoord);
  float u=fract(crossCoord);
  float seed=hash21(vec2(laneId+stormPhase*.013,3.11));
  float seed2=hash21(vec2(laneId+stormPhase*.013,17.2));
  float center=.24+.50*seed;
  float width=.21+.29*seed2;
  float body=1.0-ss(width*.53,width*1.13,abs(u-center));
  float along=.5+.5*sin(n.x*5.1+n.y*2.2+stormPhase*.041
     +.22*sin(n.y*4.2+stormPhase*.25));
  float wetLobe=ss(.14,.78,along);
  // Material moves downward at finite world speed with irregular gaps.
  float fallCoord=(wp.y-stormTime*31.0+laneId*13.3)/33.0;
  float slot=floor(fallCoord);
  float gap=hash21(vec2(laneId*1.17+stormPhase*.005,slot*1.37));
  float fallBridge=.40+.60*ss(.12,.69,gap);
  // Wind shear bends filaments in the storm basis; fine, subpixel features
  // remain subordinate to the wider coherent wet core (never uniform bars).
  float shear=crossCoord*5.3+wp.y*.021-stormTime*.15
    +.20*sin(n.x*7.9+stormPhase*.075);
  float thread=ss(.67,.89,.5+.5*sin(shear*2.7));
  float seam=ss(.36,.81,.5+.5*sin(n.y*4.1+n.x*3.1+stormPhase*.093));
  return clamp(.045+(body*(.31+.69*wetLobe)*fallBridge)*(1.16+.25*thread)
    +.18*thread*seam+.09*seam,.015,1.26);
}
float snowCurtains(vec3 wp,vec2 n){
  // Unlike rain, snow has spatially broad, diffuse rolling fronts and
  // separately falling slow flurry groups in 3D StormCell coordinates.
  float along=n.y*5.3+n.x*2.3+.59*sin(n.x*5.1+stormPhase*.13);
  float wave=.5+.5*sin(along+sin(n.y*4.1+n.x*2.8)*.42);
  float veil=ss(.21,.75,wave);
  float gust=.5+.5*sin(n.y*12.3+n.x*3.5+stormPhase*.061);
  float crowd=ss(.28,.82,gust);
  // Vary cell position by genuine height and physical elapsed time. Broad
  // groups cross independent world coordinates and never track the camera.
  vec3 adv=wp*vec3(.031,.059,.031)+vec3(stormTime*.012,-stormTime*.23,-stormTime*.019);
  vec3 cell=floor(adv);vec3 sub=fract(adv)-.5;
  float seed=hash21(cell.xy+cell.z*vec2(.77,1.29)+stormPhase*.017);
  vec3 where=vec3(hash21(cell.xz+vec2(3.1,7.2)),
      hash21(cell.xy+vec2(17.1,4.5)),hash21(cell.yz+vec2(9.1,13.7)))-.5;
  float flake=1.0-ss(.15,.52,length(sub-where*.56));
  float cluster=flake*step(.26,seed);
  float fall=.70+.30*ss(.13,.83,.5+.5*sin(wp.y*.075-stormTime*.81+n.y*6.7));
  float squall=stormKind>1.5 ? .66+.34*ss(.18,.76,
    .5+.5*sin(along*.9+wp.y*.032-stormTime*.20)) : 1.0;
  return clamp((.19+.70*veil+.32*crowd+.69*cluster)*fall*squall,.03,1.55);
}
vec4 effect(vec4 color,Image tex,vec2 tc,vec2 sc){
  vec3 ray=normalize(mix(mix(rayBL,rayBR,vUv.x),mix(rayTL,rayTR,vUv.x),vUv.y));
  vec2 p=eyePos.xz-stormCenter;
  vec2 ro=vec2(dot(p,stormForward),dot(p,stormCross))/stormRadii;
  vec2 rd=vec2(dot(ray.xz,stormForward),dot(ray.xz,stormCross))/stormRadii;
  float A=dot(rd,rd);
  if(A<.000000001) return vec4(0.0);
  float B=2.0*dot(ro,rd),C=dot(ro,ro)-1.0;
  float disc=B*B-4.0*A*C;
  if(disc<=0.0) return vec4(0.0);
  float rt=sqrt(disc);
  float t0=max(0.0,(-B-rt)/(2.0*A));
  float t1=min(9500.0,(-B+rt)/(2.0*A));
  float dy=ray.y;
  if(abs(dy)<.000001){
    if(eyePos.y<stormHeight.x || eyePos.y>stormHeight.y) return vec4(0.0);
  }else{
    float y0=(stormHeight.x-eyePos.y)/dy;
    float y1=(stormHeight.y-eyePos.y)/dy;
    t0=max(t0,min(y0,y1));t1=min(t1,max(y0,y1));
  }
  if(t1<=t0) return vec4(0.0);
  if(s269ProbeMode>0.5) return vec4(.90,.04,.16,.92); // exact world-slab mask
  // S270: 16 samples give distant dense-band cores a repeatable world-volume
  // integral. Extinction and a distinct snow single-scattering term are separate.
  float dt=(t1-t0)/16.0;
  float sigma=stormKind<.5 ? .0065 : (stormKind>1.5 ? .0072 : .0067);
  float tau=0.0;
  float snowScattering=0.0;
  for(int i=0;i<16;i++){
    float t=t0+(float(i)+.5)*dt;
    // At close range the original real falling particles and WorldPrecip own
    // visibility. A smooth far-optics handoff avoids sudden full-screen fog.
    float distant=ss(farPlane*.64,farPlane*1.08,t);
    if(distant>.0001){
      vec3 wp=eyePos+ray*t;
      vec2 dl=wp.xz-stormCenter;
      vec2 n=vec2(dot(dl,stormForward)/stormRadii.x,
                  dot(dl,stormCross)/stormRadii.y);
      float core=stormFootprint(n);
      float shaft=(stormKind<.5) ? rainShafts(wp,n) : snowCurtains(wp,n);
      // Beyond the geometric cloud far plane rain/snow must remain separable
      // from the clear sky; limit distant air extinction without wiping out
      // the actual shafts. No remote uniform fog layer is introduced.
      float atmos=exp(-max(0.0,t-3400.0)*.000065);
      // The flux/maturity/source alpha is a medium density multiplier INSIDE
      // the exponential, never a second cap on output optical depth. A heavy
      // remote front can therefore occlude the background without painting an
      // unbounded haze outside its source-owned footprint.
      float density=clamp(stormAlpha,0.0,1.0)*core*shaft*distant*atmos;
      tau+=sigma*dt*density;
      if(stormKind>.5) {
        // Snow scatters daylight. This shares the same actual sampled falling
        // material and height; NO full-frame whites, no invented distant cloud.
        float crystalLight=.64+.36*ss(.16,.83,.5+.5*sin(wp.y*.097+wp.x*.037-stormTime*.72));
        snowScattering+=dt*density*crystalLight;
      }
    }
  }
  float opacity=1.0-exp(-max(0.0,tau));
  float rain=1.0-step(.5,stormKind);
  float a=clamp(opacity,0.0,stormKind<.5 ? .79 : .72);
  // Gray-blue absorbing rain shaft; bright diffuse icy snow and blizzard
  // filaments. Both remain resolved against ordinary daylight and darkness.
  vec3 rainy=stormTint*vec3(.67,.72,.77);
  vec3 snowy=stormTint*vec3(1.19,1.20,1.20);
  float scatter=clamp(snowScattering*.00055,0.0,.22);
  vec3 opticalTint=mix(mix(snowy,vec3(.95,.965,.985),scatter),rainy,rain);
  return vec4(clamp(opticalTint,vec3(0.0),vec3(1.0)),a)*color;
}
#endif
]]
-- Invert row-major clip-from-world VP for four world-space corner rays.
local function inverse(m)
  if type(m)~='table' then return nil end
  local a={}
  for i=1,4 do
    local row={}
    for j=1,4 do row[j]=tonumber(m[(i-1)*4+j]) or 0 end
    for j=1,4 do row[4+j]=(i==j) and 1 or 0 end
    a[i]=row
  end
  for i=1,4 do
    local k=i;for j=i+1,4 do if abs(a[j][i])>abs(a[k][i]) then k=j end end
    if abs(a[k][i])<1e-11 then return nil end
    a[k],a[i]=a[i],a[k]
    local inv=1/a[i][i]
    for j=i,8 do a[i][j]=a[i][j]*inv end
    for n=1,4 do if n~=i then
      local x=a[n][i];for j=i,8 do a[n][j]=a[n][j]-x*a[i][j] end
    end end
  end
  return a
end
local rayCache={matrix={},eye={},rays=nil,hits=0,misses=0}
function M.rays(vp,eye)
  if type(vp)~='table' or not eye then return nil end
  local same=rayCache.rays~=nil
  if same then
    for i=1,16 do if rayCache.matrix[i]~=vp[i] then same=false;break end end
    if same then for i=1,3 do
      if rayCache.eye[i]~=eye[i] then same=false;break end
    end end
  end
  if same then rayCache.hits=rayCache.hits+1;return rayCache.rays end
  local a=inverse(vp);if not a then return nil end
  local ans={}
  for _,corner in ipairs({{-1,-1},{1,-1},{-1,1},{1,1}}) do
    local x,y,z=corner[1],corner[2],1
    local u=a[1][5]*x+a[1][6]*y+a[1][7]*z+a[1][8]
    local v=a[2][5]*x+a[2][6]*y+a[2][7]*z+a[2][8]
    local w=a[3][5]*x+a[3][6]*y+a[3][7]*z+a[3][8]
    local h=a[4][5]*x+a[4][6]*y+a[4][7]*z+a[4][8]
    if abs(h)<1e-9 then return nil end
    local dx,dy,dz=u/h-eye[1],v/h-eye[2],w/h-eye[3]
    local length=sqrt(dx*dx+dy*dy+dz*dz)
    if length<1e-9 then return nil end
    ans[#ans+1]={dx/length,dy/length,dz/length}
  end
  for i=1,16 do rayCache.matrix[i]=vp[i] end
  for i=1,3 do rayCache.eye[i]=eye[i] end
  rayCache.rays=ans;rayCache.misses=rayCache.misses+1
  return ans
end
function M.referenceOpticalDepth(C,S,cell,eye,ray,farPlane)
  if not C or not C.referenceOpticalDepth then return 0 end
  return C.referenceOpticalDepth(S,cell,eye,ray,(tonumber(farPlane) or 900)*.84,6400,36)
end
local function ensure()
  if state.failed then return false end
  if state.mesh and state.shader then return true end
  local g=love and love.graphics
  if not(g and g.newShader and g.newMesh) then state.reason='graphics API unavailable';return false end
  local ok,sh=pcall(g.newShader,SHADER)
  if not ok or not sh then state.failed=true;state.reason='native shader: '..tostring(sh);return false end
  local ok2,mesh=pcall(g.newMesh,{{'VertexPosition','float',3}},{{-1,-1,0},{1,-1,0},{1,1,0},{-1,1,0}},'triangles','static')
  if not ok2 or not mesh then state.failed=true;state.reason='depth receiver mesh: '..tostring(mesh);return false end
  if not pcall(mesh.setVertexMap,mesh,{1,2,3,1,3,4}) then state.failed=true;state.reason='mesh vertex map';return false end
  state.mesh,state.shader=mesh,sh
  return true
end
-- Conservative upper bound of the actual world-owned precipitation prism.
-- The source ellipse is INSIDE this oriented rectangle; all eight corners
-- must be in front of the eye, or a full-screen fallback is used.
local function cr(a,b)
  return {a[2]*b[3]-a[3]*b[2],a[3]*b[1]-a[1]*b[3],a[1]*b[2]-a[2]*b[1]}
end
local function dot3(a,b) return a[1]*b[1]+a[2]*b[2]+a[3]*b[3] end
-- Directly invert the bilinearly interpolated corner rays used by our
-- PIXEL shader. Projecting through the native VP matrix instead yielded a
-- vertical offset in the real host: a projected scissor at y319..390 missed
-- an actual native world-volume mask at y392..440. THIS is the same mapping
-- as `normalize(mix(mix(rayBL,rayBR,u),mix(rayTL,rayTR,u),v))` in GLSL.
function M.screenBounds(eye,rays,region,width,height)
  if type(eye)~='table' or type(rays)~='table' or type(region)~='table' then return nil end
  width,height=tonumber(width),tonumber(height)
  if not width or not height or width<=0 or height<=0 then return nil end
  local c,f,r=region.center,region.forward,region.cross
  local radii,y=region.radii,region.height
  if not(c and f and r and radii and y and rays[1] and rays[2] and rays[3] and rays[4]) then return nil end
  local bl,br,tl,tr=rays[1],rays[2],rays[3],rays[4]
  local du,dv,dc={},{},{}
  for k=1,3 do
    du[k]=br[k]-bl[k];dv[k]=tl[k]-bl[k]
    dc[k]=bl[k]-br[k]-tl[k]+tr[k]
  end
  local xlo,xhi,ylo,yhi=math.huge,-math.huge,math.huge,-math.huge
  local forward={}
  for k=1,3 do forward[k]=(bl[k]+br[k]+tl[k]+tr[k])*.25 end
  for _,sx in ipairs({-1,1}) do
    for _,sz in ipairs({-1,1}) do
      for _,cy in ipairs({tonumber(y[1]) or 0,tonumber(y[2]) or 0}) do
        local px=(tonumber(c[1]) or 0)+sx*(tonumber(f[1]) or 0)*(tonumber(radii[1]) or 0)+sz*(tonumber(r[1]) or 0)*(tonumber(radii[2]) or 0)
        local pz=(tonumber(c[2]) or 0)+sx*(tonumber(f[2]) or 0)*(tonumber(radii[1]) or 0)+sz*(tonumber(r[2]) or 0)*(tonumber(radii[2]) or 0)
        local d={px-(tonumber(eye[1]) or 0),cy-(tonumber(eye[2]) or 0),pz-(tonumber(eye[3]) or 0)}
        local len=math.sqrt(dot3(d,d))
        if len<.00001 then return nil end
        for k=1,3 do d[k]=d[k]/len end
        if dot3(forward,d)<=.0001 then return nil end
        local u,v=.5,.5
        for j=1,12 do
          local value,dx,dy={},{},{}
          for k=1,3 do
            value[k]=bl[k]+du[k]*u+dv[k]*v+dc[k]*u*v
            dx[k]=du[k]+dc[k]*v
            dy[k]=dv[k]+dc[k]*u
          end
          local residual=cr(value,d)
          local ju,jv=cr(dx,d),cr(dy,d)
          local a,b=dot3(ju,ju),dot3(ju,jv)
          local c2=dot3(jv,jv)
          local det=a*c2-b*b
          if det<1e-12 then return nil end
          local hu,hv=dot3(ju,residual),dot3(jv,residual)
          local duv=(hu*c2-hv*b)/det
          local dvv=(hv*a-hu*b)/det
          u=u-duv;v=v-dvv
          if math.abs(duv)+math.abs(dvv)<1e-7 then break end
          if math.abs(u)>10 or math.abs(v)>10 then return nil end
        end
        local rebuilt={}
        for k=1,3 do rebuilt[k]=bl[k]+du[k]*u+dv[k]*v+dc[k]*u*v end
        local error=cr(rebuilt,d)
        if math.sqrt(dot3(error,error))/math.max(1e-8,math.sqrt(dot3(rebuilt,rebuilt)))>.0015 then return nil end
        if math.abs(u)>4 or math.abs(v)>4 then return nil end
        -- Native LÖVE receiver uses vUv.y increasing toward bottom in the
        -- original frame capture. This differs from the usual clip-space
        -- top-down conversion; matched Crystal WORLD_MASK shows that a
        -- (1-v) flip clipped almost every valid distant precipitation pixel.
        local pixelx=u*width;local pixely=v*height
        xlo,xhi=math.min(xlo,pixelx),math.max(xhi,pixelx)
        ylo,yhi=math.min(ylo,pixely),math.max(yhi,pixely)
      end
    end
  end
  local x0=math.max(0,math.floor(xlo)-12)
  local y0=math.max(0,math.floor(ylo)-12)
  local x1=math.min(width,math.ceil(xhi)+12)
  local y1=math.min(height,math.ceil(yhi)+12)
  if x1<=x0 or y1<=y0 then return {0,0,0,0} end
  return {x0,y0,x1-x0,y1-y0}
end
local function send(sh,name,v) return pcall(sh.send,sh,name,v) end
function M.draw(Voxel3D,owner,region,farPlane,tint,alpha,worldTime)
  if not(ensure() and Voxel3D and Voxel3D.vp and Voxel3D.eye and region and owner) then state.skips=state.skips+1;return false end
  local eye=Voxel3D.eye
  local eyePos={tonumber(eye[1]) or 0,tonumber(eye[2]) or 0,tonumber(eye[3]) or 0}
  local rays=M.rays(Voxel3D.vp,eyePos)
  if not rays then state.skips=state.skips+1;return false end
  local g=love.graphics;local sh=state.shader
  local prevSh= g.getShader and g.getShader() or nil
  local oldBlend,oldAlpha=g.getBlendMode and g.getBlendMode() or 'alpha','alphamultiply'
  local blendAlpha
  if g.getBlendMode then oldBlend,blendAlpha=g.getBlendMode();oldAlpha=blendAlpha end
  local depthMode,depthWrite=g.getDepthMode and g.getDepthMode() or 'lequal',true
  local r,gc,b,ac=1,1,1,1
  if g.getColor then r,gc,b,ac=g.getColor() end
  local scissorWasActive=false
  local savedScissor={}
  if g.getScissor then
    local sx,sy,sw,shh=g.getScissor()
    if sx~=nil then savedScissor={sx,sy,sw,shh};scissorWasActive=true end
  end
  local areaRect=nil
  local canvas=g.getCanvas and g.getCanvas() or nil
  local vw,vh
  if canvas and canvas.getDimensions then vw,vh=canvas:getDimensions() end
  if not vw then vw,vh=g.getDimensions() end
  if g.setScissor and vw and vh then
    local k=state.projectCache
    local same=k and k.rays==rays and k.width==vw and k.height==vh
    if same then
      for i=1,2 do
        if k.center[i]~=region.center[i] or k.radii[i]~=region.radii[i]
          or k.forward[i]~=region.forward[i] or k.cross[i]~=region.cross[i]
          or k.altitude[i]~=region.height[i] then same=false;break end
      end
    end
    if same then
      areaRect=k.rectangle
      state.cachedBoundsHits=(state.cachedBoundsHits or 0)+1
    else
      areaRect=M.screenBounds(eyePos,rays,region,vw,vh)
      state.cachedBoundsMisses=(state.cachedBoundsMisses or 0)+1
      state.projectCache={rays=rays,width=vw,height=vh,
        center={region.center[1],region.center[2]},
        radii={region.radii[1],region.radii[2]},
        forward={region.forward[1],region.forward[2]},
        cross={region.cross[1],region.cross[2]},
        altitude={region.height[1],region.height[2]},rectangle=areaRect}
    end
  end
  local ok,res=pcall(function()
    if areaRect then
      if g.intersectScissor then g.intersectScissor(areaRect[1],areaRect[2],areaRect[3],areaRect[4])
      else g.setScissor(areaRect[1],areaRect[2],areaRect[3],areaRect[4]) end
    end
    g.setShader(sh);g.setBlendMode('alpha','alphamultiply');g.setColor(1,1,1,1)
    g.setDepthMode('lequal',false)
    local good=true
    good=send(sh,'eyePos',eyePos) and good
    good=send(sh,'rayBL',rays[1]) and good
    good=send(sh,'rayBR',rays[2]) and good
    good=send(sh,'rayTL',rays[3]) and good
    good=send(sh,'rayTR',rays[4]) and good
    good=send(sh,'stormCenter',region.center) and good
    good=send(sh,'stormForward',region.forward) and good
    good=send(sh,'stormCross',region.cross) and good
    good=send(sh,'stormRadii',region.radii) and good
    good=send(sh,'stormHeight',region.height) and good
    good=send(sh,'stormTint',tint) and good
    good=send(sh,'stormPhase',region.phase) and good
    good=send(sh,'stormTime',tonumber(worldTime) or 0) and good
    good=send(sh,'stormAlpha',max(0,min(1,alpha or 0))) and good
    good=send(sh,'stormKind',(owner.kind=='rain') and 0 or ((owner.kind=='blizzard') and 2 or 1)) and good
    good=send(sh,'updraftAlong',region.coldFront and .42 or -.08) and good
    good=send(sh,'farPlane',max(120,farPlane or 900)) and good
    good=send(sh,'s269ProbeMode',M._S269ProbeMode==1 and 1 or 0) and good
    if not good then return false end
    g.draw(state.mesh)
    return true
  end)
  -- Restore every presentation attribute even when GLSL upload/draw fails.
  pcall(g.setShader,prevSh);pcall(g.setBlendMode,oldBlend,oldAlpha)
  pcall(g.setDepthMode,depthMode,depthWrite);pcall(g.setColor,r,gc,b,ac)
  if g.setScissor then
    if scissorWasActive then pcall(g.setScissor,savedScissor[1],savedScissor[2],savedScissor[3],savedScissor[4])
    else pcall(g.setScissor) end
  end
  if areaRect then
    state.lastScissor={areaRect[1],areaRect[2],areaRect[3],areaRect[4]}
    state.scissorDraws=state.scissorDraws+1
    state.scissorPixels=state.scissorPixels+areaRect[3]*areaRect[4]
    state.scissorAreaSamples=state.scissorAreaSamples+math.max(1,(vw or 1)*(vh or 1))
  else state.scissorFallback=state.scissorFallback+1 end
  if not ok or res~=true then state.reason=tostring(ok and 'uniform upload refused' or res);return false end
  state.draws=state.draws+1;return true
end
function M.status() return {failed=state.failed,reason=state.reason,draws=state.draws,skips=state.skips,scissorDraws=state.scissorDraws,scissorFallback=state.scissorFallback,scissorPixels=state.scissorPixels,scissorAreaSamples=state.scissorAreaSamples,lastScissor=state.lastScissor,rayCacheHits=rayCache.hits,rayCacheMisses=rayCache.misses,boundsCacheHits=state.cachedBoundsHits or 0,boundsCacheMisses=state.cachedBoundsMisses or 0} end
function M.shaderSource() return SHADER end
return M
