-- Keep one copy of the full storm material in secondary rays. Some drivers
-- inline and specialize the tower loop for every call site on the first
-- draw. Only transform the known six-lobe view, never ground or rain.
local M={}
local function pos(s,token,start)
    local i,j=s:find(token,start or 1,true)
    assert(i,'unrecognized storm lighting layout')
    return i,j
end
local function replace(s,token,new)
    local i,j=pos(s,token)
    assert(not s:find(token,j+1,true),'ambiguous storm lighting layout')
    return s:sub(1,i-1)..new..s:sub(j+1)
end
local function section(s,first,last)
    local i=pos(s,first)
    return s:sub(i,pos(s,last,i)-1)
end

function M.apply(s)
    pos(s,'uniform int skyCount721;')
    pos(s,'uniform float parentFraction549;')
    pos(s,'float sampleWeight554=0.;')
    pos(s,'if(tau<7.) edgeLight=clamp(1.+1.65*(w-rho(p+delta*local701)),.64,1.35);')
    local probes=section(s,'    float a=min(endT*.09','    float left701')
    local dirs=section(s,'    const vec3 skyDirections553[6]','    vec3 incident=vec3(0.);')
    local phase=section(s,'    float g=.41;','\n}')
    phase=replace(phase,'return .70*source','direct+=.70*source')
    local lighting=[[
uniform vec3 skyLobes553[6];
uniform int skyCount721;
void lighting723(vec3 face,vec3 rd,float w,bool hasFace,vec3 center,bool hasSky,
                 out vec3 direct,out vec3 ambient) {
]]..dirs..[[
    direct=vec3(0.);
    ambient=vec3(0.);
    float delta=clamp(halfSize.z*parentFraction549*.055,3.,25.);
    // Two directional lights at the face and six diffuse directions at
    // the absorption centroid. The tail iteration only flushes diffuse.
    for(int j=hasFace ? -2 : 0;j<(hasSky ? skyCount721 : 0);j++) {
        vec3 dir,source;
        if(j<0) {
            source=j==-2 ? sunRGB : moonRGB;
            if(max(max(source.r,source.g),source.b)<.0001) continue;
            dir=j==-2 ? sunDir : moonDir;
        } else {
            dir=skyDirections553[j];
            source=skyLobes553[j];
        }
        vec3 p=j<0 ? face : center;
        vec3 d=boxDir(dir);
        float endT=max(0.,boxRange(p,d).y);
]]..probes..[[
        float left=0.,tau=0.,edgeLight=1.;
        // Five path intervals. Only a visible directional light needs
        // the sixth (near-face relief) lookup. Keep a uniform loop bound.
        for(int k=0;k<skyCount721;k++) {
            bool relief=k==5;
            if(relief && (j>=0 || tau*extinction()>=7.)) break;
            float right=k==0?a:k==1?b:k==2?c:k==3?e:endT;
            vec3 q=relief ? p+delta*d : p+d*(left+right)*.5;
            float water723=rho(q);
            if(relief) edgeLight=clamp(1.+1.65*(w-water723),.64,1.35);
            else tau+=(right-left)*water723;
            left=right;
        }
        tau*=extinction();
        if(j>=0) {
            ambient+=source*(1./(1.+.20*max(0.,tau)));
        } else {
            tau=min(16.,tau);
]]..phase..[[
        }
    }
    ambient*=.69/6.;
}
]]
    s=replace(s,section(s,'float lightTau(vec3 p,vec3 d) {','// Resolve short water intervals'),lighting)
    -- Keep the exact flash, ice response, haze and transmittance order.
    local flash=section(s,'            if(flashPoint.w>.0001) {','float weight554=T*a')
    local haze='float haze=1.-exp(-t/max(1400.,airVisibility));'
    flash=replace(flash,haze,'')
    s=replace(s,'vec3 direct721=vec3(0.);','vec3 face723=vec3(0.);float w723=0.,a723=0.,haze723=0.;')
    s=replace(s,section(s,'            vec3 radiance=vec3(0.);','float weight554=T*a'),
        '            '..haze..'\n            face723=p;w723=w;a723=a;haze723=haze;\n            ')
    s=replace(s,'direct721=T*a*radiance;T*=1.-a;','')
    return replace(s,[[        if(sampleWeight554>0.) L+=sampleWeight554*skyDiffuse553(o+d*sampleT554);
        if(ending721) break;
        L+=direct721;]],[[        if(a723>0. || sampleWeight554>0.) {
            vec3 radiance,ambient723;
            lighting723(face723,rd,w723,a723>0.,o+d*sampleT554,sampleWeight554>0.,radiance,ambient723);
            if(sampleWeight554>0.) L+=sampleWeight554*ambient723;
            if(a723>0.) {
                vec3 p=face723;
                float w=w723,a=a723,haze=haze723;
]]..flash..[[L+=T*a*radiance;T*=1.-a;
            }
        }
        if(ending721) break;]])
end
return M
