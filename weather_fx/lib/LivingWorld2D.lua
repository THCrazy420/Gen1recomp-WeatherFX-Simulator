local V = ...

-- Flat-renderer presentation for LivingWorld. These are intentionally small,
-- world-aware details: spring petals, summer fireflies, visible cold breath,
-- Fire-type rain steam, and Electric-type lightning sparks. No actor state is
-- modified and no pose() call is required, so animation/script ownership stays
-- with the game or companion mod.

local W={}
local floor,sin,cos,max,min,pi=math.floor,math.sin,math.cos,math.max,math.min,math.pi
local actorMotion=setmetatable({}, {__mode="k"})
local trailScratch={}
local TAU=pi*2

local function living()
  local ok,L=pcall(V.require,"LivingWorld"); return ok and L or nil
end
local function scene()
  local ok,S=pcall(V.require,"Scene"); return ok and S or nil
end
local function hash(i,s)
  local n=sin(i*127.1+s*311.7)*43758.5453
  return n-floor(n)
end
local function timeNow()
  local S=scene(); if S and S.weatherAnimationTime then local ok,t=pcall(S.weatherAnimationTime,0);if ok and tonumber(t) then return t end end
  return 0
end
local function overworld()
  local S=scene(); if not S or type(S.overworld)~="function" then return nil end
  local ok,ow=pcall(S.overworld); return ok and type(ow)=="table" and ow or nil
end
local function actorPos(e)
  if type(e)~="table" then return nil end
  local x,z=tonumber(e.px or e.x),tonumber(e.py or e.y)
  if x==nil and tonumber(e.cellX or e.tileX) then x=tonumber(e.cellX or e.tileX)*16 end
  if z==nil and tonumber(e.cellY or e.tileY) then z=tonumber(e.cellY or e.tileY)*16 end
  return x,z
end
local function drawFireflies(level,t,camX,camY)
  if level<=.015 then return end
  local count=max(2,floor(18*level+.5))
  pcall(love.graphics.setBlendMode,"add")
  for i=1,count do
    local wx=(hash(i,1)*270-55)+floor((camX or 0)/80)*80
    local wz=(hash(i,2)*220-35)+floor((camY or 0)/80)*80
    wx=wx+sin(t*(.18+hash(i,3)*.17)+i)*10
    wz=wz+cos(t*(.12+hash(i,4)*.13)+i*.7)*6
    local sx=wx-(camX or 0)+8; local sy=wz-(camY or 0)+4
    if sx>-4 and sx<164 and sy>48 and sy<143 then
      local pulse=.35+.65*(.5+.5*sin(t*(1.6+hash(i,5)*1.9)+i*2.1))
      local a=level*pulse
      pcall(love.graphics.setColor,1,.88,.28,.13*a); pcall(love.graphics.circle,"fill",sx,sy,2.2)
      pcall(love.graphics.setColor,1,.96,.48,.72*a); pcall(love.graphics.circle,"fill",sx,sy,.62)
    end
  end
  pcall(love.graphics.setBlendMode,"alpha")
end
local function drawPetals(level,t,camX,camY,wind)
  if level<=.015 then return end
  local count=max(3,floor(22*level+.5)); wind=tonumber(wind) or .2
  for i=1,count do
    local life=5+hash(i,10)*7
    local u=(t/life+hash(i,11))%1
    local lane=hash(i,12)
    local drift=(u*190*(.45+wind*.9))
    local sx=(lane*190-20+drift-(camX or 0)*.08)%190-15
    local sy=22+hash(i,13)*105+u*18+sin(t*.8+i)*3-(camY or 0)*.02
    if sx>-3 and sx<163 and sy>8 and sy<142 then
      local a=level*min(1,min(u/.08,(1-u)/.12))*.68
      local warm=hash(i,14)
      pcall(love.graphics.setColor,1,.72+.18*warm,.78+.16*warm,a)
      pcall(love.graphics.push); pcall(love.graphics.translate,sx,sy); pcall(love.graphics.rotate,sin(t*1.7+i)*.9)
      pcall(love.graphics.rectangle,"fill",-1.0,-.45,2.0,.9)
      pcall(love.graphics.pop)
    end
  end
end
local function breathAt(sx,sy,level,t,seed)
  if level<=.02 then return end
  local phase=(t/2.35+hash(seed,30))%1
  if phase>.45 then return end
  local u=phase/.45
  for j=0,2 do
    local q=max(0,min(1,u-j*.18)); if q>0 then
      local r=.65+q*1.55; local a=level*(1-q)*.24
      pcall(love.graphics.setColor,.88,.94,1,a)
      pcall(love.graphics.circle,"fill",sx+q*4.2+j*.8,sy-q*4.0-j*.35,r)
    end
  end
end
local function steamAt(sx,sy,level,t,seed)
  if level<=.03 then return end
  for j=0,2 do
    local u=(t*.38+hash(seed+j,41))%1
    local a=level*(1-u)*.20
    pcall(love.graphics.setColor,.92,.94,.96,a)
    pcall(love.graphics.circle,"fill",sx+sin(t*1.4+j)*1.2,sy-u*8-j*.7,.7+u*1.5)
  end
end
local function sparksAt(sx,sy,level,t,seed)
  if level<=.02 then return end
  pcall(love.graphics.setBlendMode,"add")
  for j=1,4 do
    local ang=t*8+j*TAU/4+hash(seed+j,55)*1.7
    local r=3+hash(seed+j,56)*3.5
    local x,y=sx+cos(ang)*r,sy+sin(ang)*r*.65
    local a=level*(.45+.55*hash(seed+j,57))
    pcall(love.graphics.setColor,1,.92,.22,a)
    pcall(love.graphics.rectangle,"fill",x-.55,y-.55,1.1,1.1)
  end
  pcall(love.graphics.setBlendMode,"alpha")
end
local function groundKickAt(sx,sy,splash,snow,t,seed)
  splash=max(0,min(1,tonumber(splash) or 0));snow=max(0,min(1,tonumber(snow) or 0))
  if splash>.03 then
    local pulse=(t*3.2+hash(seed,70))%1
    if pulse<.32 then
      local u=pulse/.32;local a=splash*(1-u)*.42;local r=1.2+u*4.0
      pcall(love.graphics.setColor,.70,.84,1,a);pcall(love.graphics.circle,"line",sx,sy+7,r)
      pcall(love.graphics.setColor,.82,.91,1,a*.75)
      for j=1,3 do local ang=hash(seed+j,71)*TAU;local rr=1+u*3.4;pcall(love.graphics.circle,"fill",sx+cos(ang)*rr,sy+6-sin(ang)*1.8,.55) end
    end
  end
  if snow>.03 then
    local pulse=(t*2.4+hash(seed,72))%1
    if pulse<.38 then
      local u=pulse/.38;local a=snow*(1-u)*.48
      pcall(love.graphics.setColor,.96,.98,1,a)
      for j=1,4 do local ang=hash(seed+j,73)*TAU;local rr=u*(2.5+hash(seed+j,74)*4);pcall(love.graphics.circle,"fill",sx+cos(ang)*rr,sy+6-sin(ang)*rr*.55,.45+.25*hash(seed+j,75)) end
    end
  end
end

local function drawTrailMarks(L,map,t,camX,camY,alpha)
  if not (L and L.surfaceMarks) then return end
  local list=L.surfaceMarks(map,trailScratch) or trailScratch
  for i=1,#list do
    local m=list[i];local life=max(.1,tonumber(m.life) or 1);local fade=max(0,1-(tonumber(m.age) or 0)/life)
    local sx=(tonumber(m.x) or 0)-(camX or 0);local sy=(tonumber(m.z) or 0)-(camY or 0)
    if fade>.01 and sx>-8 and sx<168 and sy>-8 and sy<152 then
      local kind=tostring(m.kind or 'foot');local strength=max(.08,min(1,tonumber(m.strength) or .4));local a=fade*strength*(tonumber(alpha) or 1)
      local dx,dz=tonumber(m.dirX) or 0,tonumber(m.dirZ) or 1;local ang=math.atan2 and math.atan2(dz,dx) or math.atan(dz,dx)
      love.graphics.push();love.graphics.translate(sx,sy);love.graphics.rotate(ang)
      if kind=='wake' then
        love.graphics.setColor(.76,.90,1,a*.34)
        love.graphics.line(-1,0,-5,-2.5);love.graphics.line(-1,0,-5,2.5)
      elseif kind=='wheel' then
        love.graphics.setColor((m.snow or 0)>(m.mud or 0) and .58 or .18,(m.snow or 0)>(m.mud or 0) and .68 or .13,(m.snow or 0)>(m.mud or 0) and .76 or .10,a*.42)
        love.graphics.line(-3,-1.35,3,-1.35);love.graphics.line(-3,1.35,3,1.35)
      elseif kind=='slide' then
        love.graphics.setColor(.32,.29,.27,a*.32);love.graphics.rectangle('fill',-3,-.7,6,1.4)
      elseif kind=='talon' then
        love.graphics.setColor(.28,.25,.22,a*.42);love.graphics.line(-1.4,0,1.6,0);love.graphics.line(.2,0,1.8,-1.2);love.graphics.line(.2,0,1.8,1.2)
      else
        local pale=(tonumber(m.snow) or 0)>(tonumber(m.mud) or 0)
        love.graphics.setColor(pale and .55 or .24,pale and .64 or .17,pale and .72 or .12,a*(kind=='tiny' and .28 or .40))
        local sc=max(.45,min(2.2,tonumber(m.size) or 1));local r=(kind=='heavy' and 1.55 or kind=='tiny' and .48 or 1.0)*sc
        love.graphics.ellipse('fill',-.9*r,0,r*.66,r*.46);love.graphics.ellipse('fill',1.0*r,0,r*.66,r*.46)
      end
      love.graphics.pop()
    end
  end
end
local function shakeDryAt(sx,sy,level,t,seed)
  if level<=.03 then return end
  for j=1,6 do
    local ang=hash(seed+j,88)*TAU+t*.35;local r=2.5+hash(seed+j,89)*6.5
    local a=level*(.25+.5*hash(seed+j,90))
    love.graphics.setColor(.72,.88,1,a*.55)
    love.graphics.circle('fill',sx+cos(ang)*r,sy+4+sin(ang)*r*.55,.45+.3*hash(seed+j,91))
  end
end

-- Borrow a bounded pair only for ordinary 2D. Remove the pair from the
-- cache while callbacks run so a nested draw cannot change the outer list.
-- A failed pass leaves no cached references to actors on the departed map.
local spareList,spareSeen
local function appendActors(out,seen,source,maxActors)
  if not source then return end
  for _,e in ipairs(source) do
    if #out>=maxActors then break end
    if e and not seen[e] then
      local x,z=actorPos(e)
      if x and z then seen[e]=true;out[#out+1]=e end
    end
  end
end
local function actorList(ow,maxActors,flat)
  local out,seen
  if flat and spareList then
    out,seen=spareList,spareSeen
    spareList,spareSeen=nil,nil
  else out,seen={},{} end
  local player=ow and (ow.player or ow.hero or ow.avatar)
  if player then out[#out+1]=player;seen[player]=true end
  appendActors(out,seen,ow.npcs,maxActors)
  appendActors(out,seen,ow.entities,maxActors)
  return out,seen
end

function W.draw(x,y,w,h,camX,camY,alpha)
  if not (love and love.graphics) then return false end
  local L=living(); if not L or type(L.peek)~="function" then return false end
  local st=L.peek(); if not st or not st.enabled or not st.outdoors then return false end
  local S=scene(); if S and S.now and S.now.visible~="world" then return false end
  local ow=overworld(); local t=timeNow(); x,y=tonumber(x) or 0,tonumber(y) or 0;w,h=tonumber(w) or 160,tonumber(h) or 144
  if w<=1 or h<=1 then return false end
  local pr,pg,pb,pa=love.graphics.getColor(); local oldBlend,oldAlpha=love.graphics.getBlendMode()
  love.graphics.push();love.graphics.translate(x,y);love.graphics.scale(w/160,h/144)
  drawFireflies((st.fireflies or 0)*(tonumber(alpha) or 1),t,camX,camY)
  drawPetals((st.petals or 0)*(tonumber(alpha) or 1),t,camX,camY,st.wind)
  if ow then drawTrailMarks(L,ow.map,t,camX,camY,alpha) end

  if st.actorFX~=false and ow then
    local settings=V.peek and V.peek("Settings")
    local flat
    if settings and settings.weatherStyle then
      local ok,style=pcall(settings.weatherStyle)
      if ok and style=="2d" then flat=L._flatEffects704 end
    end
    local list,seen=actorList(ow,L.maxActorFX and L.maxActorFX() or 12,flat)
    for i,e in ipairs(list) do
      local ax,az=actorPos(e)
      local sx=ax and (ax-(camX or 0)+8) or nil
      local sy=az and (az-(camY or 0)+1) or nil
      if sx and sy and sx>-8 and sx<168 and sy>-8 and sy<150 then
        local rec=actorMotion[e] or {x=ax,z=az,t=t};actorMotion[e]=rec
        local dx,dz=ax-(rec.x or ax),az-(rec.z or az);local movement=min(2,(dx*dx+dz*dz)^.5/4)
        rec.x,rec.z,rec.t=ax,az,t
        local footX,footZ=ax+8,az+14
        local surface=(movement>.02 and L.surfaceAt and L.surfaceAt(footX,footZ)) or nil
        local input=flat and rec.input or {}
        if flat then rec.input=input end
        input.movement=movement
        input.puddle=surface and surface.puddle or st.wetPlay or 0
        input.snow=surface and surface.snow or st.snowPlay or 0
        input.mud=surface and surface.mud or 0
        input.ice=surface and surface.ice or 0
        input.wet=surface and surface.wet or 0
        local fx=flat and flat(e,input,rec) or L.actorEffects and L.actorEffects(e,input) or {breath=st.coldBreath or 0}
        breathAt(sx,sy,max(0,fx.breath or 0)*(tonumber(alpha) or 1),t,i*17)
        if fx.steam and fx.steam>.02 then steamAt(sx,sy,fx.steam*(tonumber(alpha) or 1),t,i*23) end
        if fx.sparks and fx.sparks>.02 then sparksAt(sx,sy+4,fx.sparks*(tonumber(alpha) or 1),t,i*29) end
        if movement>.03 then groundKickAt(sx,sy,fx.puddleSplash or 0,(fx.snowEnjoy or 0)*movement,t,i*31) end
        if fx.shakeDry and fx.shakeDry>.03 then shakeDryAt(sx,sy,fx.shakeDry*(tonumber(alpha) or 1),t,i*37) end
        if movement>.03 and L.recordSurfaceStep then pcall(L.recordSurfaceStep,e,ow.map,footX,0,footZ,fx,{surface=surface,roughWater=(st.wind or 0)*.45+(st.storm or 0)*.55}) end
      end
    end
    if flat then
      for i=#list,1,-1 do seen[list[i]]=nil;list[i]=nil end
      spareList,spareSeen=list,seen
    end
  end
  love.graphics.pop();love.graphics.setBlendMode(oldBlend,oldAlpha);love.graphics.setColor(pr,pg,pb,pa)
  return true
end

function W.invalidate() actorMotion=setmetatable({}, {__mode="k"});trailScratch={};spareList,spareSeen=nil,nil end
return W
