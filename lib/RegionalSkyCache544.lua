-- Upper-hemisphere sky visibility in the actual registered, finite cloud field.
-- The raster copies the generated-source path at grid nodes. Source textures
-- remain owned by the original volume generator. All cache work is opt-in.
local M={}
local floor,ceil,abs,min,max,exp=math.floor,math.ceil,math.abs,math.min,math.max,math.exp
local spacing={32,8,32}
local maxOwners,maxNodes=12,180000
local knot0,knotStep=0.0175*0.92*0.70,0.0175*0.92*0.10
local generation,requests,cancellations,promotions,ticks=0,0,0,0,0
local sampler,active,job,rejected,problem
local clock=(love and love.timer and love.timer.getTime) or os.clock
local function release(p)
  if p and p.release then pcall(p.release,p) end
end
local function dropJob()
  if not job then return end
  release(job.target);release(job.image);release(job.unpublished)
  for _,im in ipairs(job.slices or {}) do release(im) end
  job=nil
end
local function retire()
  if active then release(active.texture);active=nil end
  if job then cancellations=cancellations+1;dropJob() end
end
function M.reset()
  retire();release(sampler);sampler=nil;rejected=nil;problem=nil
end
local function vector(t,n,positive)
  if type(t)~='table' then return nil end
  local out={}
  for i=1,n do
    local v=t[i]
    if type(v)~='number' or v~=v or abs(v)>1e9 or (positive and v<=0) then return nil end
    out[i]=v
  end
  return out
end
local function collect(owners)
  if type(owners)~='table' or #owners<1 or #owners>maxOwners then return end
  local out,seen={},{}
  for _,o in ipairs(owners) do
    local e=o.entry
    if not e or not e.recipe or not e.recipe._s542Anchored or e.state~='ready'
      or not e.textureA or not e.textureB or not e.owner or seen[e.owner] then return end
    local r={entry=e,owner=e.owner,a=e.textureA,b=e.textureB,center=vector(o.center,3),
      extent=vector(o.extent,3,true),shape=vector(o.shape,4),envelope=vector(o.envelope,2),
      dissolve=vector(o.dissolve,3),mix=o.mix,feather=o.feather}
    if not (r.center and r.extent and r.shape and r.envelope and r.dissolve) or
      type(r.mix)~='number' or not (r.mix>=0 and r.mix<=1) or
      not (r.feather==0 or r.feather==1 or r.feather==2) then return end
    seen[r.owner]=true;out[#out+1]=r
  end
  table.sort(out,function(a,b) return a.owner<b.owner end)
  return out
end
-- Input compatibility is tested against the build snapshot, not the preceding
-- frame. A sequence of small updates can never accumulate unlimited stale error.
local function compatible(initial,now)
  if #initial~=#now then return false end
  local shift={}
  for k=1,3 do shift[k]=now[1].center[k]-initial[1].center[k] end
  for i,a in ipairs(initial) do
    local b=now[i]
    if b.entry~=a.entry or b.a~=a.a or b.b~=a.b or b.owner~=a.owner or
       b.feather~=a.feather or abs(a.mix-b.mix)>.008 then return false end
    for k=1,3 do
      if abs(a.extent[k]-b.extent[k])>.10 or abs(b.center[k]-a.center[k]-shift[k])>.10
        or abs(b.dissolve[k]-a.dissolve[k])>.001 then return false end
    end
    for k=1,4 do if abs(a.shape[k]-b.shape[k])>.001 then return false end end
    if abs(a.envelope[1]-b.envelope[1])>.003 or abs(a.envelope[2]-b.envelope[2])>.001 then return false end
  end
  return true,shift
end
-- Target and source axes in this 2D raster are X, (Z + Y * Zcount).
local densityProgram=[[
#pragma language glsl3
uniform VolumeImage ageA,ageB;
uniform vec3 ownerCenter,ownerExtent,gridOrigin,gridSpacing;
uniform float nz,ageBlend,feather;
uniform vec4 lifeShape;
uniform vec2 lifeEnvelope;
uniform vec3 dissolve;
vec4 effect(vec4 color,Image unused,vec2 coord,vec2 screen) {
  vec2 p=floor(screen);
  vec3 xyz=vec3(p.x,floor(p.y/nz),mod(p.y,nz));
  vec3 uv=(gridOrigin+gridSpacing*xyz-ownerCenter)/(2.0*ownerExtent)+0.5;
  if(any(lessThan(uv,vec3(0.0))) || any(greaterThan(uv,vec3(1.0)))) return vec4(0);
  vec3 s=uv;
  if(lifeShape.x<0.999 || lifeShape.y<0.999 || abs(lifeShape.z)+abs(lifeShape.w)>0.0001) {
    float top=smoothstep(0.22,0.86,uv.y);
    s=vec3(0.5,0.37,0.5)+(uv-vec3(0.5,0.37,0.5))/max(vec3(0.2),lifeShape.xyx);
    s.xz-=lifeShape.zw*top;
  }
  if(any(lessThan(s,vec3(0.0))) || any(greaterThan(s,vec3(1.0)))) return vec4(0);
  float r=mix(Texel(ageA,s.xzy).r,Texel(ageB,s.xzy).r,ageBlend);
  if(feather>1.5) r=0.0;
  else if(feather>0.5) {
    vec3 d=min(s,1.0-s);
    r*=smoothstep(0.018,0.130,min(d.x,d.z))*smoothstep(0.024,0.155,d.y);
  }
  if(dissolve.x>0.0001) {
    float n=sin(dot(s,vec3(15.1,9.3,12.7))+dissolve.z)*sin(dot(s,vec3(-7.9,16.3,11.1))-dissolve.z*0.63);
    r=max(0.0,r-dissolve.x*(0.028+0.12*smoothstep(-0.24,0.62,n)*(0.40+0.60*dissolve.y)));
  }
  return vec4(clamp(max(0.0,r-lifeEnvelope.y)*lifeEnvelope.x,0.0,1.0),0,0,1);
}]]
local function raster(j,first,last)
  local g=love.graphics
  if not sampler then sampler=g.newShader(densityProgram) end
  if not j.target then
    j.target=g.newCanvas(j.dims[1],j.dims[2]*j.dims[3],{format='r32f',readable=true,msaa=0,dpiscale=1})
  end
  g.push('all')
  local ok,err=xpcall(function()
    g.setCanvas(j.target);g.origin();g.setScissor();g.setDepthMode();g.setStencilTest()
    g.setMeshCullMode('none');g.setColorMask(true,true,true,true);g.setColor(1,1,1,1)
    if first==1 then g.clear(0,0,0,0) end
    g.setBlendMode('add','premultiplied');g.setShader(sampler)
    sampler:send('gridOrigin',j.base);sampler:send('gridSpacing',spacing);sampler:send('nz',j.dims[3])
    for i=first,last do
      local o=j.snapshot[i]
      sampler:send('ownerCenter',o.center);sampler:send('ownerExtent',o.extent)
      sampler:send('ageA',o.a);sampler:send('ageB',o.b);sampler:send('ageBlend',o.mix)
      sampler:send('lifeShape',o.shape);sampler:send('dissolve',o.dissolve)
      sampler:send('lifeEnvelope',o.envelope);sampler:send('feather',o.feather)
      g.rectangle('fill',0,0,j.dims[1],j.dims[2]*j.dims[3])
    end
    g.setCanvas()
  end,tostring)
  g.pop()
  if not ok then error(err) end
end
-- Four Gauss-Legendre zenith cosines on [0,1], eight staggered azimuths per ring.
local rings={{0.069431844202974,0.173927422568727},{0.330009478207572,0.326072577431273},
             {0.669990521792428,0.326072577431273},{0.930568155797026,0.173927422568727}}
local function sweep(j,rho,columns,values)
  local dims=j.dims
  local stride={1,dims[1]*dims[3],dims[1]}
  for ring,r in ipairs(rings) do
    local radius=math.sqrt(1-r[1]*r[1])
    for az=0,7 do
      local angle=math.pi/4*(az+((ring-1)%2)*.5)
      local d={math.cos(angle)*radius,r[1],math.sin(angle)*radius}
      local axis=1
      for k=2,3 do if abs(d[k]/spacing[k])>abs(d[axis]/spacing[axis]) then axis=k end end
      local u,v=axis%3+1,(axis+1)%3+1
      local ds=spacing[axis]/abs(d[axis])
      local du,dv=d[u]*ds/spacing[u],d[v]*ds/spacing[v]
      local ou,ov=floor(du),floor(dv)
      local fu,fv=du-ou,dv-ov
      local w00,w10=(1-fu)*(1-fv),fu*(1-fv)
      local w01,w11=(1-fu)*fv,fu*fv
      local sign=d[axis]>0 and 1 or -1
      local na,nu,nv=dims[axis],dims[u],dims[v]
      local sa,su,sv=stride[axis],stride[u],stride[v]
      local weight=r[2]/8
      local rowBudget=0
      for slab=0,na-1 do
        local a=sign==1 and na-1-slab or slab
        for z=0,nv-1 do
          local fvBound=dv>0 and (nv-1-z)/dv or (dv<0 and -z/dv or 1)
          for x=0,nu-1 do
            local id=a*sa+x*su+z*sv
            local col=0
            if slab>0 then
              local fuBound=du>0 and (nu-1-x)/du or (du<0 and -x/du or 1)
              local f=min(1,fuBound,fvBound)
              if f<1-1e-12 then
                col=.5*ds*f*rho[id]
              else
                local i,jj=min(nu-1,max(0,x+ou)),min(nv-1,max(0,z+ov))
                local p=(a+sign)*sa+i*su+jj*sv
                local x1=i<nu-1 and su or 0
                local z1=jj<nv-1 and sv or 0
                local p1,p2,p3=p+x1,p+z1,p+x1+z1
                local prev=w00*columns[p]+w10*columns[p1]+w01*columns[p2]+w11*columns[p3]
                local den=w00*rho[p]+w10*rho[p1]+w01*rho[p2]+w11*rho[p3]
                col=prev+.5*ds*(rho[id]+den)
              end
            end
            columns[id]=col
            local at=id*4
            local t=weight*exp(-knot0*col)
            local q=exp(-knotStep*col)
            values[at]=values[at]+t;t=t*q;values[at+1]=values[at+1]+t
            t=t*q;values[at+2]=values[at+2]+t;t=t*q;values[at+3]=values[at+3]+t
          end
          rowBudget=rowBudget+nu
          if rowBudget>=1024 then
            j.nodesThisTick=j.nodesThisTick+rowBudget;rowBudget=0
            if j.nodesThisTick>=65536 or clock()>=j.deadline then coroutine.yield() end
          end
        end
      end
      j.directions=(ring-1)*8+az+1
    end
  end
end
-- IEEE positive finite values in [0,1] -> binary16, round-to-nearest-even.
local function toHalf(x)
  if x<2^-14 then
    local v=x*2^24
    local i=floor(v);local f=v-i
    return i+((f>.5 or (f==.5 and i%2==1)) and 1 or 0)
  end
  local m,e=math.frexp(x)
  local v=m*2048
  local i=floor(v);local f=v-i
  return (e+13)*1024+i+((f>.5 or (f==.5 and i%2==1)) and 1 or 0)
end
-- The native mod sandbox exposes ordinary ImageData methods and Lua strings.
-- Read the red float32 raster numerically and emit prepacked little-endian half
-- knots. There is no native extension or foreign-function dependency.
local halfBytes={}
local function halfWord(x)
  local bits=toHalf(min(1,max(0,x)))
  local word=halfBytes[bits]
  if not word then
    word=string.char(bits%256,floor(bits/256));halfBytes[bits]=word
  end
  return word
end
local function checkpoint(j,amount)
  j.nodesThisTick=j.nodesThisTick+amount
  if j.nodesThisTick>=65536 or clock()>=j.deadline then coroutine.yield() end
end
local function build(j)
  for first=1,#j.snapshot,3 do
    raster(j,first,min(#j.snapshot,first+2));coroutine.yield()
  end
  j.stage='readback'
  j.image=j.target:newImageData();release(j.target);j.target=nil
  local rho,columns,values={},{},{}
  local width=j.dims[1]
  for i=0,j.nodes-1 do
    rho[i]=j.image:getPixel(i%width,floor(i/width))
    local at=i*4
    values[at],values[at+1],values[at+2],values[at+3]=0,0,0,0
    if i%1024==1023 then checkpoint(j,1024) end
  end
  release(j.image);j.image=nil
  coroutine.yield()
  j.stage='transport'
  sweep(j,rho,columns,values)
  j.stage='upload'
  local layerN=j.dims[1]*j.dims[3]
  local words={}
  j.slices={}
  for y=0,j.dims[2]-1 do
    for i=0,layerN*4-1 do
      words[i+1]=halfWord(values[y*layerN*4+i])
      if i%2048==2047 then checkpoint(j,2048) end
    end
    j.slices[#j.slices+1]=love.image.newImageData(j.dims[1],j.dims[3],'rgba16f',table.concat(words))
    if clock()>=j.deadline then coroutine.yield() end
  end
  j.unpublished=love.graphics.newVolumeImage(j.slices,{linear=true,mipmaps=false})
  j.unpublished:setFilter('linear','linear');j.unpublished:setWrap('clamp','clamp','clamp')
  for _,im in ipairs(j.slices) do release(im) end
  j.slices={}
end
local function start(snapshot)
  local lo={math.huge,math.huge,math.huge}
  local hi={-math.huge,-math.huge,-math.huge}
  local dims,base={},{}
  local entries={}
  for _,o in ipairs(snapshot) do
    entries[o.entry]=true
    for k=1,3 do
      lo[k]=min(lo[k],o.center[k]-o.extent[k]);hi[k]=max(hi[k],o.center[k]+o.extent[k])
    end
  end
  for k=1,3 do
    base[k]=floor(lo[k]/spacing[k])*spacing[k]
    dims[k]=ceil(hi[k]/spacing[k])-floor(lo[k]/spacing[k])+1
  end
  local cells=dims[1]*dims[2]*dims[3]
  assert(cells<=maxNodes,'regional envelope exceeds bounded cache capacity')
  requests=requests+1;generation=generation+1
  local j={stage='raster',snapshot=snapshot,base=base,origin={base[1],base[2],base[3]},
    spacing={spacing[1],spacing[2],spacing[3]},dims=dims,nodes=cells,ownerEntries=entries,
    generation=generation,directions=0,workTicks=0,workSeconds=0,maxTickSeconds=0}
  j.co=coroutine.create(function() build(j) end)
  return j
end
function M.pump()
  local j=job
  if not j then return active end
  local t=clock()
  j.deadline=t+.003;j.nodesThisTick=0;j.workTicks=j.workTicks+1;ticks=ticks+1
  local ok,err=coroutine.resume(j.co)
  local elapsed=clock()-t
  j.workSeconds=j.workSeconds+elapsed;j.maxTickSeconds=max(j.maxTickSeconds,elapsed)
  if not ok then
    problem=tostring(err);rejected=j.snapshot;dropJob();return nil
  end
  if coroutine.status(j.co)=='dead' then
    j.co=nil;j.texture=j.unpublished;j.unpublished=nil;j.stage='ready'
    active=j;job=nil;promotions=promotions+1
  end
  return active
end
function M.update(owners)
  local now=collect(owners)
  if not now then retire();rejected=nil;problem='incomplete regional source set';return nil end
  local current=active or job
  if current then
    local ok,shift=compatible(current.snapshot,now)
    if not ok then retire();current=nil
    else for k=1,3 do current.origin[k]=current.base[k]+shift[k] end end
  end
  if not current then
    if rejected and compatible(rejected,now) then return nil end
    rejected=nil;problem=nil
    local ok,j=pcall(start,now)
    if not ok then rejected=now;problem=tostring(j);return nil end
    job=j
  end
  return M.pump()
end
function M.status()
  local j=active or job
  return {ready=active~=nil,generation=j and j.generation or generation,stage=j and j.stage or 'empty',
    owners=j and #j.snapshot or 0,nodeCount=j and j.nodes or 0,directions=j and j.directions or 0,
    workTicks=j and j.workTicks or 0,workSeconds=j and j.workSeconds or 0,
    maxTickSeconds=j and j.maxTickSeconds or 0,requests=requests,cancellations=cancellations,
    promotions=promotions,totalTicks=ticks,reason=problem}
end
return M
