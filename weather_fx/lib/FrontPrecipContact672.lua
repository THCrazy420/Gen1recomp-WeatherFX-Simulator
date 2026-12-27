-- S672. Two small world-space rasters shared by the near and instanced
-- precipitation shaders. The host support is discrete. Meteorological fields
-- interpolate between samples. Neither changes the CPU contact authority.
local M={}
local floor,min,max=math.floor,math.min,math.max
local terrain={n=64,rect={}}
local weather={n=40,rect={}}
local packet={terrain=terrain,weather=weather}
local function begin(grid)
  if not grid.data then grid.data=love.image.newImageData(grid.n,grid.n,'rgba8') end
  return grid.data
end
local function upload(grid,x,z,pitch,now,filter)
  if grid.image then grid.image:replacePixels(grid.data)
  else
    grid.image=love.graphics.newImage(grid.data,{linear=true,mipmaps=false})
    grid.image:setFilter(filter,filter)
  end
  local r=grid.rect
  r[1],r[2],r[3]=x,z,1/(pitch*grid.n)
  grid.at=now
  grid.uploads=(grid.uploads or 0)+1
end
local function anchor(x,n,pitch)
  return (floor(x/(4*pitch))*4+2-n/2)*pitch
end
-- Rebase synchronously on a chart change. Otherwise scan a bounded slice
-- per tick. Carry fractional sample time across ticks, including >120 Hz.
local function sweep(g,now,interval,reset)
  local step=interval/g.n
  if reset or not g.at or not g.tick or now<g.tick or now-g.tick>=interval then
    g.tick,g.row=now,0
    return 0,g.n
  end
  local first=g.row
  local rows=floor((now-g.tick)/step)
  g.tick,g.row=g.tick+rows*step,(first+rows)%g.n
  return first,rows
end
-- Ordinary walking shifts an integer number of texels. Copy the overlap
-- before refreshing the exposed strips and the scheduled scan rows.
local function translate(g,x,z,pitch,rows)
  if rows==g.n then return end
  local dx,dz=(x-g.rect[1])/pitch,(z-g.rect[2])/pitch
  if dx==0 and dz==0 then return end
  if math.abs(dx)<g.n and math.abs(dz)<g.n then
    g.scratch=g.scratch or love.image.newImageData(g.n,g.n,'rgba8')
    g.scratch:paste(g.data,max(0,-dx),max(0,-dz),max(0,dx),max(0,dz),
      g.n-math.abs(dx),g.n-math.abs(dz))
    g.data,g.scratch=g.scratch,g.data
  end
  return dx,dz
end
local function span(n,j,k,rows,dx,dz)
  if k<rows or j+dz<0 or j+dz>=n then return 0,n-1 end
  if dx>0 then return max(0,n-dx),n-1 end
  return 0,min(-dx,n)-1
end
local function support(SP,ctx,x,z,ground,now,reset)
  local t=terrain
  local pitch=8
  local bx,bz=anchor(x,t.n,pitch),anchor(z,t.n,pitch)
  local active=ctx and ctx.collisionEnabled and SP and SP.surfaceAt
  local root=active and ctx.regions[1].map
  local count=active and ctx.regionCount
  local first,rows=sweep(t,now,.80,reset or t.root~=root or t.count~=count
    or t.rect[4]~=ground)
  local dx,dz=translate(t,bx,bz,pitch,rows)
  if rows>0 or dx then
    local data=begin(t)
    for k=0,(dx and t.n or rows)-1 do
      local j=(first+k)%t.n
      local sz=bz+(j+.5)*pitch
      local lo,hi=span(t.n,j,k,rows,dx,dz)
      for i=lo,hi do
        local y=active and SP.surfaceAt(ctx,bx+(i+.5)*pitch,sz) or ground
        local h=max(0,min(65535,floor(y*16+.5)+32768))
        data:setPixel(i,j,floor(h/256)/255,(h%256)/255,0,1)
      end
    end
    if dx or rows==t.n or now-t.at>=.10 then upload(t,bx,bz,pitch,now,'nearest') end
    t.root,t.count,t.rect[4]=root,count,ground
  end
end
-- Live channels have already applied intensity. Preserve the dense interior
-- and soften just the low-flux margin instead of multiplying intensity twice.
local function weight(q)
  return max(0,min(1,(q-.008)/.075))
end
local function build(f,SP,ctx,x,z,far,ground,top,now,reset)
  local w,c=weather,f.cell
  local pitch=max(8,math.ceil((far+20)/(w.n/2-3)/4)*4)
  local bx,bz=anchor(x,w.n,pitch),anchor(z,w.n,pitch)
  reset=reset or w.ox~=f.ox or w.oz~=f.oz
  support(SP,ctx,x,z,ground,now,reset)
  local first,rows=sweep(w,now,.25,reset or w.id~=c.id or w.key~=c.sourceKey or w.phase~=f.passage
    or w.channels~=f.channels or w.pitch~=pitch
    or not w.x or math.abs(c.x-w.x)+math.abs(c.z-w.z)>.5*pitch)
  local dx,dz=translate(w,bx,bz,pitch,rows)
  if rows>0 or dx then
    local data=begin(w)
    for k=0,(dx and w.n or rows)-1 do
      local j=(first+k)%w.n
      local sz=bz+(j+.5)*pitch
      local lo,hi=span(w.n,j,k,rows,dx,dz)
      for i=lo,hi do
        local rain,snow,hail,supply=f.flux(bx+(i+.5)*pitch,sz)
        data:setPixel(i,j,weight(rain),weight(snow),weight(hail),weight(supply))
      end
    end
    if dx or rows==w.n or now-w.at>=.05 then upload(w,bx,bz,pitch,now,'linear') end
    w.id,w.key,w.phase,w.channels=c.id,c.sourceKey,f.passage,f.channels
    w.ox,w.oz,w.x,w.z,w.pitch=f.ox,f.oz,c.x,c.z,pitch
  end
  w.rect[4]=top
  return packet
end
function M.update(...)
  if not (love and love.image and love.graphics) or M.disabled then return end
  local ok,p=pcall(build,...)
  if ok then M.current=p;return p end
  M.lastError=tostring(p)
  M.disabled=true
end
function M.reset()
  M.current=nil
  for _,g in ipairs({terrain,weather}) do
    if g.image then g.image:release() end
    if g.data then g.data:release() end
    if g.scratch then g.scratch:release();g.scratch=nil end
    g.image,g.data,g.at,g.root=nil,nil,nil,nil
  end
  M.disabled=false
end

local shared=[[
varying vec3 wxDrop;
#ifdef PIXEL
extern Image wxSupport;
extern Image wxSupply;
extern vec4 wxTerrain;
extern vec4 wxStorm;
extern float wxKind;
float wxVisibility(vec3 pos) {
  vec2 uv=(pos.xz-wxTerrain.xy)*wxTerrain.z;
  float h=wxTerrain.w;
  bool remote=wxKind>3.5;
  if (min(uv.x,uv.y)>=0.0 && max(uv.x,uv.y)<1.0) {
    vec2 code=floor(Texel(wxSupport,uv).rg*255.0+.5);
    h=(code.x-128.0)*16.0+code.y*.0625;
  } else if(remote) return 1.0;
  if(pos.y<=h) return 0.0;
  if(remote && wxKind<4.5) return 1.0;
  vec2 cell=(pos.xz-wxStorm.xy)*wxStorm.z;
  float edge=max(abs(cell.x-.5),abs(cell.y-.5));
  if(edge>=.5) return remote ? 1.0 : 0.0;
  vec4 flux=Texel(wxSupply,cell);
  float kind=remote ? wxKind-4.0 : wxKind;
  float height=(pos.y-h)/max(1.0,wxStorm.w-h);
  float localShare=kind>1.5 ? (kind>2.5 ? flux.b : flux.g) : mix(flux.r,flux.a,smoothstep(.32,.86,height));
  return remote ? mix(localShare,1.0,smoothstep(.38,.5,edge)) : localShare;
}
#endif
]]
local compiled=setmetatable({},{__mode='k'})
-- All variants have the same world-to-clip return and LÖVE effect signature.
-- Compose once, preserving leading language pragmas and native instance paths.
local function compile(src)
  local s,n=src:gsub('#ifdef VERTEX',shared..'\n#ifdef VERTEX',1)
  assert(n==1,'missing precipitation vertex stage')
  -- Distant geometry has a visual curvature adjustment after sampling.
  s,n=s:gsub('// WX672_PRE_CURVE','wxDrop=world;')
  if n==0 then s,n=s:gsub('return vp%*vec4%(([%w.]+),1%.0%);','wxDrop=%1; return vp*vec4(%1,1.0);') end
  assert(n>=1,'missing precipitation position')
  s,n=s:gsub('(vec4 effect%([^%)]*%)%s*{)',[[
%1
  if(wxKind>0.5){
    float vis=wxVisibility(wxDrop);
    if(vis<=.001) discard;
    color.a*=vis;
  }
]])
  assert(n==1,'missing precipitation effect')
  return love.graphics.newShader(s)
end
function M.compile(src)
  local ok,sh=pcall(compile,src)
  if ok then compiled[sh]=true;return sh end
  M.lastError=tostring(sh)
  return love.graphics.newShader(src)
end
local kinds={rain=1,snow=2,hail=3,sleet=3}
local function bind(sh,p,k)
  if k then
    sh:send('wxTerrain',p.terrain.rect)
    sh:send('wxStorm',p.weather.rect)
    sh:send('wxSupport',p.terrain.image)
    sh:send('wxSupply',p.weather.image)
  end
  sh:send('wxKind',k or 0)
end
function M.bind(sh,p,kind)
  if not compiled[sh] then return end
  local ok,err=pcall(bind,sh,p,p and (kinds[kind] or tonumber(kind)))
  if not ok then
    pcall(sh.send,sh,'wxKind',0)
    M.lastError=tostring(err)
  end
end
function M.remote(sh,id,kind)
  local p=M.current
  -- 4 clips terrain only. Only the selected physical source can consume
  -- this observer's phase field. Other fronts keep their own weather.
  local k=4
  if p and id and id==p.weather.id then
    local ch=p.weather.channels
    if kind>0 and (ch.snow or 0)>0 then k=6
    elseif kind==0 and (ch.rain or 0)>0 then k=5
    elseif kind==0 and (ch.hail or 0)>0 then k=7 end
  end
  M.bind(sh,p,k)
end
return M
