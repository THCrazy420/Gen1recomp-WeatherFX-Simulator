-- Weather FX 8.0.2: zero-upload far-field rain / hail / sand / ash.
--
-- The renderer keeps a physical near shell in WorldPrecip and synthesizes the
-- remaining authored population from a shared immutable instance seed. There is no per-particle
-- Lua table and no dynamic per-instance GPU upload. Leaves are deliberately not
-- virtualized: their voxel/NPC collision and settling behavior remains fully
-- physical at every distance.
local V=...
local airOK,air=pcall(function() return V.require('FrontPrecipContact672') end)
if not airOK then air=nil end
local P={}
local state={base=nil,seed=nil,seedCap=0,shader=nil,failed=false,proven=false,reason=nil,drawCalls=0,instances=0,checks=0,validated=nil,anchorX=nil,anchorZ=nil,anchorNextX=nil,anchorNextZ=nil,anchorT0=nil,lastKind=nil,lastTopY=nil,lastBottomY=nil,lastSpan=nil,lastWorldGrid=false,lastUniformField=false}
local _Meso=nil
local _Settings=nil

-- 8.1.73: rain/hail procedural fields use fixed world anchors just like snow.
-- The previous renderer uploaded the live player focus every frame, so the
-- entire procedural precipitation pattern translated when the player walked.
-- A fixed 256-unit world cell plus short identity handoff keeps particles
-- world-space while still streaming indefinitely as the player travels.
local ANCHOR_CELL=24
local ANCHOR_CELL_MIN=4
local ANCHOR_HANDOFF=1.60
local NEXT_ID_BASE=1048576
local function smooth01(u)
  if u<0 then u=0 elseif u>1 then u=1 end
  return u*u*(3-2*u)
end
local function anchorCellForRadius(radius)
  local r=tonumber(radius) or ANCHOR_CELL*2
  -- Keep a world-fixed anchor, but keep it very close to the observer so a
  -- camera turn cannot expose the opposite edge of the rain disk. 8.1.75 used
  -- 8% of radius (up to 64 units), leaving as much as ~4% of the configured
  -- weather radius uncovered in one viewing direction between handoffs. Use a
  -- 4% cell capped at 24 units; maximum centre offset is about 2% of radius.
  return math.max(ANCHOR_CELL_MIN,math.min(ANCHOR_CELL,r*0.04))
end
local function anchorTarget(focus,radius)
  local x=tonumber(focus and focus[1]) or 0
  local z=tonumber(focus and focus[3]) or 0
  local cell=anchorCellForRadius(radius)
  return math.floor(x/cell+0.5)*cell,math.floor(z/cell+0.5)*cell,cell
end
local function anchorState(focus,now,radius)
  local tx,tz,cell=anchorTarget(focus,radius)
  if state.anchorX==nil then
    state.anchorX,state.anchorZ=tx,tz;state.anchorCell=cell;state.anchorNextX,state.anchorNextZ=nil,nil;state.anchorT0=now
    return state.anchorX,state.anchorZ,nil,nil,0
  end
  local function handoffU()
    if state.anchorNextX==nil then return 0 end
    return smooth01((now-(tonumber(state.anchorT0) or now))/ANCHOR_HANDOFF)
  end
  local u=handoffU()
  if state.anchorNextX~=nil and u>=.999999 then
    state.anchorX,state.anchorZ=state.anchorNextX,state.anchorNextZ
    state.anchorCell=state.anchorNextCell or cell
    state.anchorNextX,state.anchorNextZ,state.anchorNextCell=nil,nil,nil;state.anchorT0=now;u=0
  end
  if state.anchorNextX==nil then
    if tx~=state.anchorX or tz~=state.anchorZ or cell~=(state.anchorCell or cell) then
      state.anchorNextX,state.anchorNextZ,state.anchorNextCell=tx,tz,cell;state.anchorT0=now;u=0
    end
  elseif tx==state.anchorX and tz==state.anchorZ and cell==(state.anchorCell or cell) then
    state.anchorNextX,state.anchorNextZ,state.anchorNextCell=nil,nil,nil;state.anchorT0=now;u=0
  elseif tx~=state.anchorNextX or tz~=state.anchorNextZ or cell~=(state.anchorNextCell or cell) then
    if u>=.5 then state.anchorX,state.anchorZ,state.anchorCell=state.anchorNextX,state.anchorNextZ,state.anchorNextCell or cell end
    state.anchorNextX,state.anchorNextZ,state.anchorNextCell=tx,tz,cell;state.anchorT0=now;u=0
  end
  u=handoffU()
  return state.anchorX,state.anchorZ,state.anchorNextX,state.anchorNextZ,u
end
function P.reanchor(focus,radius)
  local x,z,cell=anchorTarget(focus,radius)
  state.anchorX,state.anchorZ,state.anchorCell=x,z,cell
  state.anchorNextX,state.anchorNextZ,state.anchorNextCell=nil,nil,nil
  state.anchorT0=tonumber(focus and focus.time) or 0
  return x,z
end
local function mesoscaleModule()
  if not _Settings then local ok,s=pcall(V.require,'Settings'); if ok and s then _Settings=s end end
  local S=_Settings
  if S then
    if S.frontStyleEnabled then local ok,v=pcall(S.frontStyleEnabled); if ok and v~=true then return nil end
    elseif S.weatherStyle then local ok,v=pcall(S.weatherStyle); if ok and v~='front3d' then return nil end end
  end
  if _Meso then return _Meso end
  local ok,m=pcall(V.require,'MesoscaleField'); if ok and m then _Meso=m end
  return _Meso
end

local VALIDATE_SHADER=[[
#ifdef VERTEX
attribute float InstanceSeed;
extern float instanceBase;
vec4 position(mat4 transform_projection, vec4 vertex_position){
  if(vertex_position.z>0.0) return vec4(8.0,0.0,2.0,1.0);
  float slot=mod(InstanceSeed+instanceBase,4.0);
  vec2 center=vec2(8.0+slot*16.0,8.0);
  vec2 pos=center+vertex_position.xy*vec2(2.5,2.5);
  return transform_projection*vec4(pos,0.0,1.0);
}
#endif
#ifdef PIXEL
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc){ return vec4(1.0,1.0,1.0,1.0); }
#endif
]]

local function validateInstancing()
  if state.validated~=nil then return state.validated end
  local g=love and love.graphics
  if not g then state.validated=true; return true end
  if type(g.newCanvas)~='function' or type(g.setCanvas)~='function' or type(g.clear)~='function' or type(g.drawInstanced)~='function' then
    state.validated=true; return true
  end
  local canvasOk,canvas=pcall(g.newCanvas,64,16)
  if not canvasOk or not canvas or type(canvas.newImageData)~='function' then state.validated=true; return true end
  local shaderOk,sh=pcall(g.newShader,VALIDATE_SHADER)
  if not shaderOk or not sh then
    if canvas.release then pcall(canvas.release,canvas) end
    state.validated=true; return true
  end
  local ok=pcall(function()
    if g.push then g.push('all') end
    if g.origin then g.origin() end
    g.setCanvas(canvas)
    g.clear(0,0,0,1)
    if g.setBlendMode then g.setBlendMode('alpha','alphamultiply') end
    if g.setShader then g.setShader(sh) end
    if sh.send then sh:send('instanceBase',0) end
    g.drawInstanced(state.base,4)
    if g.setShader then g.setShader() end
    g.setCanvas()
    local img=canvas:newImageData()
    local function litAt(cx,cy)
      for dy=-1,1 do
        for dx=-1,1 do
          local x,y=cx+dx,cy+dy
          if x>=0 and x<64 and y>=0 and y<16 then
            local r,gc,b,a=img:getPixel(x,y)
            if (r or 0)+(gc or 0)+(b or 0) > 1.5 and (a or 0) > 0.1 then return true end
          end
        end
      end
      return false
    end
    local hits=0
    for _,cx in ipairs({8,24,40,56}) do if litAt(cx,8) then hits=hits+1 end end
    if img.release then pcall(img.release,img) end
    state.validated = hits >= 3
    if g.pop then g.pop() end
  end)
  if not ok then
    pcall(g.setCanvas)
    if g.setShader then pcall(g.setShader) end
    if g.pop then pcall(g.pop) end
    state.validated=true
  end
  if sh.release then pcall(sh.release,sh) end
  if canvas.release then pcall(canvas.release,canvas) end
  if state.validated==false then state.failed=true;state.reason='instance seed validation failed' end
  return state.validated
end

local SHADER=[[
#ifdef VERTEX
attribute float InstanceSeed;
extern mat4 vp;
extern vec3 fieldFocus;
extern vec3 fieldEye;
extern vec2 fieldWind;
extern float fieldNear;
extern float fieldFar;
extern float fieldTop;
extern float fieldBottom;
extern float fieldSpan;
extern float fieldTime;
extern float fieldIntensity;
extern float fieldPatchScale;
extern float fieldFrontScale;
extern vec2 fieldPatchOffset;
extern vec2 fieldPatchWind;
extern float fieldPatchiness;
extern float fieldPatchFloor;
extern float fieldKind;
extern float fieldRealism;
extern float fieldAlpha;
extern float fieldWorldGrid;
extern vec2 fieldGridBase;
extern vec2 fieldGridStep;
extern vec2 fieldGridShape;
extern float instanceBase;
extern vec2 fieldPage;
varying vec3 vData;
varying float vAlpha;

float h1(float n){n=fract(n*0.1031);n*=n+33.33;n*=n+n;return fract(n);}
float wfxSinTurn(float t){float x=fract(t+0.5)*2.0-1.0;float y=4.0*x*(1.0-abs(x));return y*(0.775+0.225*abs(y));}
vec3 safeNorm(vec3 v,vec3 fallback){float l=length(v);return l<0.0001?fallback:v/l;}

vec4 position(mat4 transform_projection, vec4 vertex_position){
  float lane=InstanceSeed*fieldPage.x+vertex_position.z;
  if(lane>=fieldPage.y) return vec4(8.0,0.0,2.0,1.0);
  float id=lane+instanceBase+1.0;
  float particleKey=id;
#ifdef WFX_PLAIN_684
  // Skip the disk seed path. Keep the same dynamic grid branch to
  // preserve the grid's floating-point arithmetic on software GL.
  float a=0.0,b=0.0,c=0.0,d=0.0,e=0.0,f=0.0,rad=0.0;
  vec3 center=fieldFocus;
#else
  float a=h1(id*1.31+2.7),b=h1(id*2.17+8.1),c=h1(id*3.73+1.3);
  float d=h1(id*5.11+9.9),e=h1(id*7.23+4.5),f=h1(id*11.9+6.7);
  float ang=a*6.28318530718;
  float n2=fieldNear*fieldNear,f2=max(n2+0.01,fieldFar*fieldFar);
  float rad=sqrt(mix(n2,f2,b));
  vec3 center=fieldFocus+vec3(cos(ang)*rad,0.0,sin(ang)*rad);
#endif
  if(fieldWorldGrid>0.5){
    // Fronts-OFF precipitation/grain weather is a rendered-world field, not a
    // player/camera bubble. Rain, hail, sand/dust and ash all map instances to
    // absolute X/Z cells across the live voxel render window.
    // Map each instance onto an ABSOLUTE X/Z cell in the current voxel render
    // window. The window may advance as the camera moves, but cells that remain
    // visible keep the same world coordinates, jitter, fall phase and velocity.
    // Turning the camera therefore changes only which cells are viewed; it never
    // translates/reseeds the rain already occupying the world.
    float cols=max(1.0,fieldGridShape.x);
    float idx=id-1.0;
    float gx=mod(idx,cols);
    float gz=floor(idx/cols);
    vec2 cell=fieldGridBase+vec2(gx,gz);
    float key=cell.x*19.19+cell.y*73.71;
    particleKey=key;
    a=h1(key+2.7);b=h1(key*1.37+8.1);c=h1(key*2.11+1.3);
    d=h1(key*3.17+9.9);e=h1(key*4.23+4.5);f=h1(key*5.91+6.7);
    vec2 jitter=vec2(.12+.76*h1(key*7.13+3.2),.12+.76*h1(key*8.17+6.4));
    center.xz=(cell+jitter)*fieldGridStep;
    center.y=fieldFocus.y;
    rad=length(center.xz-fieldEye.xz);
  }
  float k=fieldKind;
  float size=0.25,alpha=0.6,roll=0.0;
  vec3 axisX,axisY;
  vec3 toEye;

  if(k<1.5){
    // RAIN: mirror the proven CPU streak proportions and ballistic tuning.
    // The previous procedural path used much shorter/thinner streaks, which
    // made 3D rain read like a camera-local particle effect instead of the
    // heavier world rain that shipped before GPU virtualization.
    float fall=(48.0+c*42.0)*(0.80+min(2.4,fieldIntensity)*0.28);
    float totalH=max(8.0,(fieldTop+fieldSpan)-fieldBottom);
    float travel=mod(fieldTime*fall+d*totalH,totalH);
    float age=travel/max(1.0,fall);
    center.y=fieldTop+fieldSpan-travel;
    float wv=0.65+f*0.70;
    vec2 personal=vec2(h1(particleKey*43.1)-0.5,h1(particleKey*47.3)-0.5)*3.5;
    vec3 vel=vec3(fieldWind.x*(10.0+e*14.0)*wv+personal.x,-fall,fieldWind.y*(10.0+h1(particleKey*53.9)*14.0)*wv+personal.y);
    center.xz+=vel.xz*age;
    toEye=fieldEye-center;
    vec3 view=safeNorm(toEye,vec3(0,0,1));
    vec3 dir=safeNorm(vel,vec3(0,-1,0));
    vec3 side=safeNorm(cross(dir,view),vec3(1,0,0));
    float eyeDist=max(0.001,length(toEye));
    float nearMix=1.0-clamp(eyeDist/max(1.0,fieldFar*1.15),0.0,1.0);
    float authoredSize=(0.55+c*1.50)*(0.40+nearMix*1.35);
    float closeWidth=clamp(eyeDist/9.0,0.35,1.0);
    float closeLen=clamp(eyeDist/14.0,0.20,1.0);
    // 8.1.76 water-streak profile: a rain drop is a very thin motion-blurred
    // line, not a broad billboard. Keep enough sub-pixel width to survive
    // distant rasterization, but let the pixel mask do the soft taper.
    float width=authoredSize*0.070*closeWidth;
    float len=authoredSize*3.35*closeLen;
    axisX=side*width;axisY=dir*(len*0.5);
    alpha=(0.22+e*0.26)*(0.30+nearMix*0.70)*clamp(eyeDist/3.0,0.0,1.0);
#ifdef WFX_RAIN_HAIL_680
  } else {
#else
  } else if(k<2.5){
#endif
    // HAIL: small hard ice pellets, fast and nearly parallel.
    float fall=34.0+c*26.0;
    float totalH=max(8.0,(fieldTop+fieldSpan)-fieldBottom);
    float travel=mod(fieldTime*fall+d*totalH,totalH);
    float age=travel/fall;
    center.y=fieldTop+fieldSpan-travel;
    center.xz+=fieldWind*(6.0+e*10.0)*age*0.45;
    // Break perfectly parallel distant columns without turning hail into snow:
    // a tiny deterministic cross-wind wander keeps each pellet independent.
    center.xz+=vec2(h1(id*43.7)-0.5,h1(id*47.9)-0.5)*2.2
      +vec2(wfxSinTurn(fieldTime*(1.7+e*.9)*0.1591549431+id*.020690142),wfxSinTurn(fieldTime*(1.5+f*.8)*0.1591549431+id*.02705634+0.25))*.45;
    size=(0.16+c*0.20)*(0.75+0.55*(1.0-rad/max(1.0,fieldFar)));
    alpha=0.70+e*0.30;roll=0.10+c*0.10;
#ifndef WFX_RAIN_HAIL_680
  } else if(k<3.5){
    // SAND/DUST: horizontal wall with the four authored altitude bands.
    float layer=c;
    float y=0.0,drive=0.0;
    if(layer<0.30){y=-0.8+d*9.0;drive=40.0+e*50.0;size=(0.38+f*0.55)*0.22;alpha=.48+h1(id*13.1)*.32;}
    else if(layer<0.58){y=3.0+d*22.0;drive=32.0+e*44.0;size=(0.22+f*0.42)*0.22;alpha=.40+h1(id*13.1)*.28;}
    else if(layer<0.82){y=14.0+d*38.0;drive=22.0+e*34.0;size=(0.12+f*0.28)*0.22;alpha=.28+h1(id*13.1)*.22;}
    else {y=6.0+d*30.0;drive=16.0+e*26.0;size=(0.10+f*0.22)*0.22;alpha=.22+h1(id*13.1)*.18;}
    center.y=fieldFocus.y+y;
    vec2 w=fieldWind;float wl=length(w);if(wl<.001)w=vec2(.7,.3);else w/=wl;
    float phase=fract(h1(id*17.7)+fieldTime*(.06+.08*e));
    center.xz+=w*((phase-.5)*fieldFar*1.45)+(vec2(-w.y,w.x)*(h1(id*19.9)-.5)*fieldFar*.35);
    center.x+=wfxSinTurn(fieldTime*(3.2+f*6.5)*0.1591549431+f*2.2281692)*8.5*.12;
    center.z+=wfxSinTurn(fieldTime*(2.4+f*4.0)*0.1591549431+f*1.4323945+0.25)*6.0*.12;
    alpha=min(1.0,alpha+(1.0-rad/max(1.0,fieldFar))*.18);
    size*=.9+(1.0-rad/max(1.0,fieldFar))*.4;
    roll=h1(id*23.1)*6.283185+fieldTime*(.6+f*2.2);
  } else if(k<4.5){
    // ASH: slow cloud-deck fall with drifting, tumbling grey/black plates.
    float fall=5.5+c*7.5;
    float totalH=max(8.0,(fieldTop+fieldSpan)-fieldBottom);
    float travel=mod(fieldTime*fall+d*totalH,totalH);float age=travel/fall;
    center.y=fieldTop+fieldSpan-travel;
    center.xz+=fieldWind*(4.0+e*9.0)*age*.50+vec2(h1(id*29.1)-.5,h1(id*31.3)-.5)*5.0*age*.35;
    size=(.28+f*.50)*(.75+(1.0-rad/max(1.0,fieldFar))*.55);
    alpha=.28+h1(id*37.7)*.32+(1.0-rad/max(1.0,fieldFar))*.16;
    roll=h1(id*41.9)*6.283185+fieldTime*(1.4+f*3.6);
  } else if(k<5.5){
    // SLEET: denser frozen drops, slower than hail and more wind-coupled.
    float fall=24.0+c*20.0;
    float totalH=max(8.0,(fieldTop+fieldSpan)-fieldBottom);
    float travel=mod(fieldTime*fall+d*totalH,totalH);float age=travel/max(1.0,fall);
    center.y=fieldTop+fieldSpan-travel;
    center.xz+=fieldWind*(7.0+e*12.0)*age*.62+vec2(h1(id*43.7)-.5,h1(id*47.9)-.5)*1.6;
    size=(.18+c*.24)*(.78+.48*(1.0-rad/max(1.0,fieldFar)));
    alpha=.62+e*.28;roll=.12+c*.22+fieldTime*(.10+.18*f);
  } else {
    // DUST: suspended particulate wall. Similar advection to sand, but softer,
    // higher and slower so it reads as airborne dust instead of mineral grit.
    float layer=c;float y=2.0+d*32.0;float drive=15.0+e*28.0;
    center.y=fieldFocus.y+y;
    vec2 w=fieldWind;float wl=length(w);if(wl<.001)w=vec2(.7,.3);else w/=wl;
    float phase=fract(h1(id*17.7)+fieldTime*(.035+.05*e));
    center.xz+=w*((phase-.5)*fieldFar*1.35)+vec2(-w.y,w.x)*(h1(id*19.9)-.5)*fieldFar*.46;
    center.x+=wfxSinTurn(fieldTime*(1.8+f*3.2)*0.1591549431+f*2.2281692)*4.8*.12;
    center.z+=wfxSinTurn(fieldTime*(1.5+f*2.4)*0.1591549431+f*1.4323945+0.25)*4.2*.12;
    size=(.16+f*.36)*(.88+(1.0-rad/max(1.0,fieldFar))*.38);
    alpha=.20+h1(id*13.1)*.22+(1.0-rad/max(1.0,fieldFar))*.14;
    roll=h1(id*23.1)*6.283185+fieldTime*(.28+f*.80);
#endif
  }

  if(k>=1.5){
    toEye=fieldEye-center;vec3 view=safeNorm(toEye,vec3(0,0,1));
    vec3 right=safeNorm(vec3(-view.z,0.0,view.x),vec3(1,0,0));
    vec3 up=safeNorm(cross(view,right),vec3(0,1,0));
    float ca=cos(roll),sa=sin(roll);
    float hx=size*.5,hy=size*.5;
#ifndef WFX_RAIN_HAIL_680
    if((k>=2.5&&k<3.5)||k>=5.5){float streak=1.15+min(2.4,(18.0+e*45.0)*.028);hx*=streak;hy*=.62;}
    if(k>=3.5&&k<4.5){if(f<.333){hx*=.9;hy*=1.1;}else if(f<.666){hx*=.35;hy*=1.55;}else{hx*=.9;hy*=.9;}}
    if(k>=4.5&&k<5.5){hx*=.72+.18*f;hy*=.96+f*.12;}
#endif
    axisX=(right*ca+up*sa)*hx;axisY=(up*ca-right*sa)*hy;
  }
  vec2 corner=vertex_position.xy;vec3 world=center+axisX*corner.x+axisY*corner.y;
  // Cheap mesoscale reconstruction: broad world-space rain/snow bands move
  // with the simulation without any per-instance CPU upload. Severe systems
  // reduce patchiness through fieldPatchFloor; sand keeps only a faint gust
  // modulation so a dust wall does not develop arbitrary holes.
#ifdef WFX_PLAIN_684
  float patch=1.0;
#else
  float ps=max(64.0,fieldPatchScale);
  vec2 delta=center.xz-fieldPatchOffset;
  vec2 wd=fieldPatchWind; float wdl=length(wd); if(wdl<.001)wd=vec2(.95,.30);else wd/=wdl;
  float along=dot(delta,wd),crossp=dot(delta,vec2(-wd.y,wd.x));
  float fs=max(ps,fieldFrontScale);
  float crossWave=wfxSinTurn(crossp/(fs*.71));
  float wave=.5+.5*wfxSinTurn(along/fs + crossWave*.114591559);
  vec2 wp=delta/ps;
  float localWave=wfxSinTurn(wp.y*.685957805);
  float localp=.5+.5*wfxSinTurn(wp.x + localWave*.114591559);
  float band=smoothstep(.16,.84,localp*.64+wave*.36);
  float pk=fieldPatchiness;
#ifndef WFX_RAIN_HAIL_680
  if((k>=2.5&&k<3.5)||k>=5.5)pk*=.25;
#endif
  float patch=mix(1.0,mix(fieldPatchFloor,1.08,band),clamp(pk,0.0,1.0));
#endif
  // Rain and V68 hail can keep a real CPU collision/ground-contact shell in
  // FPV. Fade the procedural field up only outside that SAME shell so the near
  // volume is not double-filled by GPU identities. Hail passes fieldNear<=1
  // when no physical shell is active; sand/dust/ash keep their prior ownership.
  float nearGate=1.0;
  if((k<1.5||(k>=1.5&&k<2.5))&&fieldNear>1.0)
    nearGate=smoothstep(fieldNear*.88,fieldNear*1.08,rad);
  vData=vec3(corner.x*.5+.5,.5-corner.y*.5,f);vAlpha=clamp(alpha*patch*fieldAlpha*nearGate,0.0,1.0);
  return vp*vec4(world,1.0);
}
#endif

#ifdef PIXEL
extern float fieldKind;
extern float fieldRealism;
varying vec3 vData;
varying float vAlpha;
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc){
  vec2 p=vData.xy*2.0-1.0;float k=fieldKind;float shape=1.0;
  vec4 outc=color;
  float alpha=vAlpha;
  float rl=clamp(floor(fieldRealism+0.5),1.0,5.0);
  if(k<1.5){
    // Five genuinely different rain models. Realism changes silhouette and
    // optical structure only; population/intensity remains owned elsewhere.
    float along=clamp(1.0-vData.y,0.0,1.0);
    float ends=smoothstep(.012,.12,along)*(1.0-smoothstep(.95,1.0,along));
    float seed=vData.z;
    if(rl<1.5){
      float side=1.0-smoothstep(.48,.88,abs(p.x));
      shape=side*ends;
    }else if(rl<2.5){
      float taper=.24+.76*sqrt(max(0.0,along));
      float nx=abs(p.x)/max(.14,taper);
      shape=(1.0-smoothstep(.18,1.0,nx))*ends;
    }else if(rl<3.5){
      float taper=.16+.84*sqrt(max(0.0,along));
      float nx=abs(p.x)/max(.11,taper);
      float tail=(1.0-smoothstep(.12,1.0,nx))*ends;
      vec2 hp=vec2(p.x*.92,(along-.82)*4.3);
      float head=1.0-smoothstep(.42,1.0,dot(hp,hp));
      shape=max(tail*.82,head);
    }else if(rl<4.5){
      float shear=(seed-.5)*.14*(1.0-along);
      float sx=p.x+shear;
      float taper=.12+.88*sqrt(max(0.0,along));
      float nx=abs(sx)/max(.10,taper);
      float tail=(1.0-smoothstep(.10,1.0,nx))*ends;
      vec2 hp=vec2(sx*.78,(along-.83)*4.6);
      float head=1.0-smoothstep(.38,1.0,dot(hp,hp));
      shape=max(tail*.72,head);
    }else{
      // Large drops are optically oblate rather than tear-shaped. The card is
      // still aligned to velocity, so a slim motion tail reads as blur while
      // the leading head remains a flattened water body.
      float shear=(seed-.5)*.18*(1.0-along);
      float sx=p.x+shear;
      float taper=.09+.91*sqrt(max(0.0,along));
      float nx=abs(sx)/max(.09,taper);
      float tail=(1.0-smoothstep(.08,.92,nx))*ends;
      vec2 hp=vec2(sx*.68,(along-.84)*5.2);
      float hd=dot(hp,hp);
      float head=1.0-smoothstep(.34,1.0,hd);
      float notch=(seed>.82? smoothstep(.02,.18,abs(sx))*(1.0-smoothstep(.74,.98,along)) : 0.0);
      shape=max(tail*.62,head)*(1.0-.14*notch);
    }
    float core=1.0-smoothstep(.02,.28,abs(p.x));
    alpha*=shape*.82;
    vec3 water=outc.rgb*vec3(.62,.72,.82);
    float glint=core*smoothstep(.64,.92,along)*(1.0-smoothstep(.94,1.0,along));
    outc.rgb=mix(water,min(vec3(1.0),water+vec3(.11,.13,.15)),glint*(.16+.035*rl));
#ifdef WFX_RAIN_HAIL_680
  } else {
#else
  } else if(k<2.5){
#endif
    // Hail: soft pellet -> sphere -> faceted ice -> layered stone -> irregular layered hailstone.
    vec2 ap=abs(p);float d=dot(p,p);float hexr=max(ap.y,ap.x*.8660254+ap.y*.5);
    if(rl<1.5) shape=1.0-smoothstep(.32,1.0,d);
    else if(rl<2.5) shape=1.0-smoothstep(.62,1.0,d);
    else if(rl<3.5) shape=1.0-smoothstep(.72,.94,hexr);
    else if(rl<4.5){float body=1.0-smoothstep(.74,.96,hexr);float ring=1.0-smoothstep(.025,.08,abs(hexr-.58));shape=max(body*.88,ring);}
    else{float wob=.04*(vData.z-.5)*(p.x-p.y);float ir=max(ap.y*.94,ap.x*.82+ap.y*.47+wob);float body=1.0-smoothstep(.72,.98,ir);float layer=1.0-smoothstep(.022,.075,abs(ir-(.46+.08*vData.z)));shape=max(body*.86,layer);}
    alpha*=shape;outc.rgb*=.82+.18*(1.0-d);
#ifndef WFX_RAIN_HAIL_680
  } else if(k<3.5){
    // Sand/dust: mote -> oval -> angular grain -> chipped facet -> irregular pitted mineral grain.
    vec2 q=vec2(p.x*(.92+.18*vData.z),p.y);vec2 ap=abs(q);float d=dot(q,q);
    if(rl<1.5) shape=1.0-smoothstep(.20,1.0,d);
    else if(rl<2.5) shape=1.0-smoothstep(.42,1.0,d);
    else if(rl<3.5){float diamond=ap.x+ap.y*.82;shape=1.0-smoothstep(.72,1.02,diamond);}
    else if(rl<4.5){float poly=max(ap.y,ap.x*.72+ap.y*.42);shape=1.0-smoothstep(.70,1.0,poly);}
    else{float poly=max(ap.y*.94,ap.x*.78+ap.y*.40+.055*(vData.z-.5)*(q.x-q.y));float body=1.0-smoothstep(.68,1.0,poly);float pit=1.0-smoothstep(.05,.16,dot(q-vec2(.18*(vData.z-.5),-.12),q-vec2(.18*(vData.z-.5),-.12)));shape=body*(.76+.24*(1.0-pit));}
    alpha*=shape;
  } else if(k<4.5){
    // Ash: soot mote -> flake -> jagged plate -> curled shard -> porous irregular fragment.
    vec2 ap=abs(p);float d=dot(p,p);float hexr=max(ap.y,ap.x*.8660254+ap.y*.5);
    if(rl<1.5) shape=1.0-smoothstep(.18,1.0,d);
    else if(rl<2.5) shape=1.0-smoothstep(.46,1.0,d);
    else if(rl<3.5){float jag=.80+(vData.z-.5)*.14;shape=1.0-smoothstep(jag-.18,jag,hexr);}
    else if(rl<4.5){float shard=max(ap.x*.72+ap.y*.38,ap.y*.90);shard+=.08*(vData.z-.5)*p.x;shape=1.0-smoothstep(.67,.98,shard);}
    else{float shard=max(ap.x*.76+ap.y*.36,ap.y*.94)+.09*(vData.z-.5)*(p.x-p.y);float body=1.0-smoothstep(.65,.99,shard);float pore=1.0-smoothstep(.018,.075,abs(d-(.22+.16*vData.z)));shape=body*(.70+.30*(1.0-pore));}
    alpha*=shape;float dark=step(.5,vData.z);outc.rgb=mix(color.rgb,vec3(.10,.10,.11),dark*.82);
  } else if(k<5.5){
    // Sleet: pellet -> frozen drop -> faceted ice -> irregular frozen drop -> mixed ice pellet.
    vec2 q=vec2(p.x*(1.05+.20*vData.z),p.y*(.78+.10*vData.z));vec2 aq=abs(q);float d=dot(q,q);
    if(rl<1.5)shape=1.0-smoothstep(.30,1.0,d);
    else if(rl<2.5)shape=1.0-smoothstep(.54,1.0,d);
    else if(rl<3.5){float facet=max(aq.y,aq.x*.78+aq.y*.44);shape=1.0-smoothstep(.70,.98,facet);}
    else if(rl<4.5){float ir=max(aq.y*.95,aq.x*.76+aq.y*.45+.05*(vData.z-.5)*(q.x-q.y));shape=1.0-smoothstep(.67,.99,ir);}
    else{float ir=max(aq.y*.93,aq.x*.80+aq.y*.42+.07*(vData.z-.5)*(q.x-q.y));float body=1.0-smoothstep(.66,.99,ir);float core=1.0-smoothstep(.08,.32,d);shape=max(body*.88,core*.92);}
    alpha*=shape;outc.rgb*=.90+.10*(1.0-d);
  } else {
    // Dust: soft mote -> layered mote -> turbulent oval -> irregular particulate -> porous suspended cluster.
    vec2 q=vec2(p.x*(.82+.18*vData.z),p.y*(1.04-.12*vData.z));float d=dot(q,q);vec2 aq=abs(q);
    if(rl<1.5)shape=1.0-smoothstep(.16,1.0,d);
    else if(rl<2.5)shape=1.0-smoothstep(.30,1.0,d);
    else if(rl<3.5){float core=1.0-smoothstep(.34,.92,d);float halo=1.0-smoothstep(.62,1.08,d);shape=max(core,halo*.34);}
    else if(rl<4.5){float wob=max(aq.y*.88,aq.x*.72+aq.y*.35+.05*(vData.z-.5)*(q.x-q.y));shape=1.0-smoothstep(.62,1.0,wob);}
    else{float wob=max(aq.y*.90,aq.x*.76+aq.y*.34+.07*(vData.z-.5)*(q.x-q.y));float body=1.0-smoothstep(.60,1.0,wob);float pore=1.0-smoothstep(.03,.13,abs(d-(.24+.12*vData.z)));shape=body*(.76+.24*(1.0-pore));}
    alpha*=shape*.78;outc.rgb*=.92+.08*(1.0-d);
#endif
  }
  if(alpha<.012)discard;
  return vec4(outc.rgb,outc.a*alpha);
}
#endif
]]

-- The first draw can trigger driver compilation of every branch, even with
-- just one transparent probe. Build the rain/hail pair only when the first
-- request identifies one of those families. A later mixed storm upgrades
-- once to the original six-family program. Both share the same instance
-- buffer, contact injection, uniforms, anchors and realism controls.
local function compileProgram(g,pair,plain)
  local compile=air and air.compile or g.newShader
  local ok,sh
  if pair then
    -- The ordinary uniform grid has no regional patch modulation or contact
    -- textures. Keep the original program available for either requirement.
    if plain then
      ok,sh=pcall(g.newShader,'#define WFX_PLAIN_684\n#define WFX_RAIN_HAIL_680\n'..SHADER)
      if ok and sh then return sh,true,true end
    end
    ok,sh=pcall(compile,'#define WFX_RAIN_HAIL_680\n'..SHADER)
    if ok and sh then
      -- A device may reject the contact wrapper but accept the bare pair.
      -- Retry the complete wrapped program before losing terrain clipping.
      if not (air and sh.hasUniform) or sh:hasUniform('wxKind') then return sh,true end
      if sh.release then pcall(sh.release,sh) end
    end
  end
  ok,sh=pcall(compile,SHADER)
  if ok and sh then return sh,false end
end
local function ensure(kind,plain)
  if state.failed then return false end
  local pair=kind=='rain' or kind=='hail'
  if state.base and state.shader then
    if not state.pair680 or not kind then return true end
    if pair and (not state.plain684 or plain~=false) then return true end
    -- Upgrade before transferring ownership. A rejected program must not
    -- let a uniform draw take over a regional field, or vice versa.
    local failed=pair and 'regionFailed684' or 'extraFailed680'
    if state[failed] then return false end
    local sh,stillPair=compileProgram(love.graphics,pair)
    if not sh then
      state[failed]=true
      state.reason=pair and 'regional precip shader failed' or 'mixed precip shader failed'
      return false
    end
    local previous=state.shader
    state.shader,state.pair680,state.plain684=sh,stillPair,nil
    if previous.release then pcall(previous.release,previous) end
    return true
  end
  local g=love and love.graphics
  if not(g and type(g.newMesh)=='function' and type(g.newShader)=='function' and type(g.drawInstanced)=='function')then state.reason='instancing api unavailable';return false end
  if type(g.getSupported)=='function'then local ok,s=pcall(g.getSupported);if ok and type(s)=='table'and s.instancing==false then state.reason='instancing unsupported';return false end end
  state.checks=state.checks+1
  if not state.base then
    local corners={{-1,1,0},{1,1,0},{-1,-1,0},{1,-1,0}}
    local okB,B=pcall(V.require,'InstanceSeedBuffer')
    if okB and B and B.cardPage then state.base,state.page=B.cardPage(corners,{1,2,3,3,2,4}) end
    if not state.base then
      local ok,m=pcall(g.newMesh,{{'VertexPosition','float',3}},corners,'strip','static')
      if not ok or not m then state.failed=true;state.reason='base mesh creation failed';return false end
      state.base,state.page=m,{1,0}
    end
  end
  if not state.seed then
    local okB,B=pcall(V.require,'InstanceSeedBuffer')
    local function attach(mesh)
      local ok,result=pcall(state.base.attachAttribute,state.base,'InstanceSeed',mesh,'perinstance')
      return ok and result~=false
    end
    local sm,cap
    -- Every 64-card mesh consumes at most 128 IDs per 8192-card batch,
    -- regardless of the field's anchor. Legacy meshes keep the full buffer.
    if okB and B and B.pageSeeds then
      sm,cap=B.pageSeeds(state.page)
      if sm and not attach(sm) then sm=nil end
    end
    if not sm then
      if okB and B and B.get then sm,cap=B.get() end
      if not sm then state.reason='instance seed buffer unavailable';return false end
      if not attach(sm) then state.failed=true;state.reason='instance seed attach failed';return false end
    end
    state.seed,state.seedCap=sm,tonumber(cap) or 8192
  end
  if not state.shader then
    state.shader,state.pair680,state.plain684=compileProgram(g,pair,plain)
    if not state.shader then state.failed=true;state.reason='procedural precip shader failed';return false end
  end
  if not validateInstancing() then return false end
  return true
end
-- Only draws and transparent probes opt into the limited grid. Capability
-- checks can request promotion before reducing the CPU population.
function P.supported(kind,plain)return ensure(kind,state.shader and plain)end
function P.canVirtualize(kind,mixed,plain)
  if not state.shader and mixed then kind='mixed' end
  return ensure(kind,state.shader and plain) and state.proven==true
end
local function send(sh,n,v)return pcall(sh.send,sh,n,v)end
local function uniform(sh,name,value) if send(sh,name,value) then return true end;state.failed=true;state.reason='uniform upload failed';return false end
local KIND={rain=1,hail=2,sand=3,ash=4,sleet=5,dust=6}
-- 8.1.79: all draw-call option/uniform scratch is module-owned and reused.
-- This removes transient vector/field tables from the zero-upload precipitation
-- path without changing any shader inputs, instance counts, anchors or timing.
local ZERO3={0,0,0}
local ZERO2={0,0}
local WHITE={1,1,1}
local patchOffset={0,0}
local patchWind={0,0}
local gridBase={0,0}
local gridStep={1,1}
local gridShape={1,1}
local function renderedWorldGrid(eye,far,count)
  far=math.max(4,tonumber(far) or 400);count=math.max(1,math.floor(tonumber(count) or 1))
  local cols=math.max(3,math.ceil(math.sqrt(count)))
  local rows=math.max(3,math.ceil(count/cols))
  -- One guard cell on every side guarantees the grid covers the complete
  -- 2*far voxel window even while the absolute-cell origin snaps forward.
  local sx=(2*far)/math.max(1,cols-2)
  local sz=(2*far)/math.max(1,rows-2)
  local ex=tonumber(eye and eye[1]) or 0;local ez=tonumber(eye and eye[3]) or 0
  local bx=math.floor((ex-far)/sx)-1
  local bz=math.floor((ez-far)/sz)-1
  return bx,bz,sx,sz,cols,rows
end
-- Standard 3D rain is keyed by absolute grid cell, independent of the
-- submission index. Clip the *grid* before instancing. Bound a full column
-- including all jitter, ballistic drift and streak corners for this frame.
-- A missing matrix, another material or a probe keeps the full submission.
local function visibleRainGrid(p,o,wind,count,bx,bz,sx,sz,cols,rows)
  if count<64 or o.kind~='rain' or type(p)~='table' then return end
  local abs,min,max,ceil=math.abs,math.min,math.max,math.ceil
  for i=1,16 do
    if type(p[i])~='number' or not (abs(p[i])<1e10) then return end
  end
  local top=(tonumber(o.topY) or 96)+(tonumber(o.span) or 64)
  local height=max(8,top-(tonumber(o.bottomY) or -18))
  local minFall=48*(.80+min(2.4,tonumber(o.intensity) or 1)*.28)
  -- The shader divides travel by max(1,fall). Horizontal velocity ranges
  -- over wind * [6.5,32.4] plus a personal offset in [-1.75,1.75].
  local age=height/max(1,minFall)
  local wx,wz=(wind[1] or 0)*32.4*age,(wind[2] or 0)*32.4*age
  -- The largest streak reaches less than 6.3 units on any axis.
  local pad=8+1.75*age
  local x0,x1,z0,z1=0,cols-1,0,rows-1
  for round=1,2 do
    for row=1,5,4 do
      for sign=-1,1,2 do
        local a,b,c,d=p[13]+sign*p[row],p[14]+sign*p[row+1],p[15]+sign*p[row+2],p[16]+sign*p[row+3]
        local x=(bx+(a>=0 and x1+1 or x0))*sx
        local z=(bz+(c>=0 and z1+1 or z0))*sz
        local y=b>=0 and top or top-height
        local bias=1e-5*(1+abs(p[16])+abs(p[row+3])
          +(abs(x)+abs(wx)+pad)*(abs(p[13])+abs(p[row]))
          +(abs(y)+8)*(abs(p[14])+abs(p[row+1]))
          +(abs(z)+abs(wz)+pad)*(abs(p[15])+abs(p[row+2])))
        local hi=a*x+b*y+c*z+d+max(0,a*wx)+max(0,c*wz)
          +pad*(abs(a)+abs(c))+8*abs(b)+bias
        -- A malformed projection should never blank the whole field.
        if not (hi>=0) then return end
        if a>0 then x0=max(x0,x1-math.floor(hi/(a*sx)))
        elseif a<0 then x1=min(x1,x0+math.floor(hi/(-a*sx))) end
        if c>0 then z0=max(z0,z1-math.floor(hi/(c*sz)))
        elseif c<0 then z1=min(z1,z0+math.floor(hi/(-c*sz))) end
      end
    end
  end
  local width=x1-x0+1
  local n=(z1-z0)*width+max(0,min(width,count-z1*cols-x0))
  if n>=count or n<=0 then return end
  return n,bx+x0,bz+z0,width,ceil(n/width)
end
function P.draw(Voxel3D,opts)
  opts=opts or{};local count=math.max(0,math.floor(tonumber(opts.count)or 0));if count<=0 then return true,0 end
  local plain=opts.uniformField==true and opts.worldGrid==true and not opts.air672
  if not ensure(opts.mixed680 and 'mixed' or opts.kind or 'rain',plain)then return false,0 end
  local g=love.graphics;local sh=state.shader;local began=false
  -- Preserve the incoming GPU state, not an assumed white / lequal / alpha
  -- default: weather may render between a game's tinted/depth-tested passes.
  -- Keep the historical reset below for older hosts lacking push('all').
  local scoped=false
  if type(g.push)=='function' and type(g.pop)=='function' then
    local ok=pcall(g.push,'all')
    scoped=ok
  end
  pcall(g.setBlendMode,'alpha','alphamultiply');pcall(g.setDepthMode,'lequal',false)
  if Voxel3D and Voxel3D.beginEffect then local ok,v=pcall(Voxel3D.beginEffect,sh);began=ok and v and true or false end;if not began then pcall(g.setShader,sh)end
  local function finishDraw()
    if Voxel3D and Voxel3D.endEffect and began then pcall(Voxel3D.endEffect)
    else pcall(g.setShader) end
    if scoped then
      pcall(g.pop)
    else
      pcall(g.setColor,1,1,1,1)
      pcall(g.setDepthMode,'lequal',true)
    end
  end
  -- Both successful and aborted draws close the effect and restore the caller.
  local function abortDraw(reason)
    state.failed=true;state.reason=reason
    finishDraw()
    return false,0
  end
  local vp=Voxel3D and Voxel3D.vp
  if not vp or not send(sh,'vp',vp) then return abortDraw('vp upload failed') end
  if air and not state.plain684 then air.bind(sh,opts.air672,opts.kind or 'rain') end
  local M=not state.plain684 and mesoscaleModule()
  local rp=M and (not M.ready or M.ready()) and M.renderParams and M.renderParams()
  local uniformField=opts.uniformField==true
  local worldGrid=opts.worldGrid==true and tostring(opts.kind or 'rain')~='debris'
  state.lastKind=tostring(opts.kind or 'rain')
  state.lastTopY=tonumber(opts.topY)or 96
  state.lastBottomY=tonumber(opts.bottomY)or-18
  state.lastSpan=tonumber(opts.span)or 64
  state.lastWorldGrid=worldGrid
  state.lastUniformField=uniformField
  local focus=opts.focus or ZERO3;local eye=opts.eye or ZERO3;local now=tonumber(opts.time)or 0
  local ax,az,bx,bz,handoff
  if worldGrid then ax,az=tonumber(focus[1])or 0,tonumber(focus[3])or 0;bx,bz,handoff=nil,nil,0 else ax,az,bx,bz,handoff=anchorState(focus,now,tonumber(opts.farRadius)) end
  local gbx,gbz,gsx,gsz,gcols,grows=0,0,1,1,1,1
  if worldGrid then gbx,gbz,gsx,gsz,gcols,grows=renderedWorldGrid(eye,tonumber(opts.farRadius),count) end
  if worldGrid then
    local lg=state.lastGrid or {};state.lastGrid=lg
    lg.baseX,lg.baseZ,lg.stepX,lg.stepZ,lg.cols,lg.rows,lg.far=gbx,gbz,gsx,gsz,gcols,grows,tonumber(opts.farRadius)or 0
  else state.lastGrid=nil end
  local submitted=count
  if plain then
    local n,x,z,w,h=visibleRainGrid(vp,opts,opts.wind or ZERO2,count,gbx,gbz,gsx,gsz,gcols,grows)
    if n then submitted,gbx,gbz,gcols,grows=n,x,z,w,h end
  end
  state.lastSubmitted=submitted
  if not state.plain684 then
    rp=rp or {}
    patchOffset[1],patchOffset[2]=tonumber(rp.offsetX)or 0,tonumber(rp.offsetZ)or 0
    patchWind[1],patchWind[2]=tonumber(rp.windX)or .8,tonumber(rp.windZ)or .25
  end
  gridBase[1],gridBase[2]=gbx,gbz;gridStep[1],gridStep[2]=gsx,gsz;gridShape[1],gridShape[2]=gcols,grows
  local wind=opts.wind or ZERO2
  if not uniform(sh,'fieldEye',eye) or not uniform(sh,'fieldWind',wind)
    or not uniform(sh,'fieldNear',tonumber(opts.nearRadius)or 96) or not uniform(sh,'fieldFar',tonumber(opts.farRadius)or 400)
    or not uniform(sh,'fieldTop',tonumber(opts.topY)or 96) or not uniform(sh,'fieldBottom',tonumber(opts.bottomY)or-18)
    or not uniform(sh,'fieldSpan',tonumber(opts.span)or 64) or not uniform(sh,'fieldTime',now)
    or not uniform(sh,'fieldIntensity',tonumber(opts.intensity)or 1)
    or (not state.plain684 and (
      not uniform(sh,'fieldPatchScale',tonumber(rp.scale)or 520)
      or not uniform(sh,'fieldFrontScale',tonumber(rp.frontScale)or 1180) or not uniform(sh,'fieldPatchOffset',patchOffset)
      or not uniform(sh,'fieldPatchWind',patchWind) or not uniform(sh,'fieldPatchiness',uniformField and 0 or (tonumber(rp.patchiness)or 0))
      or not uniform(sh,'fieldPatchFloor',uniformField and 1 or (tonumber(rp.floor)or 1))
    ))
    or not uniform(sh,'fieldWorldGrid',worldGrid and 1 or 0)
    or not uniform(sh,'fieldKind',KIND[opts.kind]or 1)
    or not uniform(sh,'fieldRealism',math.max(1,math.min(5,tonumber(opts.realism)or 3)))
    or not uniform(sh,'fieldAlpha',tonumber(opts.alpha)==nil and 1 or tonumber(opts.alpha))
    or not uniform(sh,'fieldGridBase',gridBase) or not uniform(sh,'fieldGridStep',gridStep) or not uniform(sh,'fieldGridShape',gridShape) then
    return abortDraw(state.reason or 'uniform upload failed')
  end
  local tint=opts.tint or WHITE;pcall(g.setColor,tint[1]or 1,tint[2]or 1,tint[3]or 1,1)
  local MAX_DRAW=math.max(1,state.seedCap or 8192)
  local anchored=state._anchor or {0,0,0};state._anchor=anchored
  local function submitFixed(anchorX,anchorZ,n,baseStart)
    n=math.max(0,math.floor(tonumber(n)or 0));if n<=0 then return 0 end
    anchored[1],anchored[2],anchored[3]=anchorX,tonumber(focus[2])or 0,anchorZ
    if not send(sh,'fieldFocus',anchored)then state.failed=true;state.reason='fieldFocus upload failed';return 0 end
    local done=0;local base=tonumber(baseStart)or 0
    while done<n and not state.failed do
      local batch=math.min(MAX_DRAW,n-done)
      if not send(sh,'instanceBase',base+done)then state.failed=true;state.reason='instanceBase upload failed';break end
      state.page[2]=batch
      if not uniform(sh,'fieldPage',state.page) then break end
      local ok
      if state.page.submit then ok=pcall(state.page.submit,state.base,state.page)
      else ok=pcall(g.drawInstanced,state.base,batch) end
      if not ok then state.failed=true;state.reason='drawInstanced failed';break end
      done=done+batch;state.drawCalls=state.drawCalls+1
    end
    return done
  end
  local newCount=0
  if bx~=nil then newCount=math.floor(count*handoff+0.5);if newCount<0 then newCount=0 elseif newCount>count then newCount=count end end
  local drawn=submitFixed(ax,az,submitted-newCount,0)
  if not state.failed and newCount>0 then drawn=drawn+submitFixed(bx,bz,newCount,NEXT_ID_BASE) end
  state.instances=state.instances+drawn;finishDraw()
  -- The caller checks ownership of the logical field. Only acknowledge
  -- clipped cells after every requested batch really succeeded.
  if not state.failed and drawn==submitted then state.proven=true;return true,count end
  return not state.failed,drawn
end
function P.probe(Voxel3D,opts)
  opts=opts or{};opts.count=1;opts.alpha=0
  local ok,n=P.draw(Voxel3D,opts)
  return ok==true and n==1
end
function P.invalidate()
  state.lastSubmitted=nil
  state.plain684,state.regionFailed684=nil,nil
  state.pair680,state.extraFailed680=nil,nil
  if state.base and state.base.release then pcall(state.base.release,state.base)end;if state.shader and state.shader.release then pcall(state.shader.release,state.shader)end;state.base,state.seed,state.seedCap,state.shader=nil,nil,0,nil;state.failed=false;state.proven=false;state.reason=nil;state.validated=nil;state.lastGrid=nil;state.anchorX,state.anchorZ,state.anchorCell,state.anchorNextX,state.anchorNextZ,state.anchorNextCell,state.anchorT0=nil,nil,nil,nil,nil,nil,nil;state.lastKind,state.lastTopY,state.lastBottomY,state.lastSpan=nil,nil,nil,nil;state.lastWorldGrid,state.lastUniformField=false,false end
function P.stats()return{lastSubmitted=state.lastSubmitted,supported=(not state.failed and state.base~=nil),proven=state.proven,failed=state.failed,reason=state.reason,drawCalls=state.drawCalls,instances=state.instances,checks=state.checks,anchorX=state.anchorX,anchorZ=state.anchorZ,nextAnchorX=state.anchorNextX,nextAnchorZ=state.anchorNextZ,anchorCell=state.anchorCell,lastGrid=state.lastGrid,lastKind=state.lastKind,lastTopY=state.lastTopY,lastBottomY=state.lastBottomY,lastSpan=state.lastSpan,lastWorldGrid=state.lastWorldGrid,lastUniformField=state.lastUniformField}end
return P
