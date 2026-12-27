-- S568 private trial: world-aligned spatial lattice for the four diffuse
-- optical depths. Every value uses the identical native storm rho function.
-- No screen-space reprojection or history. Exact rays remain the fallback.
local V=...
local World=V.require('WeatherWorldSpace')
local M={}
local g=love.graphics
local floor,ceil,min,max=math.floor,math.ceil,math.min,math.max
local programs=setmetatable({},{__mode='k'})
local field,neutral
M.STEP=32
M.HEIGHTS=5
M.MAX_NODES=8192
function M.layout(terrain)
  local x0,z0,x1,z1=math.huge,math.huge,-math.huge,-math.huge
  for _,r in ipairs(terrain.rows or {}) do
    if r.width and r.height and r.width>0 and r.height>0 then
      x0=min(x0,r.x);z0=min(z0,r.z);x1=max(x1,r.x+r.width);z1=max(z1,r.z+r.height)
    end
  end
  if x1<x0 or z1<z0 then return nil,'no-native-map-bounds' end
  -- Canonical alignment survives a connected map rebase. Pad the authored
  -- bounds for the border ring; the shader traces exactly outside the grid.
  local ox,oz=World.currentOrigin();local s=M.STEP
  x0=floor((x0+ox)/s)*s-ox-s;z0=floor((z0+oz)/s)*s-oz-s
  x1=ceil((x1+ox)/s)*s-ox+s;z1=ceil((z1+oz)/s)*s-oz+s
  local nx,nz=floor((x1-x0)/s+.5)+1,floor((z1-z0)/s+.5)+1
  local n=nx*nz*M.HEIGHTS
  if nx<2 or nz<2 or n>M.MAX_NODES then return nil,'field-budget' end
  return {origin={x0,-16,z0},grid={nx,nz,M.HEIGHTS,s},nodes=n}
end
local shaderTail=[[
uniform vec3 atlasOrigin568;
uniform vec4 atlasGrid568;
const vec3 skyRays568[4]=vec3[4](DIRECTIONS);
vec4 effect(vec4 color,Image tex,vec2 uv,vec2 sc) {
    float row=floor(sc.y);
    float layer=floor(row/atlasGrid568.y);
    vec3 w=atlasOrigin568+atlasGrid568.w*vec3(floor(sc.x),layer,row-layer*atlasGrid568.y);
    return vec4(groundTau568(w,skyRays568[0],true),groundTau568(w,skyRays568[1],true),
                groundTau568(w,skyRays568[2],true),groundTau568(w,skyRays568[3],true));
}
#endif
]]
function M.source(exact,directions)
  local a=assert(exact:find('#ifdef PIXEL',1,true));local b=assert(exact:find('uniform int receiverPass568;',a,true))
  local literals={};for i,d in ipairs(directions) do literals[i]=('vec3(%.12f,%.12f,%.12f)'):format(d[1],d[2],d[3]) end
  return '#pragma language glsl3\n'..exact:sub(a,b-1)..shaderTail:gsub('DIRECTIONS',table.concat(literals,','))
end
local function program(packet,exact,directions)
  local p=programs[packet.native]
  if not p then local ok,r=pcall(function()return g.newShader(M.source(exact,directions))end);p=ok and {shader=r} or {error=tostring(r)};programs[packet.native]=p end
  return assert(p.shader,p.error)
end
function M.neutral()
  if not neutral then local d=love.image.newImageData(1,1);neutral=g.newImage(d,{linear=true});d:release() end
  return neutral
end
function M.draw(packet,exact,directions,layout)
  local nx,nz,ny=unpack(layout.grid);local h=nz*ny
  if not field or field:getWidth()~=nx or field:getHeight()~=h then
    if field then field:release();field=nil end
    field=g.newCanvas(nx,h,{format='rgba16f',readable=true,msaa=0,dpiscale=1});field:setFilter('linear','linear')
  end
  local sh=program(packet,exact,directions);packet.bind(sh)
  sh:send('atlasOrigin568',layout.origin);sh:send('atlasGrid568',layout.grid)
  g.setCanvas(field);g.origin();g.setScissor();g.setStencilTest();g.setDepthMode();g.setMeshCullMode('none');g.setColorMask(true,true,true,true)
  -- Replace (not alpha blend): the alpha channel is the fourth optical depth.
  g.setBlendMode('replace','premultiplied');g.setColor(1,1,1,1);g.setShader(sh);g.rectangle('fill',0,0,nx,h)
  return field
end
return M
