// S654 pixel stage, assembled with the original group carrier and fields.
// Each @...@ insertion is code from the same parent renderer. In particular
// changing a child's solar illumination does not change its view extinction.
uniform VolumeImage frontNativeCbA,frontNativeCbB;
uniform vec4 s417AmbientLifecycleShape,s417AmbientDissipation;
uniform vec2 s416AmbientLifecycleEnvelope;
uniform vec3 volumeCenter,volumeExtent,originalCenter,originalExtent;
uniform float s440GeneratedBoundaryFeather,frontNativeCbMix,volumePhase,marchSteps;
uniform float transfer,childScale;
uniform vec2 parentContrast691;
uniform bool exactSlab;
const float volumeMode=5.0;
#define s632SunDir sunDir
#define s632MoonDir moonDir
#define s632SunRGB directRGB
#define s632MoonRGB moonRGB
#define s533DiffuseRGB diffuseRGB
@NOISE@
float parentDensity(vec3 wp) {
    vec3 q=(wp-originalCenter)/max(originalExtent,vec3(.001));
    @MATERIAL@
    return sourceRho;
}
float densityAt(vec3 wp,out float unused) {
    unused=0.0;
    if(transfer<=0.0) return parentDensity(wp);
    float child=childScale*rho(wp);
    if(transfer>=1.0) return child;
    return mix(parentDensity(wp),child,transfer);
}
vec3 incident(vec3 wp,vec3 ray,float sigma,float spread) {
    float su1=0.0,su2=0.0,su3=0.0;
    // Transition from the parent's quadrature to the bounded per-crop
    // optical-depth integral only when children move well outside its box.
    float separated=transfer*smoothstep(1.08,1.35,spread);
    vec3 separatedTau=vec3(0.0);
    if(separated>0.0) {
        vec3 tr=vec3(lightT(wp,sunDir),lightT(wp,moonDir),lightT(wp,vec3(0,1,0)));
        separatedTau=-log(max(tr,vec3(1e-12)))*childScale;
    }
    vec3 finalTau=separatedTau;
    if(separated<1.0) {
        @TAU@
        finalTau=mix(tau632,separatedTau,separated);
    }
    vec3 tau632=finalTau;
    float h=clamp((wp.y-originalCenter.y)/max(originalExtent.y,.001)*.5+.5,0.0,1.0);
    float crown=smoothstep(.22,.92,h);
    vec3 lightColor;
    @LIGHT@
    return lightColor;
}
vec4 effect(vec4 color,Image tex,vec2 tc,vec2 sc) {
    vec3 ray=normalize(rayPoint-eye);
    vec3 b0=volumeCenter-volumeExtent,b1=volumeCenter+volumeExtent;
    vec3 inv=1.0/(sign(ray+vec3(.000001))*max(abs(ray),vec3(.0005)));
    vec3 t0=(b0-eye)*inv,t1=(b1-eye)*inv;
    vec3 tn=min(t0,t1),tf=max(t0,t1);
    float enter=max(0.0,max(max(tn.x,tn.y),tn.z)),exitT=min(min(tf.x,tf.y),tf.z);
    if(exactSlab) {
        enter=0.0;exitT=1e12;
        for(int j=0;j<3;j++){
            if(abs(ray[j])<1e-7){if(eye[j]<b0[j]||eye[j]>b1[j])discard;}
            else{float x=(b0[j]-eye[j])/ray[j],y=(b1[j]-eye[j])/ray[j];enter=max(enter,min(x,y));exitT=min(exitT,max(x,y));}
        }
    }
    float z=Texel(sceneDepth,(floor(sc)+.5)/depthSize).r;
    if(z<.9999999){
        vec4 plane=clipZ-(2.0*z-1.0)*clipW;
        float denom=dot(plane,vec4(ray,0.0));if(abs(denom)<1e-7)discard;
        exitT=min(exitT,max(0.0,-dot(plane,vec4(eye,1.0))/denom));
    }
    if(exitT<=enter) discard;
    vec3 entryWp=eye+ray*enter;
    float phaseA=wxNoise2(entryWp.xy/18.0+vec2(entryWp.z/37.0,volumePhase*19.1));
    float phaseB=wxNoise2(entryWp.yz/18.0+vec2(entryWp.x/41.0,volumePhase*7.3));
    float rayPhase=fract(phaseA*.57+phaseB*.43);
    float pathLen=max(.001,exitT-enter);
    float T=1.0;vec3 L=vec3(0.0);
    float scSum691=0.0,scWeight691=0.0;
    float strength691=parentContrast691.x*(1.0-transfer);
    // Keep the registered parent step budget at handoff. Increase samples
    // rather than decimating the parent lattice as support spreads.
    float stretch=max(max(volumeExtent.x/originalExtent.x,volumeExtent.y/originalExtent.y),volumeExtent.z/originalExtent.z);
    float count=min(128.0,max(marchSteps,marchSteps*stretch));
    // Once only crops contribute, insert their exact entry/exit cuts into
    // the registered grid. A thin parcel behind a long gap receives its own
    // interval. Overlaps are integrated once, with additive extinction.
    float cuts[8];int n=0;
    if(transfer>=1.0) {
        for(int j=0;j<4;j++){
            float a,b;
            if(slab(j,eye,ray,a,b) && a<exitT && b>enter){
                if(a>enter)cuts[n++]=a;
                if(b<exitT)cuts[n++]=b;
            }
        }
        for(int i=0;i<7;i++)for(int j=i+1;j<8;j++)
            if(j<n && cuts[j]<cuts[i]){float x=cuts[j];cuts[j]=cuts[i];cuts[i]=x;}
    }
    float lo=enter,fi=0.0;int cut=0;
    for(int i=0;i<136;i++){
        if(fi>=count)break;
        float hi=enter+min(1.0,(fi+1.0)/count)*pathLen;
        float jitter=fract(rayPhase+fi*.61803398875)-.5;
        if(cut<n && cuts[cut]<hi)hi=cuts[cut++];
        else fi+=1.0;
        float dt=hi-lo,mid=.5*(lo+hi);lo=hi;
        if(dt<=0.0)continue;
        if(transfer<=0.0)dt=max(.001,dt);
        float unused=0.0,d=densityAt(eye+ray*(mid+jitter*dt*.62),unused);
        // Match S142 before the resident's scattering cutoff. Reuse this
        // view sample, including its true width and midpoint height.
        if(strength691>0.0 && d>0.0) {
            float h=clamp((eye.y+ray.y*mid-originalCenter.y)/max(originalExtent.y,.001)*.5+.5,0.0,1.0);
            float tau=d*(1.0-h)*1.92/parentContrast691.y;
            float weight=(dt/pathLen)*min(marchSteps,24.0);
            scSum691+=(.32+.68*exp(-max(0.0,tau)))*d*weight;
            scWeight691+=d*weight;
        }
        if(d<=.004*(1.0-transfer))continue;
        float a=1.0-exp(-clamp(d*extinctionScale*dt,0.0,6.0));
        L+=T*a*incident(eye+ray*mid,ray,extinctionScale,stretch);
        T*=1.0-a;
    }
    float alpha=clamp(1.0-T,0.0,.988);
    if(alpha<=mix(.002,.000001,transfer))discard;
    vec3 outC=clamp(L/max(alpha,.000001),vec3(0.0),vec3(1.25));
    if(strength691>0.0) {
        float scLight=scWeight691>.0005 ? scSum691/scWeight691 : .5;
        outC*=mix(1.0,.76+.45*scLight,strength691);
    }
#ifndef LOVE_GAMMA_CORRECT
    outC=linearToGammaPrecise(max(outC,vec3(0.0)));
#endif
    return vec4(outC,min(.84,alpha))*color;
}
#endif
