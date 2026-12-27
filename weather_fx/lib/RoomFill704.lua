-- Ordinary indoor weather. A flat colour below the playable surface needs
-- only camera projection, curvature and a depth write. Keep the engine's
-- resolved room colour, including border-block palettes. One strip is
-- repeated with one attribute pair per row, without a terrain-sized buffer.
local V=...
local M={}
M.__index=M
local SOURCE=[[
#ifdef VERTEX
attribute vec2 FloorRow;
uniform mat4 projection704;
uniform vec3 origin704;
uniform vec3 bend704;
vec4 position(mat4 unused,vec4 localPos) {
    float z=mix(FloorRow.x,FloorRow.y,localPos.y);
    vec3 p=origin704+vec3(localPos.x,0.0,z);
    vec2 offset=p.xz-bend704.xy;
    p.y-=max(0.0,bend704.z)*dot(offset,offset);
    return projection704*vec4(p,1.0);
}
#endif
#ifdef PIXEL
uniform vec3 floorColor704;
vec4 effect(vec4 tint,Image unused,vec2 uv,vec2 coord) {
    return vec4(floorColor704,1.0)*tint;
}
#endif
]]
local function release(obj)
  if obj then pcall(obj.release,obj) end
end
local function retire(self)
  release(self.strip);release(self.rows);release(self.shader)
  self.strip,self.rows,self.shader=nil,nil,nil
end
function M:invalidate()
  retire(self)
  self.scene,self.failed,self.map=nil,nil,nil
end
function M.new(lib,version)
  local g=love and love.graphics
  if version~="1.11.2" or not (g and g.drawInstanced and g.getRendererInfo and g.getDepthMode
      and g.newMesh and g.newShader and g.getShader and g.setShader and g.isGammaCorrect)
      or g.getRendererInfo()~="OpenGL" or g.isGammaCorrect() then return end
  local u=lib.require("WorldUnderlay")
  local league=lib.require("LeagueArchitecture")
  if not (u and u.enabled and u.HEIGHT==-20 and u.STEP==32 and u.RANGE==32768
      and league and league.underlayDrop) then return end
  return setmetatable({lib=lib,g=g,fill=u,league=league,draws=0,errors=0},M)
end

function M:open(v,world,map)
  self.scene,self.map=nil,nil
  if not world or not (map and map.def and map.tileset and v and v.vp)
      or v.shaderProfile or self.lib.perfProbe or map.tileset.id=="CAVERN" then return end
  local S=V.peek and V.peek("Settings")
  local style=S and S.weatherStyle and S.weatherStyle()
  if style~="2d" and style~="3d" then return end
  local Map=require("src.world.Map")
  if not (Map and Map.isOutdoor and Map.isOutdoor(map.def)==false) then return end
  local sh=self.g.getShader()
  if not (sh and sh.hasUniform and sh:hasUniform("sunMap")) then return end
  self.scene,self.map=sh,map
end

local function column(i)
  local index=math.abs(i)
  local band=math.max(0,math.floor(index/8)-1)
  local x=(index-8*band)*32*2^band
  return i<0 and -x or x
end
local function prepare(self)
  local g=self.g
  self.shader=assert(g.newShader(SOURCE))
  local strip,rows={},{}
  for i=-64,64 do
    local x=column(i)
    strip[#strip+1]={x,1}
    strip[#strip+1]={x,0}
    if i<64 then rows[#rows+1]={x,column(i+1)} end
  end
  -- Use the host plane's diagonal and triangle order. Reordering a triangle
  -- can change the depth interpolator by one unit at shallow angles.
  local indices={}
  for n=2,256,2 do
    local i=#indices
    indices[i+1],indices[i+2],indices[i+3]=n,n+2,n+1
    indices[i+4],indices[i+5],indices[i+6]=n,n+1,n-1
  end
  self.strip=assert(g.newMesh({{"VertexPosition","float",2}},strip,"triangles","static"))
  self.strip:setVertexMap(indices)
  self.rows=assert(g.newMesh({{"FloorRow","float",2}},rows,"points","static"))
  self.strip:attachAttribute("FloorRow",self.rows,"perinstance")
end
local function byte(c)
  return math.floor(math.max(0,math.min(1,c))*255+.5)/255
end
local function submit(self,v,x,z,c)
  local g=self.g
  if not self.shader then prepare(self) end
  local s=self.shader
  s:send("projection704","row",v.vp)
  s:send("origin704",{x,self.fill.HEIGHT,z})
  s:send("bend704",{v.curveX or 0,v.curveZ or 0,v.curveK or 0})
  s:send("floorColor704",{byte(c[1]),byte(c[2]),byte(c[3])})
  g.setShader(s)
  return g.drawInstanced(self.strip,128)~=false
end

function M:eligible(v,u,state,x,z,c)
  if not self.scene or not state or state.map~=self.map or u~=self.fill
      or not v or not v.vp or v.reflectionPlane or v.scenicHide or v.sightline
      or type(c)~="table" or (c[4] and c[4]~=1) or type(x)~="number" or type(z)~="number"
      or not u.enabled() or self.league.underlayDrop(self.map)~=0 then return false end
  local g=self.g
  local mode,write=g.getDepthMode()
  if not write or (mode~="less" and mode~="lequal") or g.getShader()~=self.scene then return false end
  return true
end
function M:draw(v,u,state,x,z,c)
  if self.failed or not self:eligible(v,u,state,x,z,c) then return false end
  local g=self.g
  local ok,done=pcall(submit,self,v,x,z,c)
  if not pcall(g.setShader,self.scene) then g.setShader(self.scene) end
  if ok and done then self.draws=self.draws+1;return true end
  retire(self)
  self.failed=true
  self.errors=self.errors+1
  return false
end
return M
