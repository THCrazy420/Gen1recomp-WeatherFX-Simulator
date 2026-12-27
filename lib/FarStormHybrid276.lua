-- Weather FX S276 / 8.5.7-dev.170 PRIVATE RESEARCH OFF: storm-source-owned projected hydrometeor sprites.
-- S274 original world-ray extinction and corrected projected scissor are retained byte-for-byte.
-- This is NOT a full-screen camera precipitation overlay: the persistent StormCell owns
-- every X/Z/Y coordinate, particle instance, position, lifetime, density, and wind.
-- The native scene depth still tests the horizon receiver and these distant details.
local V = ...
local Base = V.require('FarStormBounds274')
local M = {_S269ProbeMode=0,_S276DisableDetail=false}
local abs,min,max,sqrt,sin,cos,floor,pi=math.abs,math.min,math.max,math.sqrt,math.sin,math.cos,math.floor,math.pi
local state={draws=0,baseDraws=0,details=0,projected=0,sourceSamples=0,skips=0,failed=false,reason=nil,shader=nil,maskOnly=0}
local FMT={{'VertexPosition','float',2},{'VertexTexCoord','float',2},{'VertexColor','byte',4}}
local DETAIL_SHADER=[[
varying vec2 localParticle;
#ifdef VERTEX
vec4 position(mat4 transform_projection,vec4 vertex_position){
 localParticle=VertexTexCoord.xy;
 return vec4(vertex_position.xy,0.99945,1.0);
}
#endif
#ifdef PIXEL
vec4 effect(vec4 color,Image tex,vec2 tc,vec2 sc){
 vec2 d=localParticle*2.0-1.0;
 float radius=length(d);
 // Actual lit flakes or tapered falling streaks, not square geometry.
 float edge=1.0-smoothstep(.47,1.0,radius);
 float core=1.0-smoothstep(.04,.39,radius);
 return vec4(color.rgb,color.a*edge*(.72+.28*core));
}
#endif
]]
local function fract(x) return x-floor(x) end
local function hash(i,seed)
 return fract(sin(i*127.17+seed*0.0113)*43758.5453)
end
local function cross(a,b) return {a[2]*b[3]-a[3]*b[2],a[3]*b[1]-a[1]*b[3],a[1]*b[2]-a[2]*b[1]} end
local function dot(a,b) return a[1]*b[1]+a[2]*b[2]+a[3]*b[3] end
-- Invert the EXACT same bilinear native receiver rays as S274 (not the
-- camera VP: its screen-Y convention previously clipped genuine precipitation).
function M.project(eye,rays,wp,width,height)
 if not (eye and rays and rays[1] and rays[2] and rays[3] and rays[4] and wp) then return nil end
 local bl,br,tl,tr=rays[1],rays[2],rays[3],rays[4]
 local d={wp[1]-eye[1],wp[2]-eye[2],wp[3]-eye[3]}
 local distance=sqrt(dot(d,d)); if distance<1e-6 then return nil end
 for k=1,3 do d[k]=d[k]/distance end
 local forward={};for k=1,3 do forward[k]=.25*(bl[k]+br[k]+tl[k]+tr[k]) end
 if dot(forward,d)<.01 then return nil end
 local du,dv,dc={},{},{}
 for k=1,3 do du[k]=br[k]-bl[k];dv[k]=tl[k]-bl[k];dc[k]=bl[k]-br[k]-tl[k]+tr[k] end
 local u,v=.5,.5
 for n=1,9 do
  local ray,ux,vy={},{},{}
  for k=1,3 do
   ray[k]=bl[k]+du[k]*u+dv[k]*v+dc[k]*u*v
   ux[k]=du[k]+dc[k]*v;vy[k]=dv[k]+dc[k]*u
  end
  local e=cross(ray,d);local ju,jv=cross(ux,d),cross(vy,d)
  local a,b,c=dot(ju,ju),dot(ju,jv),dot(jv,jv)
  local determinant=a*c-b*b
  if determinant<1e-12 then return nil end
  local hu,hv=dot(ju,e),dot(jv,e)
  local duv=(hu*c-hv*b)/determinant
  local dvv=(hv*a-hu*b)/determinant
  u=u-duv;v=v-dvv
  if u< -3 or u>4 or v< -3 or v>4 then return nil end
  if abs(duv)+abs(dvv)<1e-6 then break end
 end
 if u<0 or u>1 or v<0 or v>1 then return nil end
 local check={}
 for k=1,3 do check[k]=bl[k]+du[k]*u+dv[k]*v+dc[k]*u*v end
 local er=cross(check,d)
 if sqrt(dot(er,er))/max(1e-8,sqrt(dot(check,check)))>.0015 then return nil end
 return u*width,v*height,distance
end
local function ensure()
 if state.failed then return false end
 if state.shader then return true end
 local g=love and love.graphics
 if not(g and g.newMesh and g.newShader) then state.reason='graphics unavailable';return false end
 local ok,sh=pcall(g.newShader,DETAIL_SHADER)
 if not ok or not sh then state.failed=true;state.reason='native S276 sprite shader: '..tostring(sh);return false end
 state.shader=sh
 return true
end
local function vertex(vertices,x,y,u,v,red,green,blue,alpha)
 vertices[#vertices+1]={x,y,u,v,red,green,blue,alpha}
end
local function quad(vertices,x,y,rx,ry,rgb,alpha,tilt)
 local w1,w2=-rx,rx
 local skew=tilt or 0
 local r,g,b=rgb[1],rgb[2],rgb[3]
 -- Native LÖVE raw receiver uses Y down in this untransformed NDC mesh.
 -- The S274 scissor world slab is also pixel y=v*height. Both must match.
 local x0,x1=x+w1,x+w2
 local y0,y1=y-ry,y+ry
 vertex(vertices,x0-skew,y0,0,0,r,g,b,alpha)
 vertex(vertices,x1-skew,y0,1,0,r,g,b,alpha)
 vertex(vertices,x1+skew,y1,1,1,r,g,b,alpha)
 vertex(vertices,x0-skew,y0,0,0,r,g,b,alpha)
 vertex(vertices,x1+skew,y1,1,1,r,g,b,alpha)
 vertex(vertices,x0+skew,y1,0,1,r,g,b,alpha)
end
function M.generate(region,eye,rays,vw,vh,kind,alpha,worldTime,farPlane,ownerId)
 local vertices={}
 local bounds=Base.screenBounds(eye,rays,region,vw,vh)
 if not bounds or bounds[3]<=0 or bounds[4]<=0 then return vertices,0,0 end
 local xmin,ymin,xmax,ymax=bounds[1],bounds[2],bounds[1]+bounds[3],bounds[2]+bounds[4]
 local c,f,x,r,y=region.center,region.forward,region.cross,region.radii,region.height
 if not (c and f and x and r and y) then return vertices,0,0 end
 local snow=kind~='rain'
 local dcx,dcz=c[1]-eye[1],c[2]-eye[3]
 local centerDistance=sqrt(dcx*dcx+dcz*dcz)
 local maxSprites=snow and (centerDistance>3500 and 86 or 156) or (centerDistance>3500 and 100 or 200)
 local candidates=snow and 2800 or 2100
 local yspan=max(10,y[2]-y[1]);local stormSeed=tonumber(ownerId) or (region.phase or 1)*317.0
 local time=tonumber(worldTime) or 0
 local accepted=0;local projected=0
 for i=1,candidates do
  local angle=2*pi*hash(i*1.37,stormSeed*.17)
  local rr=sqrt(hash(i*1.79+19.1,stormSeed*.19))*.965
  local u,v=rr*cos(angle),rr*sin(angle)
  -- A moving, irregular shower footprint. This *rejects particles* outside
  -- the storm; it does not add floating weather outside the source region.
  local lane=.5+.5*sin(u*7.1+v*3.3+region.phase)
  local gust=.5+.5*sin(v*12.2+u*4.9+region.phase*.24)
  local population=snow and (.43+.31*lane+.21*gust) or (.23+.61*lane+.16*gust)
  if hash(i*2.11+13.6,stormSeed*.37)<population then
   local radialX,radialZ=u*r[1],v*r[2]
   local wx=c[1]+f[1]*radialX+x[1]*radialZ
   local wz=c[2]+f[2]*radialX+x[2]*radialZ
   local speed=(snow and 5.6 or 36)*(0.67+hash(i*4.21,stormSeed*.43)*.67)
   local naturalY=hash(i*7.73+3.1,stormSeed*.21)*yspan
   local wy=y[1]+((naturalY-speed*time)%yspan)
   -- Independent wind sway tied to the owner and time; small relative to
   -- precipitation footprint, with no camera-space translation.
   local wind=sin(time*.13+i*3.11)*min(r[2]*.012,7)
   wx=wx+x[1]*wind;wz=wz+x[2]*wind
   local sx,sy,distance=M.project(eye,rays,{wx,wy,wz},vw,vh)
   if sx and sy and distance>max(320,(farPlane or 900)*.78) and distance<9400 then
    projected=projected+1
    local farD=min(1,max(0,(distance-1200)/3300))
    -- Angular sprite LoD. Min size is anti-aliased readability of tiny real
    -- ice crystals; actual storm density/footprint remains physical.
    local size= snow and (.92+.50*(1-farD)+.58*hash(i*.7,stormSeed*.97))
                       or (.75+.20*hash(i*.7,stormSeed*.97))
    local rPx=(snow and size or size*.72)
    local hPx=snow and size or (3.2+3.6*(1-farD)+3.3*hash(i*3.7,stormSeed*.73))
    local opacity= max(0,min(.80,(snow and .18 or .24)+sqrt(max(0,alpha or 0))*(snow and .54 or .48)))
    opacity=opacity*(.62+.38*hash(i*6.3,stormSeed*.22))
    -- Bound sprite endpoints to the physical prism projection; no extension
    -- beyond its ceiling/ground or beyond near-weather handoff.
    if (sx-rPx)>=xmin and (sx+rPx)<=xmax and (sy-hPx)>=ymin and (sy+hPx)<=ymax then
     local light=hash(i*5.33,stormSeed*.61)
     local rgb=snow and (light<.25 and {164,185,207} or {229,240,252})
                    or (light<.09 and {141,177,205} or {41,71,104})
     local ndcx=2*sx/vw-1;local ndcy=2*sy/vh-1
     local skew=snow and 0 or (.4+hash(i*1.19,stormSeed*.73))*.9*2/vw
     quad(vertices,ndcx,ndcy,rPx*2/vw,hPx*2/vh,rgb,floor(opacity*255),skew)
     accepted=accepted+1
     if accepted>=maxSprites then break end
    end
   end
  end
 end
 return vertices,accepted,projected
end
local function drawDetail(Voxel3D,owner,region,farPlane,alpha,time)
 if not ensure() then return false end
 local g=love.graphics
 local eye=Voxel3D.eye;local eyePos={eye[1],eye[2],eye[3]}
 local rays=Base.rays(Voxel3D.vp,eyePos)
 if not rays then state.skips=state.skips+1;return false end
 local canvas=g.getCanvas and g.getCanvas() or nil
 local width,height
 if canvas and canvas.getDimensions then width,height=canvas:getDimensions() end
 if not width then width,height=g.getDimensions() end
 local verts,count,projected=M.generate(region,eyePos,rays,width,height,owner.kind,alpha,time,farPlane,owner.id)
 state.sourceSamples=state.sourceSamples+(owner.kind=='rain' and 2100 or 2800)
 state.projected=state.projected+projected
 if count==0 then state.skips=state.skips+1;return true end
 local ok,mesh=pcall(g.newMesh,FMT,verts,'triangles','stream')
 if not ok or not mesh then state.failed=true;state.reason='native snow/rain detail mesh: '..tostring(mesh);return false end
 local previous=g.getShader and g.getShader() or nil
 local blend,alphaBlend='alpha','alphamultiply'
 if g.getBlendMode then blend,alphaBlend=g.getBlendMode() end
 local depth,write='lequal',true
 if g.getDepthMode then depth,write=g.getDepthMode() end
 local cr,cg,cb,ca=1,1,1,1
 if g.getColor then cr,cg,cb,ca=g.getColor() end
 local success,errorMsg=pcall(function()
  g.setShader(state.shader);g.setBlendMode('alpha','alphamultiply')
  g.setDepthMode('lequal',false);g.setColor(1,1,1,1)
  g.draw(mesh)
 end)
 pcall(g.setShader,previous);pcall(g.setBlendMode,blend,alphaBlend)
 pcall(g.setDepthMode,depth,write);pcall(g.setColor,cr,cg,cb,ca)
 if not success then state.failed=true;state.reason=tostring(errorMsg);return false end
 state.details=state.details+count
 return true
end
function M.draw(Voxel3D,owner,region,farPlane,tint,alpha,worldTime)
 Base._S269ProbeMode=M._S269ProbeMode
 local result=Base.draw(Voxel3D,owner,region,farPlane,tint,alpha,worldTime)
 if not result then state.skips=state.skips+1;return false end
 state.baseDraws=state.baseDraws+1
 if M._S269ProbeMode==1 or M._S276DisableDetail then state.maskOnly=state.maskOnly+1;state.draws=state.draws+1;return true end
 -- The original S274 bounded optical receiver is the fallback if this optional
 -- detail layer cannot draw. It does not disable the other weather renderer.
 drawDetail(Voxel3D,owner,region,farPlane,alpha,worldTime)
 state.draws=state.draws+1
 return true
end
function M.status()
 local base=Base.status()
 return {draws=state.draws,baseDraws=state.baseDraws,details=state.details,projected=state.projected,
  sourceSamples=state.sourceSamples,skips=state.skips,failed=state.failed,reason=state.reason,
  bounded=base.scissorDraws,baselineReason=base.reason,baselineFailed=base.failed}
end
function M.shaderSource() return DETAIL_SHADER end
return M
