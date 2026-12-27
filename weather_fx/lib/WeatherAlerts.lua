local V=...
local A={lastSerial=0,text=nil,age=99,hold=5.0}
local function settingsOn()
  local ok,S=pcall(V.require,"Settings");return not ok or not S or not S.stormWarningsOn or S.stormWarningsOn()
end
function A.onHistoryWarning(text,age,serial)
  serial=tonumber(serial) or 0
  if text and serial~=A.lastSerial then A.lastSerial=serial;A.text=tostring(text);A.age=0;return true end
  return false
end
function A.syncHistory()
  local ok,H=pcall(V.require,"WeatherHistory");if not ok or not H or not H.warning then return false end
  return A.onHistoryWarning(H.warning())
end
function A.update(dt)
  if not settingsOn() then A.text=nil;return end
  if not A.text then return end
  A.age=A.age+math.max(0,tonumber(dt) or 0)
end
function A.active() return A.text~=nil and A.age<=A.hold end
function A.draw()
  if not settingsOn() or not A.text or A.age>A.hold then return false end
  if not (love and love.graphics) then return false end
  local alpha=1;if A.age<.25 then alpha=A.age/.25 elseif A.age>A.hold-.65 then alpha=(A.hold-A.age)/.65 end
  if alpha<=.02 then return false end
  local g=love.graphics;local font=g.getFont and g.getFont();if not font then return false end
  local text=A.text;local pad=7;local w=font:getWidth(text)+pad*2;local h=font:getHeight()+8
  local sw=g.getWidth();local x=math.floor((sw-w)/2);local y=7
  g.push("all");g.setColor(0,0,0,.72*alpha);g.rectangle("fill",x,y,w,h,4,4);g.setColor(1,1,1,alpha);g.print(text,x+pad,y+4);g.pop();return true
end
function A.peek() return {text=A.text,age=A.age,serial=A.lastSerial} end
return A
