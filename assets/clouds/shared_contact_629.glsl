#pragma language glsl3
// S618 isolated shared Cu contact field: one extinction/light integral for both owners.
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
uniform VolumeImage sharedDensity,previousDensity;
uniform vec3 boxCenter,boxExtent,currentCenter,currentExtent,prevCenter,prevExtent;
uniform float materialMix;
uniform Image sceneDepth;
uniform vec2 depthSize;
uniform vec4 clipZ,clipW;
uniform vec3 sunDir,moonDir,directRGB,moonRGB,diffuseRGB;
uniform float scatterOrder;
uniform float extinctionScale;
uniform vec3 currentCell,previousCell;
// Explicit parallel-axis slab handling avoids 0/0 on axis-aligned rays.
bool slab(vec3 o,vec3 d,out float lo,out float hi){
    vec3 a=boxCenter-boxExtent,b=boxCenter+boxExtent;
    lo=0.0;hi=1e8;
    for(int j=0;j<3;j++){
        if(abs(d[j])<1e-7){if(o[j]<a[j]||o[j]>b[j])return false;}
        else {float x=(a[j]-o[j])/d[j],y=(b[j]-o[j])/d[j];lo=max(lo,min(x,y));hi=min(hi,max(x,y));}
    }
    return hi>lo;
}
float sampleMaterial(VolumeImage field,vec3 p,vec3 center,vec3 extent){
    vec3 q=(p-center)/(2.0*extent)+.5;
    if(any(lessThan(q,vec3(0.0)))||any(greaterThan(q,vec3(1.0))))return 0.0;
    return max(0.0,Texel(field,q.xzy).r);
}
float rho(vec3 p){
    float now=sampleMaterial(sharedDensity,p,currentCenter,currentExtent);
    if(materialMix>=.999999)return now;
    float prev=sampleMaterial(previousDensity,p,prevCenter,prevExtent);
    // Blend the material, never two rendered RGBA images. Light samples use
    // this identical function, so illumination follows transported matter.
    return mix(prev,now,materialMix);
}
// Both incident and view extinction query the exact same summed density.
// S626: resolve the actual material interval and sampling pitch rather than
// spending a fixed 12 samples on a padded contact box. Current and previous
// field use a common conservative step size during transport interpolation.
float cellPitch(vec3 d){
    vec3 h=min(currentCell,previousCell);
    return 1.0/max(1e-5,length(d/h));
}
float lightT(vec3 p,vec3 d){
    float lo,hi;if(!slab(p,d,lo,hi))return 1.0;
    float n=clamp(ceil((hi-lo)/max(.1,cellPitch(d))),12.0,64.0);
    float dt=(hi-lo)/n,tau=0.0;
    for(int j=0;j<64;j++){
        if(float(j)>=n||tau>=14.0)break;
        tau+=rho(p+d*(lo+(float(j)+.5)*dt))*dt*extinctionScale;
    }
    return exp(-min(tau,60.0));
}
vec4 effect(vec4 color,Image tex,vec2 tc,vec2 sc){
    vec3 ray=normalize(rayPoint-eye);float lo,hi;
    if(!slab(eye,ray,lo,hi))discard;
    float z=Texel(sceneDepth,(floor(sc)+.5)/depthSize).r;
    if(z<.9999999){
        vec4 plane=clipZ-(2.0*z-1.0)*clipW;
        float denom=dot(plane,vec4(ray,0.0));if(abs(denom)<1e-7)discard;
        hi=min(hi,max(0.0,-dot(plane,vec4(eye,1.0))/denom));
    }
    if(hi<=lo)discard;
    float n=clamp(ceil((hi-lo)/3.0),8.0,128.0),dt=(hi-lo)/n;
    // HG angular-mean normalized phase. Direction from sample to observer
    // and incident-source direction are both outward; forward scatter when aligned.
    float mu=clamp(dot(ray,sunDir),-1.0,1.0),g=.38;
    float phase=(1.0-g*g)/pow(max(.0001,1.0+g*g-2.0*g*mu),1.5);
    float lunarMu=clamp(dot(ray,moonDir),-1.0,1.0);
    float lunarPhase=(1.0-g*g)/pow(max(.0001,1.0+g*g-2.0*g*lunarMu),1.5);
    vec3 L=vec3(0.0);float T=1.0;
    for(int i=0;i<128;i++){
        if(float(i)>=n||T<.001)break;
        vec3 p=eye+ray*(lo+(float(i)+.5)*dt);
        float d=rho(p);if(d<=0.000001)continue;
        float a=1.0-exp(-d*extinctionScale*dt);
        float directT=max(max(directRGB.r,directRGB.g),directRGB.b)>0.0?lightT(p,sunDir):1.0;
        float lunarT=max(max(moonRGB.r,moonRGB.g),moonRGB.b)>0.0?lightT(p,moonDir):1.0;
        float t0=lightT(p,vec3(0,1,0));
        float t1=lightT(p,normalize(vec3(.75,.66,0)));
        float t2=lightT(p,normalize(vec3(-.75,.66,0)));
        float t3=lightT(p,normalize(vec3(0,.66,.75)));
        float t4=lightT(p,normalize(vec3(0,.66,-.75)));
        float skyT=(t0+t1+t2+t3+t4)*.2;
        // S628 research: one bounded indirect-light octave. Approximate
        // redirected incident energy with a longer transport mean free path.
        // The difference removes the unscattered source (zero at T=1), and
        // vanishes in the opaque limit. This is a closure, not a full RTE solve.
        // Both orders use identical material, position and celestial spectra.
        float skyIndirect=(sqrt(t0)+sqrt(t1)+sqrt(t2)+sqrt(t3)+sqrt(t4))*.2-skyT;
        float directIndirect=sqrt(directT)-directT;
        // Isotropic angular mean for the diffuse order; no exposure/palette
        // modification, no opacity boost, no brightness when lights are zero.
        vec3 S=directRGB*(directT*phase+scatterOrder*directIndirect)+moonRGB*(lunarT*lunarPhase+scatterOrder*(sqrt(lunarT)-lunarT))+diffuseRGB*(skyT+scatterOrder*skyIndirect);
        L+=T*a*S;T*=1.0-a;
    }
    float opacity=1.0-T;if(opacity<=.000001)discard;
    // Straight alpha for the existing host alpha/alphamultiply composition.
    vec3 outC=max(L/opacity,vec3(0.0));
#ifndef LOVE_GAMMA_CORRECT
    // S629: same single linear-to-display transfer as ordinary S571 volumes.
    // Alpha is Beer extinction and is never gamma transformed.
    outC=linearToGammaPrecise(outC);
#endif
    return vec4(outC,opacity);
}
#endif
