-- Weather FX opaque water details. Only our own untagged meshes are eligible.
-- Their procedural UVs are never building, glass, grass or tree atlas indices.
-- Keep the active canvas, depth test/write, mesh ranges, blend and draw colour.
local M={}
M.__index=M
local ID={1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1}
local WHITE,BLACK={1,1,1},{0,0,0}
local SOURCE=[[
varying float brightness;
varying vec3 shadowCoord;
varying vec2 distances;
#ifdef VERTEX
attribute float VertexShade;
uniform mat4 viewProjection;
uniform mat4 placement;
uniform mat4 lightProjection;
uniform vec3 observer;
uniform vec3 bend;
uniform vec3 mist;
vec4 position(mat4 unused, vec4 localPos) {
    vec4 p = placement * localPos;
    brightness = abs(VertexShade);
    shadowCoord = (lightProjection * p).xyz;
    float rangeToEye = length(p.xyz - observer);
    float path = max(rangeToEye - mist.y, 0.0);
    distances.x = (1.0 - exp(-mist.x * path)) * exp(-mist.z * max(0.0,p.y));
    distances.y = max(rangeToEye - 300.0, 0.0);
    vec2 offset = p.xz - bend.xy;
    p.y -= max(bend.z,0.0) * dot(offset,offset);
    return viewProjection * p;
}
#endif
#ifdef PIXEL
uniform Image depthAtlas;
uniform vec3 shadowParams; // half a texel, receiver bias, shadow opacity
uniform vec3 daylight;
uniform vec3 mistColor;
uniform vec3 atmosphereScale;
uniform vec3 atmosphereOffset;
uniform vec3 distantColor;
uniform float distantDensity;
float occluded(vec2 coords) {
    vec2 packedDepth = Texel(depthAtlas,coords).rg;
    return 1.0 - step(shadowCoord.z - shadowParams.y,
                      dot(packedDepth, vec2(1.0, 1.0/255.0)));
}
float directLight() {
    vec2 at = shadowCoord.xy;
    vec2 edge = 0.5 - abs(at - vec2(0.5));
    float border = min(edge.x,edge.y);
    if (shadowParams.z<=0.0 || border<=0.0 || shadowCoord.z>1.0) return 1.0;
    vec2 diag = vec2(shadowParams.x);
    vec2 crossDiag = vec2(diag.x,-diag.y);
    float sum = occluded(at-diag) + occluded(at+diag)
              + occluded(at-crossDiag) + occluded(at+crossDiag);
    return 1.0 - 0.25*sum*shadowParams.z*smoothstep(0.0,0.06,border);
}
vec4 effect(vec4 color, Image image, vec2 uv, vec2 pixel) {
    vec4 sampleColor = Texel(image,uv);
    if (sampleColor.a < 0.5) discard;
    vec3 lit = sampleColor.rgb * brightness * directLight() * daylight;
    vec3 localFog = mix(lit,mistColor,distances.x);
    vec3 graded = clamp(localFog * atmosphereScale + atmosphereOffset,0.0,1.0);
    float haze = min(0.28,1.0-exp(-distantDensity*distances.y));
    return color * vec4(mix(graded,distantColor,haze),1.0);
}
#endif
]]
function M.new(lib,version)
  -- Explicitly scoped to the tested packed-depth and lighting contract.
  if version~="1.11.2" or not (lib and lib.require and love and love.graphics) then return nil end
  local g=love.graphics
  if not (g.newShader and g.getShader and g.setShader and g.draw and g.getRendererInfo) then return nil end
  if g.getRendererInfo()~="OpenGL" then return nil end
  local shadows=lib.require("ShadowMap")
  if not (shadows and shadows.active and shadows.texture) then return nil end
  return setmetatable({graphics=g,lib=lib,shadows=shadows,submissions=0,errors=0},M)
end

function M:open(v,sky,slot,modelShadow,borrowed)
  self.scene,self.camera,self.bound=nil,nil,false
  if self.failed or not v or not sky or slot=="battle" or modelShadow or borrowed
      or v.shaderProfile~="kanto" or self.lib.perfProbe then return end
  local original=self.graphics.getShader()
  if not (original and original.hasUniform and original:hasUniform("sunMap"))
      or original:hasUniform("gridDark") then return end
  self.camera,self.scene=v,original
end

local function prepare(self)
  local sh=self.program
  if not sh then
    sh=assert(self.graphics.newShader(SOURCE))
    self.program=sh
  end
  local v,map=self.camera,self.shadows
  local lit=map.active()
  local depth=map.texture()
  if not depth then return false end
  local env=self.lib.companion
  local at=env and env.atmosphereSnapshot and env:atmosphereSnapshot()
  local haze=at and at.haze
  local tint=at and at.tint
  local mist=v.fog
  sh:send("viewProjection","row",v.vp)
  sh:send("lightProjection","row",lit and assert(map.uvVP) or ID)
  sh:send("observer",v.eye)
  sh:send("bend",{v.curveX or 0,v.curveZ or 0,v.curveK or 0})
  sh:send("depthAtlas",depth)
  sh:send("shadowParams",{0.5/map.res,map.bias,lit and assert(v.SHADOW_ALPHA) or 0})
  sh:send("daylight",v.tint or WHITE)
  sh:send("mist",mist and {mist.density or 0,mist.start or 0,mist.heightK or 0} or BLACK)
  sh:send("mistColor",mist and mist.color or BLACK)
  sh:send("atmosphereScale",tint and tint.multiplier or WHITE)
  sh:send("atmosphereOffset",tint and tint.additive or BLACK)
  sh:send("distantColor",haze and haze.color or BLACK)
  sh:send("distantDensity",haze and haze.density or 0)
  self.bound=true
  return true
end

local function submit(self,mesh,texture,model)
  if not self.bound and not prepare(self) then return false end
  self.program:send("placement","row",model or ID)
  mesh:setTexture(texture)
  if not self.engaged then
    self.engaged=true
    self.graphics.setShader(self.program)
  end
  return self.graphics.draw(mesh)~=false
end

local function restore(self)
  if not self.engaged then return end
  local ok=pcall(self.graphics.setShader,self.scene)
  if not ok then self.graphics.setShader(self.scene) end
  self.engaged=false
end

-- Scope a single binding to consecutive private meshes. Never hold it
-- across the host water, terrain, reflections or actor passes.
function M:batch(fn,...)
  if self.group or self.failed or not self.camera then return fn(...) end
  self.group=true
  local ok,result=pcall(fn,...)
  self.group=false
  restore(self)
  if not ok then error(result,0) end
  return result
end

function M:draw(mesh,texture,model)
  local v=self.camera
  if not v or self.failed or not texture or not mesh or v.streetLamps
      or v.reflectionPlane or v.sightline or v.scenicHide then restore(self);return false end
  local queried,current=pcall(self.graphics.getShader)
  if not queried then restore(self);return false end
  if current~=(self.engaged and self.program or self.scene) then
    -- An external state change belongs to its caller.
    self.engaged=false
    return false
  end
  local ok,drawn=pcall(submit,self,mesh,texture,model)
  -- Never replay a successful submission if restoring the scene fails.
  if not (ok and drawn and self.group) then restore(self) end
  if not ok or not drawn then
    if self.program then pcall(self.program.release,self.program) end
    self.program,self.bound=nil,false
    self.failed=true
    self.errors=self.errors+1
    self.lastError=ok and "submission refused" or tostring(drawn)
    return false
  end
  self.submissions=self.submissions+1
  return true
end

function M:invalidate()
  restore(self)
  if self.program then pcall(self.program.release,self.program) end
  self.program,self.camera,self.scene=nil,nil,nil
  self.failed,self.bound,self.lastError=false,false,nil
end
return M
