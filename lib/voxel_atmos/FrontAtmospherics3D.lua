local V=...

-- Lightweight world-space presentation pass for 3D + Fronts details.
-- It consumes the bounded DistantWeather descriptors and never owns weather.
-- All requested atmospheric detail is submitted in one small dynamic mesh;
-- there are no textures, scene re-renders or camera-centred overlays.
local A={}
local sqrt,max,min,sin,cos,tan,floor,abs=math.sqrt,math.max,math.min,math.sin,math.cos,math.tan,math.floor,math.abs
local PI=math.pi
local OPTIC_ARC_KIND,OPTIC_SPOT_KIND=8,9
local HALO_SEGMENTS={8,10,14,22,36}
local CORONA_SEGMENTS={10,12,16,24,36}
local mesh,shader=nil,nil
local rows={}
local capacity=0
local FORMAT={{"VertexPosition","float",3},{"FrontData","float",4},{"FrontColor","float",4}}
local stats={drawCalls=0,vertices=0,fronts=0,virga=0,optics=0,atmos=0}
local buildStats={fronts=0,virga=0,optics=0,atmos=0}
local _Settings,_Quality,_DistantWeather,_WorldSpace=nil,nil,nil,nil
local _FrontAirAppearance550

local SHADER=[[
varying vec2 vUV;
varying float vKind;
varying float vAlpha;
varying vec4 vColor;
varying vec3 vWorld;
#ifdef VERTEX
uniform mat4 vp;
attribute vec4 FrontData;
attribute vec4 FrontColor;
vec4 position(mat4 t,vec4 v){vUV=FrontData.xy;vKind=FrontData.z;vAlpha=FrontData.w;vColor=FrontColor;vWorld=v.xyz;return vp*vec4(v.xyz,1.0);}
#endif
#ifdef PIXEL
uniform float time;
uniform vec2 airOrigin550;
float fieldHash(vec3 p){
  p=fract(p*.1031); p+=dot(p,p.yxz+33.33); return fract((p.x+p.y)*p.z);
}
float materialNoise(vec3 p){
  vec3 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);
  float a=mix(fieldHash(i),fieldHash(i+vec3(1,0,0)),f.x);
  float b=mix(fieldHash(i+vec3(0,1,0)),fieldHash(i+vec3(1,1,0)),f.x);
  float c=mix(fieldHash(i+vec3(0,0,1)),fieldHash(i+vec3(1,0,1)),f.x);
  float d=mix(fieldHash(i+vec3(0,1,1)),fieldHash(i+vec3(1)),f.x);
  return mix(mix(a,b,f.y),mix(c,d,f.y),f.z);
}
// The coarse volume retains trilinear continuity. Two fine scales
// project along different oblique planes to avoid extruded noise while
// saving eight lattice hashes per dry fragment.
float detailNoise(vec2 p){
  vec3 i=vec3(floor(p),.73);
  vec2 f=fract(p);f=f*f*(3.-2.*f);
  float a=mix(fieldHash(i),fieldHash(i+vec3(1,0,0)),f.x);
  float b=mix(fieldHash(i+vec3(0,1,0)),fieldHash(i+vec3(1,1,0)),f.x);
  return mix(a,b,f.y);
}
vec4 effect(vec4 color,Image tex,vec2 tc,vec2 sc){
  float u=vUV.x;float v=vUV.y;
  float edge=smoothstep(0.0,.10,u)*(1.0-smoothstep(.90,1.0,u));
  float vert=smoothstep(0.0,.08,v)*(1.0-smoothstep(.92,1.0,v));
  float a=vAlpha*edge*vert;
  if(vKind>19.5){ // S550 REGIONAL AIR OPTICS
    // Cross-sections of a finite shallow air mass. UV varies in a fixed
    // world plane. Low frequencies break the top of each bank.
    vec2 airXZ=vWorld.xz+airOrigin550;
    float ridge=0.46+0.13*sin(airXZ.x*.017+airXZ.y*.014)
                     +0.11*sin(airXZ.x*.033-airXZ.y*.025+time*.05);
    float height=clamp(v,0.0,1.0);
    float ground=smoothstep(0.002,.12,height);
    float body=1.0-smoothstep(ridge*.32,ridge+.27,height);
    float lateral=smoothstep(0.0,.26,u)*(1.0-smoothstep(.74,1.0,u));
    float grain=.78+.22*sin(airXZ.x*.012+airXZ.y*.018+time*.022);
    if(vKind>21.5 && vKind<22.5){
      // Over hot ground the near-surface optical disturbance is narrower.
      body*=exp(-height*3.9);
      grain=.60+.40*sin(airXZ.x*.037-airXZ.y*.021+time*.50+3.0*height);
    }else if(vKind>23.5 && vKind<24.5){
      body*=.60+.40*sin(u*7.5+airXZ.y*.024+time*.052+ridge*5.-height*4.);
    }else if(vKind>24.5){
      body=mix(body,1.0-smoothstep(.38,.96,height+.38*(ridge-.46)),.42);
    }
    a=vAlpha*lateral*ground*body*grain;
  }else if(vKind>15.5){
    a=vAlpha;
  }else if(vKind>9.5){
    vec2 uv=vUV*2.-1.;
    vec3 p=vec3(vWorld.x+airOrigin550.x,vWorld.y,vWorld.z+airOrigin550.y)*vec3(.034,.066,.029);
    // Each cell owns its clock. A local weather change must not restart
    // airborne material. Ash settles while dust lofts and grit tumbles.
    float age=vColor.a;
    if(vKind>14.5) p.y+=age*.49;
    else if(vKind>13.5) p.x+=age*.083;
    else if(vKind>12.5) p.z-=age*.031;
    else if(vKind>11.5) p.y+=age*.19;
    else if(vKind>10.5) p.y-=age*.14;
    else p.y-=age*.22;
    float warp=sin(p.x*.61-p.z*.48+sin(p.y*.31))*.62+sin(p.z*.89+p.y*.47)*.38;
    float clump=.50+.23*sin(p.x*.71+p.z*.60+warp*2.)+.17*sin(p.y*1.16-p.z*.86+warp)+.10*sin(dot(p,vec3(1.92,1.21,-1.67)));
    // Avoid the former oval stamp and preserve an exact transparent
    // perimeter even where the turbulent crest crosses a card edge.
    float rim=edge*vert*(1.-smoothstep(.31,1.,abs(uv.x)+.24*(.50-clump)+.13*warp));
    float noise=.52*materialNoise(p*1.9)
              +.31*detailNoise((p.xy+p.z*vec2(.64,-.78))*4.3)
              +.17*detailNoise((p.zy+p.x*vec2(-.83,.55))*9.4);
    clump=.38*clump+.62*noise;
    float density=smoothstep(.18,.78,clump);
    if(vKind<10.5){ // Ground-hugging mineral wall, rough crest and dense foot
      density=(.57+.43*density)*(1.-smoothstep(.31,.91,v+.18*warp+.32*(.5-noise)));
    }else if(vKind<11.5){ // Lofted fines separate into turbulent upper lobes
      density=(.20+.80*density)*smoothstep(-.12,.30,v)*(1.-smoothstep(.56,.98,v+.18*warp));
    }else if(vKind<12.5){ // Cool ash with narrow descending filaments
      float fil=.5+.5*sin(p.x*1.7+p.z*1.3+.48*sin(p.y*.59));
      density=(.28+.72*density)*(.39+.61*fil)*(1.-smoothstep(.64,1.,v+.15*warp));
    }else if(vKind<13.5){ // Stagnant aerosol with a contained inversion top
      density=(.66+.34*density)*(1.-smoothstep(.55,.90,v+.055*warp));
    }else if(vKind<14.5){ // Ghost banks: two low, drifting, irregular lobes
      float spine=.36+.14*sin(p.x*.54+p.z*.43+warp)+.22*(noise-.5);
      float wisp=1.-smoothstep(.025,.25,abs(v-spine));
      float low=1.-smoothstep(.08,.53,v+.15*warp);
      density=(.17+.83*density)*(.72*low+.52*wisp);
      vec3 ghost=mix(vec3(.18,.065,.29),vec3(.055,.34,.32),noise);
      return vec4(vColor.rgb*(.69+.41*noise)+ghost*wisp,vAlpha*rim*density)*color;
    }else{
      // A narrow, charged edge follows a broader folded sheet. Use
      // local height and world air phase, never screen coordinates.
      float fold=uv.x+.44*warp+.82*(noise-.5)+.17*sin(p.y*.54+p.z*.8);
      float body=1.-smoothstep(.076,.72,abs(fold));
      float core=1.-smoothstep(.015,.103,abs(fold+.12*warp));
      float lift=smoothstep(.03,.42,v)*(1.-smoothstep(.64,1.,v+.11*warp));
      float filaments=.5+.5*sin(23.*fold+2.1*warp+.81*p.y);
      float ion=lift*(.25*body+.72*core+.44*filaments*body);
      vec3 glow=mix(vec3(.31,.12,.68),vec3(.27,.79,.95),smoothstep(.39,.89,v+.14*warp));
      vec3 field=vColor.rgb*(.68+.36*noise)+glow*ion;
      float fog=.36*density+body*(.17+.37*density)+.23*ion;
      return vec4(min(field,vec3(1.)),min(.82,vAlpha*rim*fog*lift))*color;
    }
    float shade=.74+.38*noise+.13*v;
    return vec4(vColor.rgb*shade,min(.95,vAlpha*rim*density*(.51+.91*noise)))*color;
  }else if(vKind<0.5){
    // Front rims/clearing/dry-sector cues must read like atmospheric depth,
    // never as a rectangular billboard. Concentrate opacity through a soft
    // vertical ribbon and break the silhouette with world-space low frequency.
    float ribbon=1.0-smoothstep(.28,1.0,abs(v-.42)*1.72);
    float breakup=.72+.28*sin(vWorld.x*.007+vWorld.z*.009+sin(vWorld.x*.0023-vWorld.z*.0017)*1.8);
    a=vAlpha*edge*ribbon*breakup;
  }else if(vKind>0.5 && vKind<1.5){
    float taper=smoothstep(.12,.42,v)*(1.0-smoothstep(.76,.98,v));
    float streak=.48+.52*sin(dot(vWorld.xz+airOrigin550,vec2(.071,.053))+u*4.4+2.7*v+time*.42);
    a=vAlpha*edge*taper*(.37+.63*smoothstep(.14,.91,streak));
  }else if(vKind>1.5 && vKind<2.5){
    float taper=smoothstep(.10,.38,v)*(1.0-smoothstep(.72,.98,v));
    float flake=.5+.5*sin(dot(vWorld.xz+airOrigin550,vec2(.117,-.091))+u*5.1+4.7*v+time*.41);
    a=vAlpha*edge*taper*(.36+.64*smoothstep(.21,.82,flake));
  }else if(vKind>2.5 && vKind<3.5){
    vec2 p=(vUV-.5)*2.0;float d=length(vec2(p.x,p.y*.82));
    a=vAlpha*(1.0-smoothstep(.42,1.0,d));
  }else if(vKind>3.5 && vKind<4.5){
    float core=1.0-smoothstep(.05,.48,abs(u-.5)*2.0);
    a=vAlpha*core*vert;
  }else if(vKind>4.5 && vKind<5.5){
    vec2 p=(vUV-.5)*2.0;float d=length(p);float tw=.55+.45*sin(time*3.1+vWorld.x*.13+vWorld.z*.11);
    a=vAlpha*(1.0-smoothstep(.12,1.0,d))*tw;
  }else if(vKind>7.5 && vKind<8.5){
    // Analytic atmospheric-optic ARC. Adjacent angular quads must join into a
    // continuous halo/bow; never apply the generic per-quad radial blob mask,
    // which creates dotted/dashed arcs. Feather only across strip thickness.
    float cross=smoothstep(0.0,.24,v)*(1.0-smoothstep(.76,1.0,v));
    a=vAlpha*cross;
  }else if(vKind>8.5 && vKind<9.5){
    // Compact parhelia/paraselenae are localized concentrations, not arc
    // strips. Keep a soft elliptical core with no rectangular billboard edge.
    vec2 p=(vUV-.5)*2.0;float d=length(vec2(p.x,p.y*.78));
    a=vAlpha*(1.0-smoothstep(.18,1.0,d));
  }else if(vKind>6.5){
    // Warm/cold air-mass haze is broad and softly eroded. It deliberately has
    // no repeated horizontal bands; dust/ash sunset banding remains kind 6.
    float haze=1.0-smoothstep(.38,1.0,abs(v-.36)*1.45);
    float drift=.78+.22*sin(vWorld.x*.0047+vWorld.z*.0061+time*.012);
    a=vAlpha*edge*haze*drift;
  }else if(vKind>5.5){
    float band=.72+.28*sin(vWorld.x*.018+vWorld.z*.014+time*.03);
    a=vAlpha*edge*vert*band;
  }
  return vec4(vColor.rgb,a*vColor.a)*color;
}
#endif
]]

local function clamp(v,a,b) v=tonumber(v) or 0;if v<a then return a elseif v>b then return b end return v end
local function getShader()
  if shader~=nil then return shader or nil end
  if not(love and love.graphics and love.graphics.newShader) then shader=false;return nil end
  local ok,s=V.safeCall(love.graphics.newShader,SHADER);shader=(ok and s) or false;return shader or nil
end
local function setRow(i,x,y,z,u,v,kind,alpha,r,g,b,ca)
  local q=rows[i];if not q then q={0,0,0,0,0,0,0,0,0,0,0};rows[i]=q end
  q[1],q[2],q[3]=x,y,z;q[4],q[5],q[6],q[7]=u,v,kind,alpha;q[8],q[9],q[10],q[11]=r,g,b,ca or 1
end
local function quad(n,x0,y0,z0,x1,y1,z1,x2,y2,z2,x3,y3,z3,kind,a,r,g,b,ca)
  setRow(n+1,x0,y0,z0,0,0,kind,a,r,g,b,ca);setRow(n+2,x1,y1,z1,1,0,kind,a,r,g,b,ca);setRow(n+3,x2,y2,z2,1,1,kind,a,r,g,b,ca)
  setRow(n+4,x0,y0,z0,0,0,kind,a,r,g,b,ca);setRow(n+5,x2,y2,z2,1,1,kind,a,r,g,b,ca);setRow(n+6,x3,y3,z3,0,1,kind,a,r,g,b,ca)
  return n+6
end
local function plane(n,cx,cy,cz,px,pz,halfW,y0,y1,kind,a,r,g,b)
  local x0,z0=cx-px*halfW,cz-pz*halfW;local x1,z1=cx+px*halfW,cz+pz*halfW
  return quad(n,x0,y0,z0,x1,y0,z1,x1,y1,z1,x0,y1,z0,kind,a,r,g,b,1)
end
local function arc(n,cx,cy,cz,px,pz,radius,startA,endA,segments,kind,a,r,g,b)
  local thick=max(1.2,radius*.035)
  for i=0,segments-1 do
    local a0=startA+(endA-startA)*i/segments;local a1=startA+(endA-startA)*(i+1)/segments
    local x0=cx+px*cos(a0)*radius;local z0=cz+pz*cos(a0)*radius;local y0=cy+sin(a0)*radius
    local x1=cx+px*cos(a1)*radius;local z1=cz+pz*cos(a1)*radius;local y1=cy+sin(a1)*radius
    n=quad(n,x0-px*thick,y0-thick,z0-pz*thick,x1-px*thick,y1-thick,z1-pz*thick,x1+px*thick,y1+thick,z1+pz*thick,x0+px*thick,y0+thick,z0+pz*thick,kind,a,r,g,b,1)
  end
  return n
end

-- Rare sky optics have angular identity, not a fixed world-unit size.  Build
-- rings/spots on a plane perpendicular to the true luminary/antisolar ray so
-- moving the observer or changing which front owns the droplet/crystal screen
-- cannot shrink a 22-degree halo into a tiny ring (or enlarge it into a disc).
local RAD=PI/180
local function skyBasis(dx,dy,dz)
  dx,dy,dz=tonumber(dx) or 0,tonumber(dy) or 0,tonumber(dz) or 0
  local dl=sqrt(dx*dx+dy*dy+dz*dz);if dl<.001 then return nil end
  dx,dy,dz=dx/dl,dy/dl,dz/dl
  local h=sqrt(dx*dx+dz*dz)
  local ux,uy,uz
  if h>.001 then ux,uy,uz=-dz/h,0,dx/h else ux,uy,uz=1,0,0 end
  -- u x d: projected sky-up, orthonormal to both the ray and horizontal tangent.
  local vx,vy,vz=uy*dz-uz*dy,uz*dx-ux*dz,ux*dy-uy*dx
  local vl=sqrt(vx*vx+vy*vy+vz*vz);if vl<.001 then vx,vy,vz=0,1,0 else vx,vy,vz=vx/vl,vy/vl,vz/vl end
  return dx,dy,dz,ux,uy,uz,vx,vy,vz
end
local function angularRadius(distance,degrees)
  distance=max(1,tonumber(distance) or 1);degrees=clamp(degrees,.05,80)
  return tan(degrees*RAD)*distance
end
A.angularRadius=angularRadius

-- The owning crystal/droplet screen may be very far away, but rasterizing an
-- analytic angular halo on that literal plane creates enormous world-space
-- quads for no visual gain. Keep ownership at the true front-ray intersection
-- and project only the presentation mesh onto the SAME celestial ray at a
-- bounded atmospheric distance. Angular size is recomputed from that render
-- distance, so 22 degrees stays 22 degrees; this remains world geometry.
local OPTIC_PROJECTION_MAX=320
local function opticProjectionDistance(ownerDistance)
  return min(max(4,tonumber(ownerDistance) or 4),OPTIC_PROJECTION_MAX)
end
A.OPTIC_PROJECTION_MAX=OPTIC_PROJECTION_MAX
A.opticProjectionDistance=opticProjectionDistance

local function skyArc(n,ex,ey,ez,dx,dy,dz,distance,degrees,startA,endA,segments,kind,a,r,g,b,thicknessDeg)
  local ndx,ndy,ndz,ux,uy,uz,vx,vy,vz=skyBasis(dx,dy,dz);if not ndx then return n end
  distance=max(4,tonumber(distance) or 4);segments=max(3,floor(tonumber(segments) or 8))
  local half=max(.08,(tonumber(thicknessDeg) or .65)*.5)
  local inner=angularRadius(distance,max(.05,(tonumber(degrees) or 1)-half))
  local outer=angularRadius(distance,min(80,(tonumber(degrees) or 1)+half))
  local cx,cy,cz=(tonumber(ex) or 0)+ndx*distance,(tonumber(ey) or 0)+ndy*distance,(tonumber(ez) or 0)+ndz*distance
  for i=0,segments-1 do
    local a0=startA+(endA-startA)*i/segments;local a1=startA+(endA-startA)*(i+1)/segments
    local c0,s0,c1,s1=cos(a0),sin(a0),cos(a1),sin(a1)
    local r0x,r0y,r0z=ux*c0+vx*s0,uy*c0+vy*s0,uz*c0+vz*s0
    local r1x,r1y,r1z=ux*c1+vx*s1,uy*c1+vy*s1,uz*c1+vz*s1
    n=quad(n,
      cx+r0x*inner,cy+r0y*inner,cz+r0z*inner,
      cx+r1x*inner,cy+r1y*inner,cz+r1z*inner,
      cx+r1x*outer,cy+r1y*outer,cz+r1z*outer,
      cx+r0x*outer,cy+r0y*outer,cz+r0z*outer,kind,a,r,g,b,1)
  end
  return n
end

local function skySpot(n,ex,ey,ez,dx,dy,dz,distance,offsetDeg,side,halfWdeg,halfHdeg,kind,a,r,g,b)
  local ndx,ndy,ndz,ux,uy,uz,vx,vy,vz=skyBasis(dx,dy,dz);if not ndx then return n end
  distance=max(4,tonumber(distance) or 4);side=(tonumber(side) or 1)>=0 and 1 or -1
  local off=angularRadius(distance,offsetDeg or 22)*side
  local hw=angularRadius(distance,halfWdeg or 2.0);local hh=angularRadius(distance,halfHdeg or 2.6)
  local cx,cy,cz=(tonumber(ex) or 0)+ndx*distance+ux*off,(tonumber(ey) or 0)+ndy*distance+uy*off,(tonumber(ez) or 0)+ndz*distance+uz*off
  return quad(n,
    cx-ux*hw-vx*hh,cy-uy*hw-vy*hh,cz-uz*hw-vz*hh,
    cx+ux*hw-vx*hh,cy+uy*hw-vy*hh,cz+uz*hw-vz*hh,
    cx+ux*hw+vx*hh,cy+uy*hw+vy*hh,cz+uz*hw+vz*hh,
    cx-ux*hw+vx*hh,cy-uy*hw+vy*hh,cz-uz*hw+vz*hh,kind,a,r,g,b,1)
end

local function skyPillar(n,ex,ey,ez,dx,dy,dz,distance,halfWdeg,halfHdeg,kind,a,r,g,b)
  local ndx,ndy,ndz,ux,uy,uz,vx,vy,vz=skyBasis(dx,dy,dz);if not ndx then return n end
  distance=max(4,tonumber(distance) or 4)
  local hw=angularRadius(distance,halfWdeg or 1.3);local hh=angularRadius(distance,halfHdeg or 10)
  local cx,cy,cz=(tonumber(ex) or 0)+ndx*distance,(tonumber(ey) or 0)+ndy*distance,(tonumber(ez) or 0)+ndz*distance
  return quad(n,
    cx-ux*hw-vx*hh,cy-uy*hw-vy*hh,cz-uz*hw-vz*hh,
    cx+ux*hw-vx*hh,cy+uy*hw-vy*hh,cz+uz*hw-vz*hh,
    cx+ux*hw+vx*hh,cy+uy*hw+vy*hh,cz+uz*hw+vz*hh,
    cx-ux*hw+vx*hh,cy-uy*hw+vy*hh,cz-uz*hw+vz*hh,kind,a,r,g,b,1)
end

-- A real 22-degree halo is frequently incomplete and weakly spectral.  Keep
-- deterministic gaps tied to the persistent front seed instead of drawing a
-- perfect FX ring every time.  Strong events can approach a complete ring,
-- but weak/normal events present separated sectors.  The inner edge is warmer
-- (red-first refraction) and the outer edge is a restrained cool/pale fringe.
local function halo22(n,ex,ey,ez,dx,dy,dz,distance,strength,seed,moon,realism)
  strength=clamp(strength,0,1);seed=(tonumber(seed) or .5)%1
  realism=max(1,min(5,floor(tonumber(realism) or 3)))
  local segments=HALO_SEGMENTS[realism] or 14
  local phase=(seed-.5)*.34 -- small crystal-field rotation, not arbitrary FX spinning
  local span=PI*(.38+.34*strength)
  local starts={PI*.5+phase-span*.5,PI*1.5-phase-span*.5}
  if strength>.72 then
    -- Strong halos may be nearly complete, but retain small deterministic gaps.
    span=PI*(.78+.16*strength);starts={PI*.5+phase-span*.5,PI*1.5-phase-span*.5}
  end
  for i=1,2 do
    local a0=starts[i];local a1=a0+span
    if moon then
      -- Lunar halos stay quieter than solar halos. Fidelity raises angular
      -- smoothness and soft layering, never event strength or eligibility.
      n=skyArc(n,ex,ey,ez,dx,dy,dz,distance,21.7,a0,a1,segments,OPTIC_ARC_KIND,strength*.125,.80,.86,.96,.82)
      n=skyArc(n,ex,ey,ez,dx,dy,dz,distance,22.3,a0,a1,segments,OPTIC_ARC_KIND,strength*.072,.68,.78,.95,.90)
      if realism>=4 then n=skyArc(n,ex,ey,ez,dx,dy,dz,distance,22.0,a0,a1,segments,OPTIC_ARC_KIND,strength*(realism>=5 and .048 or .034),.88,.91,.98,1.18) end
      if realism>=5 then n=skyArc(n,ex,ey,ez,dx,dy,dz,distance,22.62,a0,a1,segments,OPTIC_ARC_KIND,strength*.024,.72,.82,.98,1.45) end
    else
      -- Solar spectra stay restrained: red-first inner edge, pale body, cool
      -- fringe. ADVANCED/PHOTOREAL spend bounded geometry on smooth overlapping
      -- optical layers rather than raising alpha into a neon rainbow ring.
      n=skyArc(n,ex,ey,ez,dx,dy,dz,distance,21.65,a0,a1,segments,OPTIC_ARC_KIND,strength*.215,.98,.76,.66,.86)
      n=skyArc(n,ex,ey,ez,dx,dy,dz,distance,22.25,a0,a1,segments,OPTIC_ARC_KIND,strength*.132,.76,.86,.98,.96)
      if realism>=4 then n=skyArc(n,ex,ey,ez,dx,dy,dz,distance,21.98,a0,a1,segments,OPTIC_ARC_KIND,strength*(realism>=5 and .082 or .058),.94,.90,.83,1.18) end
      if realism>=5 then n=skyArc(n,ex,ey,ez,dx,dy,dz,distance,22.62,a0,a1,segments,OPTIC_ARC_KIND,strength*.042,.72,.84,1.0,1.52) end
    end
  end
  return n
end

local function sundogs22(n,ex,ey,ez,dx,dy,dz,distance,strength,seed,moon,realism)
  strength=clamp(strength,0,1);seed=(tonumber(seed) or .5)%1
  realism=max(1,min(5,floor(tonumber(realism) or 3)))
  -- Parhelia sit near 22 degrees at low Sun and move slightly farther from the
  -- source as elevation rises. This is source geometry, never camera-relative.
  local elev=clamp(tonumber(dy) or 0,0,1)
  local coreOffset=21.5+elev*.9;local fringeOffset=22.9+elev*.55
  for side=-1,1,2 do
    -- Crystal-field/occlusion asymmetry: never camera-random, never both equal.
    local sideScale=side<0 and (.55+.45*seed) or (.55+.45*(1-seed))
    local aa=strength*sideScale
    if moon then
      n=skySpot(n,ex,ey,ez,dx,dy,dz,distance,coreOffset,side,1.0,2.4,OPTIC_SPOT_KIND,aa*.125,.83,.88,.98)
      if realism>=2 then n=skySpot(n,ex,ey,ez,dx,dy,dz,distance,fringeOffset,side,1.7,2.8,OPTIC_SPOT_KIND,aa*.068,.69,.80,.97) end
      if realism>=4 then n=skySpot(n,ex,ey,ez,dx,dy,dz,distance,22.15+elev*.72,side,2.25,3.25,OPTIC_SPOT_KIND,aa*(realism>=5 and .034 or .024),.88,.91,.99) end
    else
      n=skySpot(n,ex,ey,ez,dx,dy,dz,distance,coreOffset,side,1.0,2.6,OPTIC_SPOT_KIND,aa*.275,.99,.73,.58)
      if realism>=2 then n=skySpot(n,ex,ey,ez,dx,dy,dz,distance,fringeOffset,side,1.8,3.0,OPTIC_SPOT_KIND,aa*.155,.76,.87,.98) end
      if realism>=4 then n=skySpot(n,ex,ey,ez,dx,dy,dz,distance,22.15+elev*.72,side,2.4,3.45,OPTIC_SPOT_KIND,aa*(realism>=5 and .075 or .052),.95,.90,.82) end
    end
  end
  return n
end
local function anchors(item,W,mapId)
  local wx=tonumber(item.bankX) or tonumber(item.x);local wz=tonumber(item.bankZ) or tonumber(item.z)
  if not(wx and wz) then return nil end
  local x,z=W.toLocal(wx,wz,mapId);x,z=tonumber(x),tonumber(z);if not(x and z) then return nil end
  local vx,vz=tonumber(item.vx) or 0,tonumber(item.vz) or 1;local l=sqrt(vx*vx+vz*vz);if l<.001 then vx,vz=0,1 else vx,vz=vx/l,vz/l end
  return x,z,vx,vz,-vz,vx
end
function A.anchorFor(item,W,mapId) return anchors(item,W,mapId) end

-- Observer-dependent sky optics are still WORLD geometry: place the effect at
-- the intersection of the real celestial ray with this front's atmospheric
-- region.  The front centre/width gates ownership; camera rotation never enters
-- the calculation.  Moving the observer can change the intersection, as real
-- halos/fogbows do, but the geometry cannot jump to an unrelated camera-centred
-- overlay or a different front.
local function opticRayAnchor(ex,ey,ez,cx,cz,width,dx,dy,dz,top,span)
  ex,ey,ez=tonumber(ex) or 0,tonumber(ey) or 0,tonumber(ez) or 0
  dx,dy,dz=tonumber(dx) or 0,tonumber(dy) or 0,tonumber(dz) or 0
  local dl=sqrt(dx*dx+dy*dy+dz*dz);if dl<.001 then return nil end
  dx,dy,dz=dx/dl,dy/dl,dz/dl
  local h2=dx*dx+dz*dz;if h2<.0005 then return nil end
  -- Closest point on the source's horizontal ray to the front centre.
  local t=((cx-ex)*dx+(cz-ez)*dz)/h2
  if t<=1 then return nil end
  local ax,az=ex+dx*t,ez+dz*t
  local lateral=sqrt((ax-cx)*(ax-cx)+(az-cz)*(az-cz))
  if lateral>max(40,width*.72) then return nil end
  local ay=ey+dy*t
  -- Ice optics can occur above the visible puff deck, but never under the
  -- ground/front base and never at an unbounded astronomical pseudo-distance.
  local lo=max(8,(tonumber(top) or 80)-(tonumber(span) or 24)*.55)
  local hi=(tonumber(top) or 80)+max(240,width*.58)
  if ay<lo or ay>hi then return nil end
  return ax,ay,az,t
end
A.opticRayAnchor=opticRayAnchor

local function cached(name,current)
  if current then return current end
  local ok,m=pcall(V.require,name);if ok then return m end
  return nil
end
local function detail()
  local scale=0;local optics=false;local shapes=false;local quality=1;local realism=3
  _Settings=cached("Settings",_Settings);local S=_Settings
  if S then
    if S.frontStyleEnabled and not S.frontStyleEnabled() then return 0,0,0 end
    if S.get then local ok2,v=pcall(S.get,"fronts");if ok2 and v=="off" then return 0,0,0 end end
    if S.frontAtmosDetailScale then local ok2,v=pcall(S.frontAtmosDetailScale);if ok2 then scale=tonumber(v) or 0 end end
    if S.rareSkyOpticsOn then local ok2,v=pcall(S.rareSkyOpticsOn);optics=ok2 and v==true end
    if S.advancedCloudShapesOn then local ok2,v=pcall(S.advancedCloudShapesOn);shapes=ok2 and v==true end
    if S.celestialRealism then local ok2,v=pcall(S.celestialRealism);if ok2 then realism=max(1,min(5,floor(tonumber(v) or 3))) end end
  end
  _Quality=cached("Quality",_Quality);local Q=_Quality
  if Q and Q.cloudDetailScale then local ok2,v=pcall(Q.cloudDetailScale);if ok2 then quality=clamp(v,.35,1) end end
  return scale*quality,optics and quality or 0,shapes and quality or 0,realism
end
local function addVirga(n,a,cx,cz,px,pz,tx,tz,top,span,kind,amount,scale)
  if amount<=.01 or scale<=0 then return n,0 end
  local count=max(3,floor((kind==1 and 12 or 9)*scale+.5));local width=max(80,min(780,(tonumber(a.rz) or 360)*.72));local bottom=max(14,top-span*(.78+.12*scale))
  for j=1,count do
    local h=((tonumber(a.visualSeed) or .5)*17.0+j*1.61803398875)%1
    local h2=((tonumber(a.visualSeed) or .5)*31.0+j*.754877666)%1
    local off=(h*2-1)*width*.48;local behind=(h2-.5)*max(30,(tonumber(a.rx) or 200)*.14)
    local x=cx+px*off-tx*behind;local z=cz+pz*off-tz*behind;local half=max(1.0,width/count*.07)
    local localBottom=bottom+span*(.03+.20*h2)
    local localAlpha=amount*(.10+.15*scale)*(.72+.28*h)
    -- Falling ice drifts further in the direction of travel. Let the
    -- lower ends fan and feather as they evaporate below the deck.
    local drift=(top-localBottom)*(kind==1 and .21 or .51)*(.58+.7*h)
    local lx,lz=x+tx*drift,z+tz*drift
    local foot=half*(1.22+.54*h2)
    n=quad(n,lx-px*foot,localBottom,lz-pz*foot,lx+px*foot,localBottom,lz+pz*foot,
      x+px*half,top,z+pz*half,x-px*half,top,z-pz*half,
      kind,localAlpha,kind==1 and .60 or .86,kind==1 and .69 or .91,kind==1 and .78 or .98,1)
  end
  return n,count
end

local function build(Voxel3D,frame,map,write)
  local scale,opticsScale,shapeScale,celestialRealism=detail()
  local st=buildStats;st.fronts,st.virga,st.optics,st.atmos=0,0,0,0
  local n=0;st.dryVertices550=0
  if _Settings and _Settings.get('stormAppearance550')=='on' and _Settings.frontStyleEnabled() and _Settings.get('fronts')~='off' then
    local body=V.require('FrontDryAppearance550')
    n=body.emit(Voxel3D,map,quad,n)
    if scale>0 then
      _FrontAirAppearance550=cached('FrontAirAppearance550',_FrontAirAppearance550)
      if _FrontAirAppearance550 then n=_FrontAirAppearance550.emit(Voxel3D,frame,map,scale,quad,n) end
    end
    st.dryVertices550=n
  end
  if scale<=0 and opticsScale<=0 and shapeScale<=0 then return n,st end
  _DistantWeather=cached("DistantWeather",_DistantWeather);_WorldSpace=cached("WeatherWorldSpace",_WorldSpace)
  local D,W=_DistantWeather,_WorldSpace
  if not(D and D.items and W and W.toLocal) then return n,st end
  local items,count=D.items();count=min(4,tonumber(count) or 0);if type(items)~="table" or count<=0 then return n,st end
  local mapId=map and map.id or nil
  for i=1,count do
    local a=items[i];local cx,cz,tx,tz,px,pz=anchors(a,W,mapId)
    if cx then
      st.fronts=st.fronts+1
      local top=tonumber(a.visualDeckBase) or tonumber(frame and frame.weather and frame.weather.deckY0) or 92
      local span=tonumber(a.visualDeckSpan) or tonumber(frame and frame.weather and frame.weather.deckYSpan) or 26
      local width=max(150,min(1500,(tonumber(a.rz) or 420)*.90));local y0=max(18,top-span*.25);local y1=top+span*.66
      local warm=clamp(a.vWarmRim or 0,0,1)*scale;local cold=clamp(a.vColdRim or 0,0,1)*scale
      if warm>.008 then n=plane(n,cx,top,cz,px,pz,width*.5,y0,y1,0,warm*.065,.86,.66,.38);st.atmos=st.atmos+1 end
      if cold>.008 then n=plane(n,cx,top,cz,px,pz,width*.5,y0,y1,0,cold*.062,.57,.72,.79);st.atmos=st.atmos+1 end
      local clearing=clamp(a.vClearing or 0,0,1)*scale
      if clearing>.01 then
        local useMoon=(tonumber(a.visualMoonVisible) or 0)>(tonumber(a.visualSunVisible) or 0)
        local lx=useMoon and (tonumber(a.visualMoonX) or 0) or (tonumber(a.visualSunX) or 0)
        local lz=useMoon and (tonumber(a.visualMoonZ) or 0) or (tonumber(a.visualSunZ) or 0)
        local ll=sqrt(lx*lx+lz*lz);if ll<.001 then lx,lz=-tx,-tz else lx,lz=lx/ll,lz/ll end
        n=plane(n,cx+lx*width*.10,top,cz+lz*width*.10,px,pz,width*.48,y0,y1+8,0,clearing*.065,useMoon and .78 or .92,useMoon and .84 or .91,useMoon and .94 or .80);st.atmos=st.atmos+1
      end
      local dry=clamp(a.vDrySector or 0,0,1)*scale
      if dry>.01 then local side=(tonumber(a.vDrySide) or 1);n=plane(n,cx+px*side*width*.25,top,cz+pz*side*width*.25,px,pz,width*.18,y0-4,y1-2,0,dry*.045,.76,.81,.83);st.atmos=st.atmos+1 end
      local haze=max(clamp(a.vWarmHaze or 0,0,1),clamp(a.vColdHaze or 0,0,1))*scale
      if haze>.015 then local warmH=(a.vWarmHaze or 0)>(a.vColdHaze or 0);n=plane(n,cx+tx*22,top-span*.2,cz+tz*22,px,pz,width*.55,max(10,y0-span*.7),y0+6,7,haze*.042,warmH and .80 or .65,warmH and .74 or .75,warmH and .62 or .82);st.atmos=st.atmos+1 end
      local rainCount,snowCount
      n,rainCount=addVirga(n,a,cx,cz,px,pz,tx,tz,top-4,span+26,1,clamp(a.vRainVirga or 0,0,1),scale)
      n,snowCount=addVirga(n,a,cx,cz,px,pz,tx,tz,top-2,span+22,2,clamp(a.vSnowVirga or 0,0,1),scale)
      st.virga=st.virga+rainCount+snowCount
      -- Fallstreak holes use the SAME deterministic front seed as cloud erosion.
      -- These few translucent wisps merely make the falling ice visible; they do
      -- not enter WorldPrecip/EnvironmentSurface and therefore cannot accumulate.
      local fall=clamp(a.vFallstreak or 0,0,1)*shapeScale
      if fall>.012 then
        local fc=max(2,floor(4*shapeScale+.5));local fw=width*.34
        for g=1,fc do
          local h=((a.visualSeed or .5)*29+g*.61803398875)%1
          local h2=((a.visualSeed or .5)*43+g*.41421356237)%1
          local off=(h-.5)*fw;local x=cx+px*off+tx*(h2-.5)*50;local z=cz+pz*off+tz*(h2-.5)*50
          n=plane(n,x,top-8,z,px,pz,max(1.4,fw/fc*.035),max(24,top-span*.82),top-8,2,fall*.075,.88,.91,.94)
        end
        st.atmos=st.atmos+1
      end

      if opticsScale>0 then
        local eye=Voxel3D and (Voxel3D.eye or Voxel3D.focus or Voxel3D.player) or nil
        local ex,ey,ez=eye and (tonumber(eye[1]) or 0) or 0,eye and (tonumber(eye[2]) or 0) or 0,eye and (tonumber(eye[3]) or 0) or 0
        local sx,sy,sz=tonumber(a.visualSunX) or 0,tonumber(a.visualSunY) or 0,tonumber(a.visualSunZ) or 0
        local sl=sqrt(sx*sx+sy*sy+sz*sz);if sl>.001 then sx,sy,sz=sx/sl,sy/sl,sz/sl end
        local sh=sqrt(sx*sx+sz*sz);local spx,spz=0,1;if sh>.001 then spx,spz=-sz/sh,sx/sh end
        local mx,my,mz=tonumber(a.visualMoonX) or 0,tonumber(a.visualMoonY) or 0,tonumber(a.visualMoonZ) or 0
        local ml=sqrt(mx*mx+my*my+mz*mz);if ml>.001 then mx,my,mz=mx/ml,my/ml,mz/ml end
        local mh=sqrt(mx*mx+mz*mz);local mpx,mpz=spx,spz;if mh>.001 then mpx,mpz=-mz/mh,mx/mh end
        local sunX,sunY,sunZ,sunT=opticRayAnchor(ex,ey,ez,cx,cz,width,sx,sy,sz,top,span)
        local antiX,antiY,antiZ,antiT=opticRayAnchor(ex,ey,ez,cx,cz,width,-sx,-sy,-sz,top,span)
        local moonX,moonY,moonZ,moonT=opticRayAnchor(ex,ey,ez,cx,cz,width,mx,my,mz,top,span)
        -- Owner distances above remain exact front intersections. Only the
        -- analytic sky-optic mesh uses bounded raster/projection distances.
        local sunRT=sunT and opticProjectionDistance(sunT) or nil
        local antiRT=antiT and opticProjectionDistance(antiT) or nil
        local moonRT=moonT and opticProjectionDistance(moonT) or nil
        local useMoon=(tonumber(a.visualMoonVisible) or 0)>(tonumber(a.visualSunVisible) or 0)
        local lightX,lightY,lightZ,lpx,lpz
        if useMoon and moonX then lightX,lightY,lightZ,lpx,lpz=moonX,moonY,moonZ,mpx,mpz
        elseif sunX then lightX,lightY,lightZ,lpx,lpz=sunX,sunY,sunZ,spx,spz end

        local fogbow=clamp(a.vFogbow or 0,0,1)*opticsScale
        if fogbow>.015 and antiX then n=skyArc(n,ex,ey,ez,-sx,-sy,-sz,antiRT,40,PI*.08,PI*.92,max(6,floor(12*opticsScale+.5)),OPTIC_ARC_KIND,fogbow*.10,.92,.92,.90,2.4);st.optics=st.optics+1 end
        local sundog=clamp(a.vSundog or 0,0,1)*opticsScale
        if sundog>.015 and sunX then n=sundogs22(n,ex,ey,ez,sx,sy,sz,sunRT,sundog,a.visualSeed,false,celestialRealism);st.optics=st.optics+1 end
        local pillar=clamp(a.vLightPillar or 0,0,1)*opticsScale
        if pillar>.015 and lightX then
          local pdx,pdy,pdz,pt=useMoon and mx or sx,useMoon and my or sy,useMoon and mz or sz,useMoon and moonRT or sunRT
          local pa=pillar*(useMoon and .055 or .10)
          n=skyPillar(n,ex,ey,ez,pdx,pdy,pdz,pt,1.15,10.0,4,pa,useMoon and .78 or .91,useMoon and .86 or .86,useMoon and .96 or .72)
          if celestialRealism>=3 then n=skyPillar(n,ex,ey,ez,pdx,pdy,pdz,pt,2.05,8.2,4,pa*.42,useMoon and .82 or .96,useMoon and .88 or .89,useMoon and .98 or .76) end
          if celestialRealism>=4 then n=skyPillar(n,ex,ey,ez,pdx,pdy,pdz,pt,3.15,6.2,4,pa*.23,useMoon and .84 or .98,useMoon and .90 or .92,useMoon and 1.0 or .82) end
          if celestialRealism>=5 then n=skyPillar(n,ex,ey,ez,pdx,pdy,pdz,pt,.62,12.2,4,pa*.30,useMoon and .74 or .94,useMoon and .83 or .84,useMoon and .98 or .68) end
          st.optics=st.optics+1
        end
        local cza=clamp(a.vCircumzenithal or 0,0,1)*opticsScale
        if cza>.015 and sunX then n=skyArc(n,ex,ey,ez,sx,sy,sz,sunRT,32,PI*.20,PI*.80,max(5,floor(9*opticsScale+.5)),OPTIC_ARC_KIND,cza*.09,.83,.88,.96,1.2);st.optics=st.optics+1 end
        local cha=clamp(a.vCircumhorizontal or 0,0,1)*opticsScale
        if cha>.015 and sunX then n=skyArc(n,ex,ey,ez,sx,sy,sz,sunRT,46,PI*.12,PI*.42,max(4,floor(8*opticsScale+.5)),OPTIC_ARC_KIND,cha*.08,.91,.84,.72,1.25);st.optics=st.optics+1 end
        local glitter=clamp(a.vCrystalGlitter or 0,0,1)*opticsScale
        if glitter>.015 and lightX then local gc=max(2,floor(7*opticsScale+.5));for g=1,gc do local h=((a.visualSeed or .5)*23+g*.6180339)%1;local h2=((a.visualSeed or .5)*47+g*.4142135)%1;local gx=lightX+lpx*(h-.5)*width*.34;local gz=lightZ+lpz*(h-.5)*width*.34;local gy=lightY+(h2-.5)*span*2;n=plane(n,gx,gy,gz,lpx,lpz,1.8,gy-1.8,gy+1.8,5,glitter*.16,.92,.96,1.0) end;st.optics=st.optics+1 end
        local sunHalo=clamp(a.vSunHalo or 0,0,1)*opticsScale
        if sunHalo>.015 and sunX then n=halo22(n,ex,ey,ez,sx,sy,sz,sunRT,sunHalo,a.visualSeed,false,celestialRealism);st.optics=st.optics+1 end
        local moonHalo=clamp(a.vMoonHalo or 0,0,1)*opticsScale
        if moonHalo>.015 and moonX then n=halo22(n,ex,ey,ez,mx,my,mz,moonRT,moonHalo,a.visualSeed,true,celestialRealism);st.optics=st.optics+1 end
        local moondog=clamp(a.vMoondog or 0,0,1)*opticsScale
        if moondog>.015 and moonX then n=sundogs22(n,ex,ey,ez,mx,my,mz,moonRT,moondog,a.visualSeed,true,celestialRealism);st.optics=st.optics+1 end
        local corona=clamp(a.vCorona or 0,0,1)*opticsScale
        if corona>.015 and lightX then
          local cdx,cdy,cdz,ct=useMoon and mx or sx,useMoon and my or sy,useMoon and mz or sz,useMoon and moonRT or sunRT
          local seg=CORONA_SEGMENTS[celestialRealism] or 16;local ca=corona*(useMoon and .027 or .045)
          n=skyArc(n,ex,ey,ez,cdx,cdy,cdz,ct,4.45,0,PI*2,seg,OPTIC_ARC_KIND,ca,useMoon and .76 or .96,useMoon and .84 or .90,useMoon and .98 or .78,.78)
          if celestialRealism>=4 then n=skyArc(n,ex,ey,ez,cdx,cdy,cdz,ct,5.25,0,PI*2,seg,OPTIC_ARC_KIND,ca*.46,useMoon and .72 or .86,useMoon and .82 or .86,useMoon and .99 or .96,1.12) end
          if celestialRealism>=5 then n=skyArc(n,ex,ey,ez,cdx,cdy,cdz,ct,3.72,0,PI*2,seg,OPTIC_ARC_KIND,ca*.34,useMoon and .84 or .99,useMoon and .89 or .93,useMoon and 1.0 or .84,.92) end
          st.optics=st.optics+1
        end
        local glory=clamp(a.vGlory or 0,0,1)*opticsScale
        if glory>.015 and antiX then n=skyArc(n,ex,ey,ez,-sx,-sy,-sz,antiRT,5.5,0,PI*2,max(10,floor(16*opticsScale+.5)),OPTIC_ARC_KIND,glory*.040,.88,.84,.92,.8);st.optics=st.optics+1 end
      end
      local dust=clamp(a.vDustBands or 0,0,1)*scale
      if dust>.012 then for b=1,3 do local by=max(12,y0-16+b*6);n=plane(n,cx+tx*30,by,cz+tz*30,px,pz,width*.62,by-2.2,by+2.2,6,dust*(.045+b*.009),.82-(b-1)*.10,.45-(b-1)*.03,.26+(b-1)*.08) end;st.atmos=st.atmos+1 end
    end
  end
  return n,st
end

function A.probe(Voxel3D,frame,map) local n,st=build(Voxel3D,frame,map,false);st.vertices=n;return st end
function A.draw(Voxel3D,frame,map)
  if not(Voxel3D and Voxel3D.vp and love and love.graphics) then return false end
  local n,st=build(Voxel3D,frame,map,true);if n<=0 then return false end
  local sh=getShader();if not sh then return false end
  if not mesh or capacity<n then local cap=128;while cap<n do cap=cap*2 end;local ok,m=V.safeCall(love.graphics.newMesh,FORMAT,cap,"triangles","stream");if not(ok and m) then return false end;if mesh and mesh.release then V.safeCall(mesh.release,mesh) end;mesh=m;capacity=cap end
  if not V.safeCall(mesh.setVertices,mesh,rows,1,n) then return false end
  if mesh.setDrawRange and not V.safeCall(mesh.setDrawRange,mesh,1,n) then return false end
  V.safeCall(love.graphics.setBlendMode,"alpha","alphamultiply");V.safeCall(love.graphics.setDepthMode,"lequal",false)
  if not Voxel3D.beginEffect(sh) then return false end
  V.safeCall(sh.send,sh,"vp","row",Voxel3D.vp);V.safeCall(sh.send,sh,"time",tonumber(frame and frame.time) or 0)
  if st.dryVertices550>0 or st.virga>0 or st.atmos>0 then
    _WorldSpace=cached("WeatherWorldSpace",_WorldSpace)
    local x,z=0,0
    if _WorldSpace and _WorldSpace.currentOrigin then x,z=_WorldSpace.currentOrigin() end
    local origin=A._airOrigin550 or {0,0};A._airOrigin550=origin;origin[1],origin[2]=x,z
    V.safeCall(sh.send,sh,"airOrigin550",origin)
  end
  local ok=V.safeCall(love.graphics.draw,mesh);Voxel3D.endEffect()
  if ok then stats.drawCalls=stats.drawCalls+1;stats.vertices=n;stats.fronts=st.fronts;stats.virga=st.virga;stats.optics=st.optics;stats.atmos=st.atmos end
  return ok
end
function A.stats() return stats end
function A.invalidate() if mesh and mesh.release then pcall(mesh.release,mesh) end;if shader and shader.release then pcall(shader.release,shader) end;mesh,shader=nil,nil;capacity=0 end
return A
