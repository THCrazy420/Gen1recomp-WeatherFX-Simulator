#pragma language glsl3
// S648 isolated stratocumulus fragment group. One ordered optical integral.
// Texture storage X/Z/Y; all rays, lengths and bounds in host world XYZ.
varying vec3 rayPoint;
uniform mat4 vp;
uniform vec3 eye;
uniform vec3 rightAxis;
uniform vec3 upAxis;
uniform vec4 drawRect;
#ifdef VERTEX
vec4 position(mat4 transform_projection, vec4 vertex_position) {
    vec2 ndc=mix(drawRect.xy,drawRect.zw,vertex_position.xy*.5+.5);
    vec3 f=normalize(cross(rightAxis,upAxis));
    vec4 fc=vp*vec4(f,0.0);
    if(fc.w<0.0){f=-f;fc=-fc;}
    vec4 r=vp*vec4(rightAxis,0.0),u=vp*vec4(upAxis,0.0);
    vec4 c=vp*vec4(eye,1.0)+fc*16.0;
    vec2 a=r.xy-ndc*r.w,b=u.xy-ndc*u.w,k=ndc*c.w-c.xy;
    float det=a.x*b.y-a.y*b.x;
    rayPoint=eye+f*16.0+rightAxis*((k.x*b.y-k.y*b.x)/det)+upAxis*((a.x*k.y-a.y*k.x)/det);
    vec4 clip=vp*vec4(rayPoint,1.0);
    return vec4(ndc*clip.w,0.0,clip.w);
}
#endif
#ifdef PIXEL
uniform VolumeImage density0,density1,density2,density3;
uniform vec3 centers[4],extents[4],cells[4];
uniform vec4 weights,edgeLosses;
uniform Image sceneDepth;
uniform vec2 depthSize;
uniform vec4 clipZ,clipW;
uniform vec3 sunDir,moonDir,directRGB,moonRGB,diffuseRGB;
uniform float extinctionScale;
float sampleField(VolumeImage f,vec3 p,int i){
    vec3 q=(p-centers[i])/(2.0*extents[i])+.5;
    if(weights[i]<=0.0||any(lessThan(q,vec3(0.0)))||any(greaterThan(q,vec3(1.0))))return 0.0;
    float r=max(0.0,Texel(f,q.xzy).r);
    // S653 local selective evaporation: thin pockets erode faster than the
    // dense centres. Do not shrink the AABB or discard low density samples.
    return r*weights[i]*(1.0-clamp(edgeLosses[i],0.0,1.0)*(1.0-clamp(r,0.0,1.0)));
}
float field(int i,vec3 p){
    if(i==0)return sampleField(density0,p,0);
    if(i==1)return sampleField(density1,p,1);
    if(i==2)return sampleField(density2,p,2);
    return sampleField(density3,p,3);
}
float rho(vec3 p){return field(0,p)+field(1,p)+field(2,p)+field(3,p);}
bool slab(int i,vec3 o,vec3 d,out float lo,out float hi){
    lo=0.0;hi=1e8;if(weights[i]<=0.0)return false;
    vec3 a=centers[i]-extents[i],b=centers[i]+extents[i];
    for(int j=0;j<3;j++){
        if(abs(d[j])<1e-7){if(o[j]<a[j]||o[j]>b[j])return false;}
        else{float x=(a[j]-o[j])/d[j],y=(b[j]-o[j])/d[j];lo=max(lo,min(x,y));hi=min(hi,max(x,y));}
    }
    return hi>lo;
}
float pitch(int i,vec3 d){return 1.0/max(1e-5,length(d/cells[i]));}
// Light extinction is additive in optical depth, even for intersecting boxes.
// Integrate each occupied interval independently, never the empty gap between fragments.
float lightT(vec3 p,vec3 d){
    float tau=0.0;
    for(int i=0;i<4;i++){
        float lo,hi;if(!slab(i,p,d,lo,hi))continue;
        float n=clamp(ceil((hi-lo)/max(.1,pitch(i,d))),4.0,16.0),dt=(hi-lo)/n;
        for(int j=0;j<16;j++){
            if(float(j)>=n)break;
            tau+=field(i,p+d*(lo+(float(j)+.5)*dt))*dt*extinctionScale;
        }
    }
    return exp(-min(tau,60.0));
}
float phaseFor(vec3 ray,vec3 dir){
    float g=.38,mu=clamp(dot(ray,dir),-1.0,1.0);
    float hg=(1.0-g*g)/pow(max(.04,1.0+g*g-2.0*g*mu),1.5);
    float side=(1.0-g*g)/pow(1.0+g*g,1.5);
    return clamp(.28+.72*hg/max(.01,side),.24,2.4);
}
vec4 effect(vec4 color,Image tex,vec2 tc,vec2 sc){
    vec3 ray=normalize(rayPoint-eye);
    float limit=1e8,z=Texel(sceneDepth,(floor(sc)+.5)/depthSize).r;
    if(z<.9999999){vec4 plane=clipZ-(2.0*z-1.0)*clipW;float denom=dot(plane,vec4(ray,0.0));if(abs(denom)<1e-7)discard;limit=max(0.0,-dot(plane,vec4(eye,1.0))/denom);}
    float starts[4],ends[4],events[8];
    for(int i=0;i<4;i++){
        float lo,hi;bool hit=slab(i,eye,ray,lo,hi);hi=min(hi,limit);
        if(!hit||hi<=lo){lo=1e8;hi=1e8;}
        starts[i]=lo;ends[i]=hi;events[i*2]=lo;events[i*2+1]=hi;
    }
    // Sort all enter/exit boundaries. A thin isolated wisp gets its own
    // sampling interval even when far from the largest cloud component.
    for(int i=0;i<7;i++)for(int j=i+1;j<8;j++)if(events[j]<events[i]){float t=events[i];events[i]=events[j];events[j]=t;}
    float T=1.0;vec3 L=vec3(0.0);float sp=phaseFor(ray,sunDir),mp=phaseFor(ray,moonDir);
    for(int k=0;k<7;k++){
        float lo=events[k],hi=events[k+1];if(hi<=lo||lo>=1e8)continue;
        float mid=(lo+hi)*.5,stepSize=1e8;
        for(int i=0;i<4;i++)if(mid>=starts[i]&&mid<ends[i])stepSize=min(stepSize,pitch(i,ray));
        if(stepSize>=1e8)continue;
        float n=clamp(ceil((hi-lo)/max(.1,stepSize*.75)),4.0,48.0),dt=(hi-lo)/n;
        for(int j=0;j<48;j++){
            if(float(j)>=n||T<.001)break;
            vec3 p=eye+ray*(lo+(float(j)+.5)*dt);float d=rho(p);if(d<=0.0)continue;
            float a=1.0-exp(-d*extinctionScale*dt);
            float st=max(max(directRGB.r,directRGB.g),directRGB.b)>0.0?lightT(p,sunDir):1.0;
            float mt=max(max(moonRGB.r,moonRGB.g),moonRGB.b)>0.0?lightT(p,moonDir):1.0;
            float at=lightT(p,vec3(0,1,0));
            // Bounded source-dependent indirect closure, no emissive floor.
            vec3 S=directRGB*(st*sp+.65*(sqrt(st)-st))+moonRGB*(mt*mp+.65*(sqrt(mt)-mt))+diffuseRGB*(at+.65*(sqrt(at)-at));
            L+=T*a*S;T*=1.0-a;
        }
    }
    float opacity=1.0-T;if(opacity<=.000001)discard;
    vec3 outC=max(L/opacity,vec3(0.0));
#ifndef LOVE_GAMMA_CORRECT
    outC=linearToGammaPrecise(outC);
#endif
    return vec4(outC,opacity);
}
#endif
