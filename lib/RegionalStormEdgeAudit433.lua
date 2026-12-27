-- S433 PRIVATE / ONLY source-qualified, read-only Field8 storm-edge forensics.
-- No camera translation, extra weather clock, renderer edits, model replacement
-- or changes to registered S424/S425/S429/S431 geometry. Mode 0 OFF.
local M={}
local sqrt,abs,cos,sin,pi=math.sqrt,math.abs,math.cos,math.sin,math.pi
local Angle=V and V.require and V.require("RegionalWorldAngle435") or assert(loadfile((os.getenv("WFX_S435_SOURCE") or ".").."/lib/RegionalWorldAngle435.lua"))({})
local function finite(x) return type(x)=='number' and x==x and x>-math.huge and x<math.huge end
local function clamp(x,a,b) return math.max(a,math.min(b,x)) end
function M.qualified(morph,root,field,front,owner,vdbReady,sourceQualified,s431Enabled)
  if not(s431Enabled==true and vdbReady==true and sourceQualified==true and
      type(morph)=='table' and type(root)=='table' and type(field)=='table' and
      morph.worldOwned==true and root.worldOwned==true and field.worldOwned==true and
      type(front)=='table' and front.front==true and front.mode==2 and
      not front._detachedWispOnly and type(front.key)=='string' and front.key~='' and
      type(owner)=='table' and owner.field==8 and
      morph.sourceKey==root.sourceKey and morph.sourceKey==field.sourceKey and
      morph.ownerKey==root.ownerKey and morph.ownerKey==field.ownerKey and
      morph.ownerKey==front.key and type(morph.band)=='table' and #morph.band==4 and
      type(root.band)=='table' and #root.band==4 and
      finite(field.x) and finite(field.z) and finite(field.rx) and finite(field.rz) and
      finite(field.low) and finite(field.high) and finite(field.coverage) and
      field.rx>=1400 and field.rz>=1700 and field.high>field.low+50 and
      field.coverage>=.5 and morph.band[2]>field.high+250 and
      morph.band[1]>=field.low and morph.band[4]>.01 and
      morph.band[1]==root.band[1] and morph.band[3]==root.band[3] and
      morph.band[4]==root.band[4] and morph.band[2]>=root.band[2]+250) then return false end
  for j=1,4 do if not(finite(morph.band[j]) and finite(root.band[j])) then return false end end
  for k=0,2 do
    local a,b=morph['cell'..k],root['cell'..k]
    if type(a)~='table' or type(b)~='table' or #a~=4 or #b~=4 then return false end
    for j=1,4 do if not finite(a[j]) or a[j]~=b[j] then return false end end
    if a[3]<280 or a[3]>990 or a[4]<=0 or a[4]>1 then return false end
  end
  return true
end
-- Geometry-only 3D intersection with the true S424 elliptical 1.09 footprint
-- and finite [low,high] layer. This is path *length*, NOT measured opacity.
-- The actual shader determines optical transmission using the original 3D Ns
-- density, its 3-site quadrature, and the same source material/coverage.
function M.nsPath(field,eye,target)
  if not(type(field)=='table' and type(eye)=='table' and type(target)=='table') then return nil end
  for _,x in ipairs{field.x,field.z,field.rx,field.rz,field.low,field.high,
                    eye[1],eye[2],eye[3],target[1],target[2],target[3]} do
    if not finite(x) then return nil end
  end
  if field.rx<=0 or field.rz<=0 or field.high<=field.low then return nil end
  local dx,dy,dz=target[1]-eye[1],target[2]-eye[2],target[3]-eye[3]
  local px,pz=(eye[1]-field.x)/field.rx,(eye[3]-field.z)/field.rz
  local vx,vz=dx/field.rx,dz/field.rz
  local a=vx*vx+vz*vz;local b=2*(px*vx+pz*vz);local c=px*px+pz*pz-1.09*1.09
  local lo,hi=0,1
  if a<1e-15 then
    if c>=0 then return 0 end
  else
    local disc=b*b-4*a*c
    if disc<=0 then return 0 end
    local s=sqrt(disc)
    local t0,t1=(-b-s)/(2*a),(-b+s)/(2*a)
    lo=math.max(lo,t0);hi=math.min(hi,t1)
  end
  if abs(dy)<1e-10 then
    if eye[2]<field.low or eye[2]>field.high then return 0 end
  else
    local t0,t1=(field.low-eye[2])/dy,(field.high-eye[2])/dy
    lo=math.max(lo,math.min(t0,t1));hi=math.min(hi,math.max(t0,t1))
  end
  return math.max(0,hi-lo)*sqrt(dx*dx+dy*dy+dz*dz)
end
-- Source-space exterior observation poses. The routine NEVER MOVES a camera;
-- this is a read-only native-QA waypoint plan in renderer-local world units.
-- Six look positions inspect upwind near/mid/far, two flanks, and downwind.
function M.plan(field,morph,fx,fz,eyeY)
  if not(type(field)=='table' and type(morph)=='table' and type(morph.band)=='table'
      and finite(fx) and finite(fz) and finite(eyeY) and
      finite(field.x) and finite(field.z) and finite(field.rx) and finite(field.rz)
      and field.rx>0 and field.rz>0 and finite(field.low) and finite(field.high)
      and finite(morph.band[1]) and finite(morph.band[2])) then return nil end
  local fl=sqrt(fx*fx+fz*fz);if fl<.01 then return nil end
  local ux,uz=-fx/fl,-fz/fl -- exterior ahead of advancing front
  local positions={
    {'UPWIND_NEAR', 1.20,0},
    {'UPWIND_MID',  1.65,0},
    {'UPWIND_FAR',  2.35,0},
    {'LEFT_FLANK', 1.60,pi/3},
    {'RIGHT_FLANK',1.60,-pi/3},
    {'DOWNWIND_FAR',2.20,pi},
  }
  local out={};local cbLow,cbTop=morph.band[1],morph.band[2]
  for _,q in ipairs(positions) do
    local a=q[3];local dx,dz=ux*cos(a)-uz*sin(a),ux*sin(a)+uz*cos(a)
    local normal=sqrt((dx/field.rx)^2+(dz/field.rz)^2)
    if normal<=1e-12 then return nil end
    local radial=q[2]/normal
    local eye={field.x+dx*radial,eyeY,field.z+dz*radial}
    local nearest,chosen=math.huge,nil
    for k=0,2 do
      local c=morph['cell'..k]
      if type(c)=='table' and finite(c[1]) and finite(c[2]) and finite(c[3]) then
        local dd=(eye[1]-c[1])^2+(eye[3]-c[2])^2
        if dd<nearest then nearest=dd;chosen=c end
      end
    end
    if not chosen then return nil end
    local body={chosen[1],cbLow+.43*(cbTop-cbLow),chosen[2]}
    local target={chosen[1],cbLow+.84*(cbTop-cbLow),chosen[2]}
    local nsBody=M.nsPath(field,eye,body)
    local nsAnvil=M.nsPath(field,eye,target)
    local flat=sqrt((target[1]-eye[1])^2+(target[3]-eye[3])^2)
    out[#out+1]={label=q[1],eye=eye,target=target,body=body,
      bodyNsPath=nsBody,anvilNsPath=nsAnvil,
      pitchDeg=Angle.pitchDeg(target[2]-eye[2],flat),
      ellipseRadius=q[2],daughterRadius=chosen[3]}
  end
  return out
end
-- Pure Lua reference for the real S108 algebra; full 3D materials and
-- in-game ray lengths must still be measured with the native shader.
function M.account(segments)
  if type(segments)~='table' then return nil end
  local trans,noNs=1,1
  local potential,visible,nsVisible,preTau,nsTau=0,0,0,0,0
  local ever=false
  for _,v in ipairs(segments) do
    local n,c=v.nsTau,v.cbTau
    if not(finite(n) and finite(c) and n>=0 and c>=0 and n<=16 and c<=16) then return nil end
    local ca=1-math.exp(-c);local na=1-math.exp(-n)
    local ta=1-math.exp(-(n+c))
    local frac=(n+c)>1e-5 and c/(n+c) or 0
    local cbpart,nsPart=ta*frac,ta*(1-frac)
    if n>1e-5 and c>1e-5 and v.order=='ns-first' then nsPart=na;cbpart=(1-na)*ca
    elseif n>1e-5 and c>1e-5 and v.order=='cb-first' then cbpart=ca;nsPart=(1-ca)*na end
    if v.daughter and c>1e-5 then
      if not ever then
        -- S434: within the FIRST daughter bin, Ns-first has already attenuated
        -- the daughter source, so it belongs in pre-daughter Ns. Mixed bin
        -- optical depth is not assigned an arbitrary near-half fraction.
        preTau=nsTau+(v.order=='ns-first' and n or 0)
        ever=true
      end
      potential=potential+noNs*ca
      visible=visible+trans*cbpart
    end
    nsVisible=nsVisible+trans*nsPart
    nsTau=nsTau+n
    trans=trans*math.exp(-n-c)
    noNs=noNs*math.exp(-c)
  end
  local hidden=potential>1e-5 and clamp(1-visible/potential,0,1) or 0
  return {potential=potential,visible=visible,hidden=hidden,
    nsVisible=nsVisible,nsBeforeDaughter=ever and (1-math.exp(-preTau)) or 0,
    nsAlpha=1-math.exp(-nsTau),daughterWon=ever}
end
return M
