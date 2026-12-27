-- Weather FX S277 / 8.5.7-dev.171: conservatively cull only WEATHER RENDER submissions.
-- Actual native VP rays define the view; 15 degree horizontal + vertical guard
-- bands surround its full frustum. GPU/assets and persistent StormCell identities
-- remain warm, updated and unchanged while their geometry is outside this band.
-- Never infer viewing direction from a player/focus anchor. Failure is VISIBLE.
local V=...
local M={MARGIN_DEGREES=15}
local sqrt,abs,max,min,atan,tan=math.sqrt,math.abs,math.max,math.min,math.atan,math.tan
local pi=math.pi
-- S279: fail OPEN when a transient camera VP or storm descriptor is nonfinite.
local function finite(v)
 return type(v)=='number' and v==v and v>-math.huge and v<math.huge
end
local function finite3(v)
 return type(v)=='table' and finite(v[1]) and finite(v[2]) and finite(v[3])
end
local function finiteOptional(v)
 local n=tonumber(v)
 return n==nil or finite(n)
end
local function dot(a,b) return a[1]*b[1]+a[2]*b[2]+a[3]*b[3] end
local function norm(a)
 if not finite3(a) then return nil end
 local l=sqrt(dot(a,a));if not finite(l) or l<1e-8 then return nil end
 return {a[1]/l,a[2]/l,a[3]/l}
end
local function orthogonalize(a,b)
 local d=dot(a,b);return norm({a[1]-b[1]*d,a[2]-b[2]*d,a[3]-b[3]*d})
end
local function records() return {tested=0,visible=0,culled=0,clouds=0,volumes=0,stormReceivers=0} end
M._stats=records()
-- Exposed so correctness can be tested independently of the host/renderer.
function M.fromRays(eye,rays,margin)
 if not finite3(eye) or type(rays)~='table' then return nil end
 for i=1,4 do if not finite3(rays[i]) then return nil end end
 local bl,br,tl,tr=rays[1],rays[2],rays[3],rays[4]
 local f=norm({bl[1]+br[1]+tl[1]+tr[1],bl[2]+br[2]+tl[2]+tr[2],bl[3]+br[3]+tl[3]+tr[3]})
 if not f then return nil end
 local r=orthogonalize({br[1]+tr[1]-bl[1]-tl[1],br[2]+tr[2]-bl[2]-tl[2],br[3]+tr[3]-bl[3]-tl[3]},f)
 if not r then return nil end
 local up=orthogonalize({tl[1]+tr[1]-bl[1]-br[1],tl[2]+tr[2]-bl[2]-br[2],tl[3]+tr[3]-bl[3]-br[3]},f)
 if not up then return nil end
 up=orthogonalize(up,r)
 if not up then return nil end
 local h,v=0,0
 for i=1,4 do
  local a=norm(rays[i]);if not a then return nil end
  local x,y,z=dot(a,r),dot(a,up),dot(a,f)
  if z<0.05 then return nil end -- degenerate/inverted matrix: never cull
  h=max(h,atan(abs(x)/max(1e-8,z)))
  v=max(v,atan(abs(y)/max(1e-8,z)))
 end
 local guard=max(0,min(30,tonumber(margin) or M.MARGIN_DEGREES))*pi/180
 local hMax=min(pi*.495,h+guard);local vMax=min(pi*.495,v+guard)
 local tanH,tanV=tan(hMax),tan(vMax)
 if not(finite(tanH) and finite(tanV)) then return nil end
 -- Same S277 angular planes; hoist invariant normal lengths once per VP.
 return {eye={eye[1],eye[2],eye[3]},forward=f,right=r,up=up,
  tanH=tanH,tanV=tanV,planePadH=sqrt(1+tanH*tanH),planePadV=sqrt(1+tanV*tanV),
  hFov=h,vFov=v,marginDegrees=guard*180/pi}
end
function M.beginFrame(voxel)
 M._stats=records()
 if not(voxel and voxel.eye and voxel.vp) then return nil end
 local F=V.require and V.require('FarStormBounds274')
 if not(F and F.rays) then return nil end
 local ok,rays=pcall(F.rays,voxel.vp,{voxel.eye[1],voxel.eye[2],voxel.eye[3]})
 if not ok then return nil end
 return M.fromRays(voxel.eye,rays,M.MARGIN_DEGREES)
end
-- A sphere cannot be culled unless ALL its points lie outside at least one
-- expanded frustum plane. Unlike a centre-angle test, this keeps huge cloud
-- banks, crossing anvils and storms enveloping the eye visible at frame edges.
function M.sphere(ctx,x,y,z,radius,group)
 if not ctx then return true end
 x,y,z=tonumber(x),tonumber(y),tonumber(z)
 if not(finite(x) and finite(y) and finite(z) and finiteOptional(radius)) then return true end
 if not(ctx.eye and finite3(ctx.eye) and finite(ctx.tanH) and finite(ctx.tanV)) then return true end
 local s=max(0,tonumber(radius) or 0)
 local eye=ctx.eye
 local dx,dy,dz=x-eye[1],y-eye[2],z-eye[3]
 local forward=ctx.forward;local right=ctx.right;local up=ctx.up
 local dep=dx*forward[1]+dy*forward[2]+dz*forward[3]
 local side=abs(dx*right[1]+dy*right[2]+dz*right[3])
 local elev=abs(dx*up[1]+dy*up[2]+dz*up[3])
 -- Plane paddings identical to S277; fallback supports manual older contexts.
 local padH=ctx.planePadH or sqrt(1+ctx.tanH*ctx.tanH)
 local padV=ctx.planePadV or sqrt(1+ctx.tanV*ctx.tanV)
 local visible=(dep>=-s) and
   (side<=dep*ctx.tanH+s*padH) and
   (elev<=dep*ctx.tanV+s*padV)
 local st=M._stats;st.tested=st.tested+1
 if visible then st.visible=st.visible+1 else st.culled=st.culled+1 end
 if group then st[group]=(st[group] or 0)+1 end
 return visible
end
-- Late test for a single world-owned ambient volume. The shader rejects
-- rays outside this final box before either age can contribute. Require
-- both the 15-degree guarded sphere and a separating VP plane. Never use
-- an approximate descriptor, near/far cut, player heading or sun shadow.
local function separated(m,i,sign,x,y,z,hx,hy,hz)
 local a=m[13]+sign*m[i]
 local b=m[14]+sign*m[i+1]
 local c=m[15]+sign*m[i+2]
 local d=m[16]+sign*m[i+3]
 local high=a*x+b*y+c*z+d+abs(a)*hx+abs(b)*hy+abs(c)*hz
 return finite(high) and high<-.01
end
local eligible675={[0]='stratus',[1]='altostratus',[3]='cirrostratus',[4]='cumulus',
 [5]='stratocumulus',[6]='altocumulus',[7]='cirrocumulus',[8]='cirrus'}
function M.outside675(ctx,m,eye,center,extent,r,mode)
 if type(ctx)~='table' or not finite(ctx.marginDegrees) or ctx.marginDegrees<14.99
    or not finite3(ctx.eye) or not finite3(ctx.forward) or not finite3(ctx.right) or not finite3(ctx.up)
    or not finite(ctx.tanH) or ctx.tanH<=0 or not finite(ctx.tanV) or ctx.tanV<=0
    or (ctx.planePadH~=nil and (not finite(ctx.planePadH) or ctx.planePadH<1))
    or (ctx.planePadV~=nil and (not finite(ctx.planePadV) or ctx.planePadV<1))
    or not finite3(eye) or not finite3(center) or not finite3(extent)
    or type(m)~='table' or type(r)~='table' or r.front or r.n~=1 or r._detachedWispOnly or r._S209CuBank
    or (r.members~=nil and (type(r.members)~='table' or r.members[2]~=nil or #r.members>1))
    or r._s649FragmentOnly or not eligible675[mode] or r.family~=eligible675[mode] then return false end
 local member=r._S136CuOwner or (r.members and r.members[1])
 if type(member)~='table' then return false end
 local owner=member._s559Owner
 if type(owner)~='table' or type(owner.id)~='string' or member._frontCloud or owner.family~=r.family then return false end
 -- Regional Sc may place an older tile after getPair. Only the compact,
 -- individually owned route has its final transform at this point.
 if mode==4 then
  if not r._S136CuOwner or r.key~=owner.id then return false end
 elseif not r._S415StableOwner or (mode==5 and not r._s640ScOwner)
     or r.key~=r.family..':s561:'..owner.id then return false end
 local x,y,z=center[1],center[2],center[3]
 local hx,hy,hz=extent[1],extent[2],extent[3]
 if hx<=0 or hy<=0 or hz<=0 then return false end
 for i=1,16 do if not finite(m[i]) then return false end end
 -- The view uniforms and the clip matrix must describe the same eye.
 for i=1,3 do
  if ctx.eye[i]~=eye[i] then return false end
  local j=i==3 and 13 or i*4-3
  if abs(m[j]*eye[1]+m[j+1]*eye[2]+m[j+2]*eye[3]+m[j+3])>.01 then return false end
 end
 -- Cover the legacy ray direction epsilon, world-coordinate rounding
 -- and the two-pixel carrier guard well before the visible boundary.
 local pad=2+.002*(abs(x-eye[1])+abs(y-eye[2])+abs(z-eye[3])+hx+hy+hz)
 hx,hy,hz=hx+pad,hy+pad,hz+pad
 if not (separated(m,1,1,x,y,z,hx,hy,hz) or separated(m,1,-1,x,y,z,hx,hy,hz)
   or separated(m,5,1,x,y,z,hx,hy,hz) or separated(m,5,-1,x,y,z,hx,hy,hz)) then return false end
 return not M.sphere(ctx,x,y,z,sqrt(hx*hx+hy*hy+hz*hz),'volumes')
end
-- Presentation-only envelope: 3D cloud descriptors are still fully produced.
function M.descriptor(ctx,c)
 if not ctx then return true end
 if not c then return true end
 local cx,cy,cz=tonumber(c.cx),tonumber(c.cy),tonumber(c.cz)
 if not(finite(cx) and finite(cy) and finite(cz)) then return true end
 if not(finiteOptional(c.spanX) and finiteOptional(c.spanY) and finiteOptional(c.spanZ)) then return true end
 local sx=max(30,tonumber(c.spanX) or 90)
 local sy=max(16,tonumber(c.spanY) or 36)
 local sz=max(30,tonumber(c.spanZ) or 90)
 local rr=sqrt(sx*sx+sy*sy+sz*sz)*1.32+40
 if c.farProxy then rr=rr*1.15 end
 return M.sphere(ctx,cx,cy,cz,rr,'clouds')
end
-- Cloud shader's authored oriented front prism can be much bigger than its
-- descriptor bounding box. Prefer grossly conservative radii over edge pop.
function M.volume(ctx,r)
 if not ctx then return true end
 if not r then return true end
 local x,z=tonumber(r.cx),tonumber(r.cz)
 if not(finite(x) and finite(z)) then return true end
 -- Uncertain projected envelopes MUST NOT turn an owned storm invisible.
 for _,field in ipairs({'cy','lowBase','stormTop','minY','maxY','halfX','halfZ',
   'crossHalf','alongHalf','physicalCross','physicalAlong','halfY','flankX','flankZ'}) do
   if not finiteOptional(r[field]) then return true end
 end
 local y=tonumber(r.cy) or 0
 local low,high=tonumber(r.lowBase),tonumber(r.stormTop)
 local minY,maxY=tonumber(r.minY),tonumber(r.maxY)
 if low and high and high>low then y=(low+high)*.5
 elseif minY and maxY and maxY>minY then y=(minY+maxY)*.5 end
 local hx=max(90,tonumber(r.halfX) or 0,(tonumber(r.crossHalf) or 0)*1.40,(tonumber(r.physicalCross) or 0)*.82)
 local hz=max(90,tonumber(r.halfZ) or 0,(tonumber(r.alongHalf) or 0)*1.40,(tonumber(r.physicalAlong) or 0)*.82)
 local hy=max(90,(tonumber(r.halfY) or 0)*1.5,
  (low and high and high>low) and (high-low)*.75 or 0,
  (minY and maxY and maxY>minY) and (maxY-minY)*.75 or 0)
 -- Guarantee any downwind detached flanks and outflow stay enclosed.
 local fx,fz=tonumber(r.flankX),tonumber(r.flankZ)
 if fx and fz then hx=max(hx,abs(fx-x)+180);hz=max(hz,abs(fz-z)+180) end
 local radius=sqrt(hx*hx+hy*hy+hz*hz)*1.28+65
 return M.sphere(ctx,x,y,z,radius,'volumes')
end
function M.storm(ctx,region)
 if not ctx then return true end
 if not(region and region.center and region.radii and region.height) then return true end
 local x,z=tonumber(region.center[1]),tonumber(region.center[2])
 local lo,hi=tonumber(region.height[1]),tonumber(region.height[2])
 if not(finite(x) and finite(z) and finite(lo) and finite(hi)) then return true end
 if not(finiteOptional(region.radii[1]) and finiteOptional(region.radii[2])) then return true end
 local a=max(1,tonumber(region.radii[1]) or 1)
 local b=max(1,tonumber(region.radii[2]) or 1)
 return M.sphere(ctx,x,(hi+lo)*.5,z,sqrt(a*a+b*b+((hi-lo)*.5)^2)*1.12+22,'stormReceivers')
end
function M.status()
 local out={};for k,v in pairs(M._stats) do out[k]=v end
 out.guardDegrees=M.MARGIN_DEGREES
 return out
end
return M
