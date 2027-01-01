-- Render optically thick regional cloud interiors at reduced linear resolution.
-- Low-alpha and high-contrast boundaries are integrated at native resolution.
-- This layer belongs to a single draw. No prior frame, pose or light survives.
local M={}
local graphics=love.graphics
local sources=setmetatable({}, {__mode='k'})
local variants=setmetatable({}, {__mode='k'})
local failures=setmetatable({}, {__mode='k'})
local layer,neutral,width,height,layerTarget,colorFormat,depthFormat
local resourceFailure
local composite721,failed721
-- The full adaptive shader re-evaluates most thin or horizon pixels after
-- the reduced pass. On constrained tiers, resolve the current premultiplied
-- cloud layer directly. Preserve the mesh depth against the real terrain.
local function prepareHalf721()
    if failed721 then error(failed721,0) end
    if not composite721 then
        local ok,result=pcall(graphics.newShader,[[
#pragma language glsl3
varying vec2 rayUV;
#ifdef VERTEX
vec4 position(mat4 transform_projection,vec4 pos) {
    rayUV=.5*pos.xy+.5;
    return vec4(pos.xy,.999999,1.);
}
#endif
#ifdef PIXEL
uniform Image storm721;
vec4 effect(vec4 color,Image unused,vec2 uv,vec2 sc) {
    return Texel(storm721,rayUV);
}
#endif
]])
        if not ok then failed721=tostring(result);error(failed721,0) end
        composite721=result
    end
end

local resolve=[[
uniform Image interior549;
uniform int resolve549;
uniform vec2 coarseSize549;
bool resolveInterior549(vec2 position, out vec4 value) {
    if (resolve549==0) return false;
    // Near-horizontal rays cross long distances through the low shelf.
    // Keep the thin structures at this horizon on the native pixel rays.
    vec3 guardRay=normalize(mix(mix(corner00,corner10,position.x),mix(corner01,corner11,position.x),position.y));
    if(abs(guardRay.y)<.065) return false;
    vec2 xy=position*coarseSize549-.5;
    vec2 lower=floor(xy);
    vec2 f=fract(xy);
    vec2 uv=(lower+.5)/coarseSize549;
    vec2 stepSize=1./coarseSize549;
    vec4 a=Texel(interior549,uv);
    vec4 b=Texel(interior549,uv+vec2(stepSize.x,0.));
    vec4 c=Texel(interior549,uv+vec2(0.,stepSize.y));
    vec4 e=Texel(interior549,uv+stepSize);
    vec4 lo=min(min(a,b),min(c,e)),hi=max(max(a,b),max(c,e));
    // Require smooth coverage at all four taps. Mixed coverage can reveal a
    // feather, inset or silhouette; let the original ray resolve that pixel.
    bool dense=lo.a>=.80;
    if (lo.a<.20 || hi.a-lo.a>(dense ? .070 : .020)) return false;
    vec3 span=hi.rgb-lo.rgb;
    if (max(max(span.r,span.g),span.b)>(dense ? .12 : .024)) return false;
    vec4 premul=mix(mix(a,b,f.x),mix(c,e,f.x),f.y);
    value=vec4(premul.rgb/max(.0001,premul.a),premul.a);
    return true;
}
]]

function M.remember(shader,source)
    sources[shader]=source
    return shader
end

-- The same volume program can trace native pixels and refine edges. Keep
-- an unmodified source for the ground receiver and for driver fallbacks.
function M.adaptiveSource722(source)
    local marker='vec4 effect(vec4 color,Image unused,vec2 uv,vec2 sc) {'
    local pos=assert(source:find(marker,1,true),'missing storm shader entry')
    local added=resolve..'\n'..marker..[[
    vec4 resolved;
    if(resolveInterior549(rayUV,resolved)) return resolved*color;
]]
    return source:sub(1,pos-1)..added..source:sub(pos+#marker)
end

function M.register722(shader)
    variants[shader]=shader
end

local function variant(native,compileView)
    if variants[native] then return variants[native] end
    if failures[native] then return nil,failures[native] end
    local ok,result=pcall(function()
        local source=assert(sources[native],'unregistered storm source')
        local create=compileView or graphics.newShader
        return create(M.adaptiveSource722(source))
    end)
    if not ok then failures[native]=tostring(result);return nil,failures[native] end
    variants[native]=result
    return result
end

-- Reuse the native pipeline at both resolutions. A different attachment
-- format, missing depth or a one-texel dummy sampler can each specialize
-- the fragment program again when the player switches to high detail.
local function prepare(w,h,canvas,depth)
    local color=canvas.getFormat and canvas:getFormat()
    local fmt=(color=='rgba8' or color=='rgba16f') and color or 'rgba16f'
    local zfmt=depth:getFormat()
    if width==w and height==h and colorFormat==fmt and depthFormat==zfmt then
        if layer then return end
        if resourceFailure then error(resourceFailure,0) end
    end
    if layerTarget then layerTarget.depthstencil:release();layerTarget=nil end
    if layer then layer:release();layer=nil end
    if neutral then neutral:release();neutral=nil end
    width,height,colorFormat,depthFormat=w,h,fmt,zfmt
    -- A shared 40% layer keeps the attachment and sampler stable through
    -- a preset change. High and Max retrace contrast, horizon and edges.
    local lw,lh=math.ceil(w*.4),math.ceil(h*.4)
    local ok,result=pcall(function()
        neutral=graphics.newCanvas(3,3,{format=fmt,readable=true,dpiscale=1,msaa=0})
        neutral:setFilter('nearest','nearest')
        local target=graphics.newCanvas(lw,lh,{format=fmt,readable=true,dpiscale=1,msaa=0})
        target:setFilter('nearest','nearest')
        return target
    end)
    if not ok then resourceFailure=tostring(result);error(resourceFailure,0) end
    resourceFailure=nil;layer=result
    -- A cleared, disposable depth surface matches the scene's depth test.
    -- Never attach or clear native depth during the coarse pass. Without a
    -- matching format, the original color-only layer is still safe.
    local hasDepth,z=pcall(graphics.newCanvas,lw,lh,{format=zfmt,readable=false,dpiscale=1,msaa=0})
    if hasDepth and z then layerTarget={layer,depthstencil=z} end
end

function M.select(native,voxel,d,compileView)
    if math.max(d.rx,d.rz)<4200 then d.economy549='native-compact';return native end
    local dx,dz=voxel.eye[1]-d.x,voxel.eye[3]-d.z
    local u=(dx*d.vx+dz*d.vz)/d.rx
    local v=(-dx*d.vz+dz*d.vx)/d.rz
    if u*u+v*v>1 then d.economy549='native-distant';return native end
    local bound=graphics.getCanvas()
    -- The voxel renderers expose a permanent depth attachment through the
    -- current target. Temporary/default depth may be invalidated on a switch.
    if type(bound)~='table' or bound[2] then
        d.economy549='native-receiver';return native
    end
    local canvas=bound[1] or bound.color
    local depth=bound.depthstencil or bound.depth
    if type(canvas)=='table' then canvas=canvas[1] end
    if type(depth)=='table' then depth=depth[1] end
    if not (canvas and type(depth)=='userdata' and depth.getFormat and
            depth:getFormat():sub(1,5)=='depth' and canvas.getTextureType and
            canvas:getTextureType()=='2d') then
        d.economy549='native-receiver';return native
    end
    local w,h
    if canvas and canvas.getPixelDimensions then w,h=canvas:getPixelDimensions()
    elseif canvas then w,h=canvas:getDimensions()
    elseif graphics.getPixelDimensions then w,h=graphics.getPixelDimensions()
    else w,h=graphics.getDimensions() end
    -- Use the same storm program at every tier. A quality increase can
    -- reuse the exact first pass already drawn at lower resolution.
    local opt,failed=variant(native,compileView)
    if d.quality721=='potato' or d.quality721=='low' or d.quality721=='medium' then
        local ok,e=pcall(function()
            prepareHalf721()
            prepare(w,h,canvas,depth)
            layer:setFilter('linear','linear')
        end)
        if ok then
            d.economy549='half-volume'
            d.adaptive721=opt~=nil
            return opt or native
        end
        d.economy549='native-fallback';d.economyError=tostring(e)
        return native
    end
    if opt then
        local ok,e=pcall(prepare,w,h,canvas,depth)
        if ok then layer:setFilter('nearest','nearest');d.economy549='adaptive-interior';return opt end
        failed=e
    end
    d.economy549='native-fallback';d.economyError=tostring(failed)
    return native
end

function M.draw(shader,mesh,d)
    local half=d.economy549=='half-volume'
    if not half and d.economy549~='adaptive-interior' then graphics.draw(mesh);return end
    -- Restore the exact framebuffer, stencil/depth, scissor and color mask
    -- before compositing onto terrain. Do not read a bound render target.
    -- Pair only the preliminary lighting estimate. Each density sample,
    -- including the midpoint cutoff, survives. Restore the original value
    -- for full-resolution refinement even when the coarse target fails.
    local pair=not half and d.pairFraction687 and d.pairFraction687<1 and (d.flash or 0)<=.0001
    graphics.push('all')
    local ok,err=pcall(function()
        if pair then shader:send('pairFraction687',1) end
        if not half or d.adaptive721 then
            shader:send('resolve549',0)
            shader:send('interior549',neutral)
        end
        graphics.setCanvas(layerTarget or layer)
        graphics.setScissor();graphics.setStencilTest()
        graphics.setColorMask(true,true,true,true)
        if layerTarget then
            graphics.setDepthMode('lequal',false)
            graphics.clear(0,0,0,0,false,1)
        else
            graphics.setDepthMode()
            graphics.clear(0,0,0,0)
        end
        graphics.draw(mesh)
    end)
    graphics.pop()
    if pair then shader:send('pairFraction687',d.pairFraction687) end
    if half then
        if ok then
            graphics.push('all')
            ok,err=pcall(function()
                graphics.setBlendMode('alpha','premultiplied')
                composite721:send('storm721',layer)
                graphics.setShader(composite721)
                graphics.draw(mesh)
            end)
            graphics.pop()
        end
        if not ok then
            d.economy549='native-fallback';d.economyError=tostring(err)
            graphics.draw(mesh)
        end
        return
    end
    if ok then
        ok,err=pcall(function()
            shader:send('coarseSize549',{layer:getDimensions()})
            shader:send('interior549',layer)
            shader:send('resolve549',1)
        end)
    end
    if not ok then
        shader:send('resolve549',0)
        d.economy549='native-fallback';d.economyError=tostring(err)
    end
    graphics.draw(mesh)
end
return M
