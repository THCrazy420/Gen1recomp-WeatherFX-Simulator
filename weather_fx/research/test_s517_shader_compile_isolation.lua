-- S517 source-exact shader compilation split. CPU/original LuaJIT proof, not GPU approval.
local root=assert(os.getenv('WFX_TEST_STAGE'))
local mod=assert(loadfile(root..'/lib/ScShaderIsolationS517.lua'))()
-- Extract the actual shared shader from the current S517 implementation.
local f=assert(io.open(root..'/lib/voxel_atmos/CinematicAtmos.lua','rb'))
local file=f:read('*a');f:close()
local start='CinematicAtmos._residentStratiformVolumeShaderSource = CinematicAtmos._residentStratiformVolumeShaderSource or [['
local b=assert(file:find(start,1,true))+ #start
local e=assert(file:find(']]',b,true))
local s516=file:sub(b,e-1)
local s515=assert(mod.compileSource(s516,1))
assert(#s516-#s515==915)
local checks=0
local function ck(cond,reason) checks=checks+1;assert(cond,reason or 'failed') end
for i=1,50 do
 local off,why=mod.compileSource(s516,1)
 ck(off==s515, 'byte exact S515 GLSL')
 ck(why=='S515-GLSL-exact')
 local keep=mod.compileSource(s516,2)
 ck(keep==s516,'original S516 full shader')
 local def=mod.compileSource(s516,0)
 ck(def==s516,'original default source')
 local invalid,err=mod.compileSource(s516,3)
 ck(not invalid and err=='invalid-isolation-mode')
 local missing,why2=mod.compileSource(s515,1)
 ck(missing==nil and why2=='sampler-anchor-missing-or-ambiguous')
 local duplicate=mod.compileSource(s516..s516,1)
 ck(duplicate==nil,'multiple anchors refused')
 local partial=mod.compileSource((s516:gsub('        atlasUV=', '        atlasUV =',1)),1)
 ck(partial==nil,'modified atlas branch must fail closed')
end
ck(select(1,mod.compileSource(nil,1))==nil,'nil not accepted')
print('S517_SOURCE_COMPILE_ISOLATION_ASSERTIONS',checks,'PASS')
