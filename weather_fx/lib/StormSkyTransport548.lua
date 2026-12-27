-- Four equal-solid-angle quadrature weights for the visible upper hemisphere.
-- Coordinates use the storm's wind-aligned basis. Horizontal camera rotation
-- never changes the incident sky sampled at a water parcel.
local M = {}

local hemisphere = [[
float skyVisibility548(vec3 p) {
    // Zenith plus three directions at sin(elevation) = 1/3.
    // Their weighted first and second vertical moments are 1/2 and 1/3.
    const vec3 directions[4] = vec3[4](
        vec3(0., 0., 1.),
        vec3(.94280904, 0., .33333333),
        vec3(-.47140452, .81649658, .33333333),
        vec3(-.47140452, -.81649658, .33333333));
    float visibility = 0.;
    for (int j = 0; j < 4; j++) {
        float tau = lightTau(p, directions[j]);
        visibility += exp(-.55*tau);
    }
    return visibility*.25;
}
]]

local function replaceOnce(source, original, replacement)
    local first, last = source:find(original, 1, true)
    assert(first and not source:find(original, last+1, true), 'unexpected sky transport shader layout')
    return source:sub(1, first-1)..replacement..source:sub(last+1)
end

function M.apply(source)
    local integration = [[
// Resolve short water intervals before assigning one scattering sample to
// their combined extinction. Shade at the absorption-weighted depth; a thin
// feature at the end of the bin no longer lights as if it were at the front.
void opticalBin548(vec3 o, vec3 d, float start, float dt,
                   out float t, out float w, out float opacity) {
    int count = int(clamp(ceil(dt/22.), 1., 16.));
    float stepLen = dt/float(count);
    float T = 1.;
    float moment = 0.;
    float waterMoment = 0.;
    for (int j=0; j<16; j++) {
        if (j>=count) break;
        float u = (float(j)+.5)*stepLen;
        float waterAmount = rho(o+d*(start+u));
        if (waterAmount>.003) {
            float a = 1.-exp(-extinction()*stepLen*waterAmount);
            float contribution = T*a;
            moment += contribution*u;
            waterMoment += contribution*waterAmount;
            T *= 1.-a;
        }
    }
    opacity = 1.-T;
    t = start+moment/max(opacity,.0000001);
    w = waterMoment/max(opacity,.0000001);
}
]]
    local effect = 'vec4 effect(vec4 color,'
    source = replaceOnce(source, effect, integration..'\n'..effect)
    source = replaceOnce(source, [[        float t=hit.x+(float(i)+.5)*dt;
        vec3 p=o+d*t;
        float w=rho(p);
        if(w>.003) {
            float a=1.-exp(-extinction()*dt*w);]], [[        float t,w,a;
        opticalBin548(o,d,hit.x+float(i)*dt,dt,t,w,a);
        if(a>.000001) {
            vec3 p=o+d*t;]])
    -- One count per storm avoids per-pixel jumps in quadrature on long chords.
    source = replaceOnce(source, 'const int N=48;', [[
    int N = int(mix(48.,144.,smoothstep(1850.,5300.,max(halfSize.x,halfSize.y)))+.5);]])
    local marker = 'vec3 scatter(vec3 p,'
    source = replaceOnce(source, marker, hemisphere..'\n'..marker)
    source = replaceOnce(source, 'float skyTau=lightTau(p,vec3(0.,0.,1.));',
        'float skyVisibility=skyVisibility548(p);')
    return replaceOnce(source, 'exp(-.55*skyTau)', 'skyVisibility')
end

-- S687. Measure the shortest horizontal gap to the actual wind-aligned
-- storm box. A bank can cover the player while its center is very far away.
-- The interval policy must therefore ignore camera direction and projection.
function M.pairFraction687(d,eye)
    local dx,dz=eye[1]-d.x,eye[3]-d.z
    local x=math.max(0,math.abs(dx*d.vx+dz*d.vz)-d.rx)
    local z=math.max(0,math.abs(dz*d.vx-dx*d.vz)-d.rz)
    local radius=math.max(d.rx,d.rz)
    local near=math.max(1200,.4*radius)
    local far=math.max(4800,1.6*radius)
    local t=math.min(1,math.max(0,(math.sqrt(x*x+z*z)-near)/(far-near)))
    return t*t*(3-2*t)
end

-- Keep the original 22-unit density quadrature, including thin distant
-- fringes. Fold adjacent optical intervals into one absorption-weighted
-- lighting evaluation. Introduce pairs in low-discrepancy order so that
-- moving toward the bank refines one local pair at a time, never the whole
-- column at once. The original transmittance cutoff still applies halfway
-- through a pair. The caller retains the unmodified source for receivers.
function M.range687(source)
    source=replaceOnce(source,'void opticalBin548(vec3 o, vec3 d, float start, float dt,',[[
uniform float pairFraction687;
void opticalBin548(vec3 o, vec3 d, float start, float dt, bool paired687, float next687, float eyeT687,]])
    source=replaceOnce(source,[[    for (int j=0; j<16; j++) {
        if (j>=count) break;
        float u = (float(j)+.5)*stepLen;
        float waterAmount = rho(o+d*(start+u));]],[[    int limit687=paired687 ? 2*count : count;
    for (int j=0; j<32; j++) {
        if (j>=limit687 || (j==count && T*eyeT687<.012)) break;
        // Preserve the exact original sample origins at long ranges.
        bool second687=j>=count;
        float local687=(float(second687 ? j-count : j)+.5)*stepLen;
        float waterAmount = rho(o+d*((second687 ? next687 : start)+local687));
        float u=second687 ? (next687-start)+local687 : local687;]])
    return replaceOnce(source,[[        opticalBin548(o,d,hit.x+float(i)*dt,dt,t,w,a);]],[[
        bool paired687=i+1<N && (i%2)==0 && fract(float(i)*.309016994375+.5)<pairFraction687;
        opticalBin548(o,d,hit.x+float(i)*dt,dt,paired687,hit.x+float(i+1)*dt,T,t,w,a);
        if (paired687) i++;]])
end

return M
