local V=...
local W={}
local scratch={}
local sin,cos,pi=math.sin,math.cos,math.pi
local TAU=pi*2
local function req(n)local ok,m=pcall(V.require,n);return ok and m or nil end
local function sceneAllowsWorldEvents()
  local S=req('Scene');if not S then return true end
  local scene=S.now
  if type(scene)~='table' and S.sample then local ok,v=pcall(S.sample);if ok then scene=v end end
  if type(scene)~='table' then return true end
  if scene.indoors==true or scene.outdoor==false then return false end
  local vis=scene.visible
  if vis~=nil and vis~='world' and vis~='overworld' then return false end
  return true
end
local function h(a,b)local n=sin(a*127.1+b*311.7)*43758.5453;return n-math.floor(n) end
local function dot(x,y,r,g,b,a,s) love.graphics.setColor(r,g,b,a);love.graphics.circle('fill',x,y,s or 1) end
local function streak(x,y,dx,dy,r,g,b,a,w) love.graphics.setColor(r,g,b,a);love.graphics.setLineWidth(w or 1);love.graphics.line(x,y,x+dx,y+dy) end
local function event(e,t)
  local k,I=e.kind,e.intensity or 0;if I<=.01 then return end;local age=e.age or 0
  if k=='rain_onset' or k=='first_rain' then for i=1,18 do local x=h(i,e.serial)*160;local y=(h(i,3)*144+age*(32+20*h(i,5)))%144;streak(x,y,-2,6,.65,.82,1,I*.55,.7) end
  elseif k=='storm_arrival' then love.graphics.setColor(.18,.24,.38,I*.20);love.graphics.rectangle('fill',0,0,160,144);for i=1,10 do streak(h(i,2)*160,h(i,4)*90,-8,3,.75,.83,.95,I*.30,1) end
  elseif k=='storm_departure' or k=='sun_break' then local x=25+h(e.serial,8)*110;love.graphics.setBlendMode('add');for i=1,7 do streak(x,2,(i-4)*12,72,1,.92,.55,I*.12,2.2) end;love.graphics.setBlendMode('alpha')
  elseif k=='leaf_gust' or k=='petal_gust' then for i=1,20 do local u=(age*.22+h(i,e.serial))%1;local x=-8+u*178;local y=35+h(i,9)*100+sin(age*5+i)*6;if k=='leaf_gust' then dot(x,y,.65,.38,.12,I*.65,1.2) else dot(x,y,1,.65,.78,I*.65,1.1) end end
  elseif k=='snow_dump' or k=='first_snow' then for i=1,26 do local x=h(i,e.serial)*160;local y=(h(i,2)*144+age*(12+9*h(i,6)))%144;dot(x,y,.98,1,1,I*.72,.6+1.1*h(i,7)) end
  elseif k=='dust_swirl' then for i=1,22 do local a=age*3+h(i,4)*TAU;local r=8+h(i,5)*34;dot(80+cos(a)*r,105+sin(a)*r*.28,.72,.55,.31,I*.42,1.0) end
  elseif k=='thunder_reaction' then love.graphics.setBlendMode('add');love.graphics.setColor(.82,.91,1,I*.30);love.graphics.rectangle('fill',0,0,160,144);love.graphics.setBlendMode('alpha')
  elseif k=='frost_sparkle' or k=='dew_sparkle' then love.graphics.setBlendMode('add');for i=1,16 do local p=.3+.7*(.5+.5*sin(age*4+i));dot(h(i,1)*160,86+h(i,3)*55,k=='frost_sparkle' and .7 or .6,.9,1,I*p*.55,.7) end;love.graphics.setBlendMode('alpha')
  elseif k=='heat_haze' then
    -- Pixel-scale rising refractive glints. Horizontal full-width lines read as
    -- CRT scanlines on Game Boy palettes, not hot air, so keep the distortion
    -- local, vertical and constantly drifting upward from the ground.
    love.graphics.setBlendMode('add')
    for i=1,22 do
      local x=3+h(i,e.serial)*154
      local travel=(age*(7+6*h(i,4))+h(i,5)*46)%52
      local y=140-travel
      local sway=sin(age*2.4+i*1.7)*1.8
      streak(x,y,sway,-3.5,1,.78,.48,I*(.055+.055*h(i,7)),.65+.45*h(i,8))
    end
    love.graphics.setBlendMode('alpha')
  elseif k=='fog_tendrils' then
    -- Two-pass ribbons give the tendril a soft shoulder plus a readable core
    -- without a blur shader, and stay translucent enough to preserve sprites.
    for i=1,7 do
      local y=64+i*10+sin(age*.72+i)*4
      local x2=38+sin(age*.82+i)*13;local x3=98+cos(age*.61+i)*18
      love.graphics.setColor(.86,.91,.94,I*.050);love.graphics.setLineWidth(7)
      love.graphics.line(-10,y,x2,y-3,x3,y+2,170,y-2)
      love.graphics.setColor(.92,.96,1,I*.135);love.graphics.setLineWidth(2.1)
      love.graphics.line(-10,y,x2,y-3,x3,y+2,170,y-2)
    end
  end
end
function W.draw(x,y,w,h)
  if not(love and love.graphics) or not sceneAllowsWorldEvents() then return false end;local D=req('WorldEventDirector');if not(D and D.active) then return false end
  local list=D.active(scratch);if #list==0 then return false end
  local r,g,b,a=love.graphics.getColor();local bm,ba=love.graphics.getBlendMode();love.graphics.push('all');love.graphics.translate(x or 0,y or 0);love.graphics.scale((w or 160)/160,(h or 144)/144)
  for i=1,#list do event(list[i]) end
  love.graphics.pop();love.graphics.setBlendMode(bm,ba);love.graphics.setColor(r,g,b,a);return true
end
function W.invalidate() scratch={} end
return W
