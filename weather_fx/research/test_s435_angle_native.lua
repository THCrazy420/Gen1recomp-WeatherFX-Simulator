local root=assert(os.getenv("WFX_S435_SOURCE"))
local Ang=assert(loadfile(root.."/lib/RegionalWorldAngle435.lua"))({})
local function eq(a,b) assert(a and math.abs(a-b)<.00001, tostring(a).." != "..tostring(b)) end
for _,q in ipairs({{0,1,0},{1,0,90},{0,-1,180},{-1,0,-90},{1,1,45},{-1,1,-45},{1,-1,135},{-1,-1,-135}}) do eq(math.deg(Ang.atan2(q[1],q[2])),q[3]) end
local E=assert(loadfile(root.."/lib/RegionalStormEdgeAudit433.lua"))({})
local S=assert(loadfile(root.."/lib/RegionalStormEdgeAudit434.lua"))({})
local f={x=0,z=0,rx=3000,rz=4000,low=300,high=600}
local m={band={350,2400,.5,.9},cell0={0,1200,500,.8},cell1={500,1400,650,.9},cell2={-500,-1000,600,.75}}
local sight=assert(S.observe(f,m,{0,13,-5000},E));assert(#sight==3)
assert(sight[1].pitchWorldDeg>0 and sight[1].pitchWorldDeg<50)
assert(sight[1].azimuthWorldDeg==0)
local plan=assert(E.plan(f,m,0,-1,13)); assert(#plan==6)
for _,p in ipairs(plan) do assert(p.pitchDeg>0 and p.pitchDeg<80) end
assert(Ang.atan2(0/0,1)==nil)
print("S435_NATIVE_ANGLE_CONTRACT_PASS")
