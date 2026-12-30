-- Transform the view shader before compilation, including the adaptive
-- interior pass. Preserve the original density source for rain and terrain.
-- Refuse unfamiliar layouts.
local M={}
local function swap(s,from,to)
    local a,b=s:find(from,1,true)
    assert(a and not s:find(from,b+1,true),'unrecognized storm light layout')
    return s:sub(1,a-1)..to..s:sub(b+1)
end

function M.apply(s)
    -- Keep all five integration intervals, including the two short probes
    -- at the parcel. A single density site avoids five copies of every
    -- tower, plume, ice and shelf calculation in each lighting branch.
    s=swap(s,[[    return extinction()*(a*rho(p+d*(.5*a))+(b-a)*rho(p+d*(a+b)*.5)+
        (c-b)*rho(p+d*(b+c)*.5)+(e-c)*rho(p+d*(c+e)*.5)+(endT-e)*rho(p+d*(endT+e)*.5));]],[[    float left701=0.,tau701=0.;
    for(int k701=0;k701<5;k701++) {
        float right701=k701==0?a:k701==1?b:k701==2?c:k701==3?e:endT;
        tau701+=(right701-left701)*rho(p+d*(left701+right701)*.5);
        if(right701>=endT) break;
        left701=right701;
    }
    return extinction()*tau701;]])
    -- Do not sample the relief of a light that scatter already rejects.
    local height=s:find('uniform float parentFraction549;',1,true)
        and 'halfSize.z*parentFraction549' or 'halfSize.z'
    local delta='float delta=clamp('..height..'*.055,3.,25.);'
    s=swap(s,'            '..delta..'\n'..[[            vec3 sunLocal=boxDir(sunDir),moonLocal=boxDir(moonDir);
            float sunEdge=clamp(1.+1.65*(w-rho(p+delta*sunLocal)),.64,1.35);
            float moonEdge=clamp(1.+1.65*(w-rho(p+delta*moonLocal)),.64,1.35);
]],'')
    s=swap(s,'vec3 source,float edgeLight) {','vec3 source,float w) {')
    s=swap(s,'    float tau=min(16.,lightTau(p,boxDir(dir)));','    '..delta..'\n'..[[    vec3 local701=boxDir(dir);
    float tau=min(16.,lightTau(p,local701));
    // Edge modulation changes the direct term by at most
    // .70 * 2.061 * .36 * exp(-7) < .00048 times the source.
    float edgeLight=1.;
    if(tau<7.) edgeLight=clamp(1.+1.65*(w-rho(p+delta*local701)),.64,1.35);]])
    -- Return some diffuse tail energy to forward scattering. At zero
    -- optical depth and neutral relief the angular mean stays 1.394
    -- before the common .70 scale (g=.41, capped HG mean .97735).
    s=swap(s,[[    return .70*source*((.61+.39*min(2.5,phase))*exp(-tau)*edgeLight
        +.31*exp(-.36*tau)+.105*exp(-.11*tau));]],[[    return .70*source*((.530444+.51*min(3.,phase))*exp(-tau)*edgeLight
        +.29*exp(-.36*tau)+.075*exp(-.11*tau));]])
    -- A single scatter site also shares the probe loop between the sun
    -- and moon. Keep the two contributions in the original order. The
    -- cutoff below must agree with the original scatter guard.
    local guard='if(max(max(source.r,source.g),source.b)<.0001) return vec3(0.);'
    assert(s:find(guard,1,true),'unrecognized storm light cutoff')
    s=swap(s,'            radiance+=scatter(p,rd,sunDir,sunRGB,sunEdge)+scatter(p,rd,moonDir,moonRGB,moonEdge);',
        [[            vec3 direct701=vec3(0.);
            for(int l701=0;l701<2;l701++) {
                direct701+=scatter(p,rd,l701==0?sunDir:moonDir,l701==0?sunRGB:moonRGB,w);
                if(max(max(moonRGB.r,moonRGB.g),moonRGB.b)<.0001) break;
            }
            radiance+=direct701;]])
    return s
end

return M
