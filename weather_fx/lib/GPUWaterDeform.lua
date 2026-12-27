-- Weather FX 8.5.5 GPU physical-water deformation prototype.
--
-- This module is deliberately NOT wired into production drawing yet. It defines
-- the exact immutable vertex payload + wave-state uniform contract needed to move
-- ConnectedWater3D's deterministic per-vertex wave evaluation to a vertex shader,
-- while keeping the existing CPU implementation as the qualification oracle.
-- Host Water shader composition/ownership must be proven before activation.
local V=...
local G={MAX_TRAINS=5}
local sin,cos,sqrt,min,max=math.sin,math.cos,math.sqrt,math.min,math.max
local state={trains={},bend={0,0,0,0},swell={0,0,0,0},time=0,height=0,outerHeight=0,tideDelta=0}
local function num(v) v=tonumber(v);return (v and v==v and v~=math.huge and v~=-math.huge) and v or 0 end
local function copy4(dst,src)
  dst[1],dst[2],dst[3],dst[4]=num(src and src[1]),num(src and src[2]),num(src and src[3]),num(src and src[4]);return dst
end
function G.pack(Water,t,h,outerH,tideDelta,out)
  out=out or state;out.trains=out.trains or {}
  local src=Water and Water.WAVE_TRAINS or {}
  for i=1,G.MAX_TRAINS do local d=out.trains[i] or {};out.trains[i]=d;copy4(d,src[i]) end
  out.trainCount=min(G.MAX_TRAINS,#src)
  out.bend=copy4(out.bend or {},Water and Water.WAVE_BEND)
  out.swell=copy4(out.swell or {},Water and Water.WAVE_SWELL)
  out.time=num(t);out.height=num(h);out.outerHeight=num(outerH);out.tideDelta=num(tideDelta)
  return out
end
local function sample(st,x,z,h)
  x,z,h=num(x),num(z),num(h);local sum,sx,sz=0,0,0
  local b=st.bend;local sw=st.swell;local t=st.time
  local bendPhase=b[4]~=0 and b[4]*sin(x*b[1]+z*b[2]+t*b[3]) or 0
  local env=1;if sw[4]~=0 then env=1-sw[4]*(0.5+0.5*sin(x*sw[1]+z*sw[2]+t*sw[3])) end
  for i=1,st.trainCount do
    local tr=st.trains[i];local kx,kz,speed,weight=tr[1],tr[2],tr[3],tr[4]
    local phase=x*kx+z*kz+t*speed
    if i==1 then phase=phase+bendPhase;sum=sum+sin(phase)*weight*env else sum=sum+sin(phase)*weight end
    if h>0 then
      local kl=sqrt(kx*kx+kz*kz)
      if kl>1e-7 then local q=.20*h*weight*cos(phase);sx=sx-(kx/kl)*q;sz=sz-(kz/kl)*q end
    end
  end
  if h>0 then local lim=min(1.75,.30*h);local l2=sx*sx+sz*sz;if l2>lim*lim and l2>0 then local l=sqrt(l2);sx,sz=sx*lim/l,sz*lim/l end end
  return max(0,min(1,sum*.5+.5)),sx,sz
end
function G.sampleCPU(st,x,z,h) return sample(st,x,z,h==nil and st.height or h) end
-- Static-vertex CPU mirror of the proposed shader. The caller supplies the same
-- precompiled shoreline/seam descriptors ConnectedWater3D currently owns.
function G.vertexCPU(st,x,z,pin,seamAx,seamAz,seamBx,seamBz,seamAlpha,seamWeight)
  pin=num(pin);seamAlpha=num(seamAlpha);seamWeight=num(seamWeight)
  local raw,sx,sz=sample(st,x,z,st.height)
  local px=x+sx*pin;local pz=z+sz*pin;local py=-2+raw*st.height
  if seamWeight~=0 then
    local ar,asx,asz=sample(st,seamAx,seamAz,st.outerHeight)
    local br,bsx,bsz=sample(st,seamBx,seamBz,st.outerHeight)
    local oraw=ar+(br-ar)*seamAlpha;local osx=asx+(bsx-asx)*seamAlpha;local osz=asz+(bsz-asz)*seamAlpha
    px=px+(osx-sx*pin)*seamWeight
    py=py+(st.tideDelta+(oraw-.5)*st.outerHeight-(raw-.5)*st.height)*seamWeight
    pz=pz+(osz-sz*pin)*seamWeight
  end
  return px,py,pz
end
function G.vertexFormat(baseFormat)
  local f={};for i,v in ipairs(baseFormat or {}) do f[#f+1]=v end
  f[#f+1]={"WfxShorePin","float",1}
  f[#f+1]={"WfxSeamA","float",2};f[#f+1]={"WfxSeamB","float",2}
  f[#f+1]={"WfxSeamMix","float",2}
  return f
end
-- Prototype source contract only. It is intentionally not installed over the
-- host Water shader until host shader ownership/composition is proven natively.
function G.shaderSource()
  return [[
extern vec4 WfxWaveTrain0; extern vec4 WfxWaveTrain1; extern vec4 WfxWaveTrain2;
extern vec4 WfxWaveTrain3; extern vec4 WfxWaveTrain4; extern int WfxWaveTrainCount;
extern vec4 WfxWaveBend; extern vec4 WfxWaveSwell;
extern float WfxWaveTime; extern float WfxWaveHeight; extern float WfxOuterWaveHeight; extern float WfxTideDelta;
attribute float WfxShorePin; attribute vec2 WfxSeamA; attribute vec2 WfxSeamB; attribute vec2 WfxSeamMix;
vec4 wfxTrain(int i){ if(i==0)return WfxWaveTrain0;if(i==1)return WfxWaveTrain1;if(i==2)return WfxWaveTrain2;if(i==3)return WfxWaveTrain3;return WfxWaveTrain4; }
vec3 wfxSample(vec2 p,float h){
  float bend=(WfxWaveBend.w!=0.0)?WfxWaveBend.w*sin(dot(p,WfxWaveBend.xy)+WfxWaveTime*WfxWaveBend.z):0.0;
  float env=1.0;if(WfxWaveSwell.w!=0.0)env=1.0-WfxWaveSwell.w*(0.5+0.5*sin(dot(p,WfxWaveSwell.xy)+WfxWaveTime*WfxWaveSwell.z));
  float sum=0.0;vec2 shift=vec2(0.0);
  for(int i=0;i<5;i++){ if(i>=WfxWaveTrainCount)break;vec4 tr=wfxTrain(i);float ph=dot(p,tr.xy)+WfxWaveTime*tr.z;if(i==0){ph+=bend;sum+=sin(ph)*tr.w*env;}else sum+=sin(ph)*tr.w;
    float kl=length(tr.xy);if(h>0.0&&kl>0.0000001)shift-=normalize(tr.xy)*(0.20*h*tr.w*cos(ph)); }
  if(h>0.0){float lim=min(1.75,0.30*h);float ll=length(shift);if(ll>lim&&ll>0.0)shift*=lim/ll;}
  return vec3(clamp(sum*0.5+0.5,0.0,1.0),shift.x,shift.y);
}
vec4 position(mat4 transform_projection, vec4 vertex_position){
  vec2 p=vertex_position.xz;vec3 q=wfxSample(p,WfxWaveHeight);vec3 pos=vec3(p.x+q.y*WfxShorePin,-2.0+q.x*WfxWaveHeight,p.y+q.z*WfxShorePin);
  float w=WfxSeamMix.y;if(w!=0.0){vec3 a=wfxSample(WfxSeamA,WfxOuterWaveHeight),b=wfxSample(WfxSeamB,WfxOuterWaveHeight);vec3 o=mix(a,b,WfxSeamMix.x);
    pos.x+=(o.y-q.y*WfxShorePin)*w;pos.y+=(WfxTideDelta+(o.x-0.5)*WfxOuterWaveHeight-(q.x-0.5)*WfxWaveHeight)*w;pos.z+=(o.z-q.z*WfxShorePin)*w;}
  return transform_projection*vec4(pos,1.0);
}
]]
end
function G.status() return {prototype=true,productionEnabled=false,cpuOracleRequired=true,seamAttributes=true,maxTrains=G.MAX_TRAINS} end
return G
