-- Independent S412 owner/opt-out truth table; source-only LuaJIT test.
-- Mirrors exact per-draw S412 resident retention rule, excluding unrelated
-- renderer state; full S404 source/light contract remains authoritative.
local function retain(source,resident,flag,enabled,mode)
 if not enabled then return false end
 if resident=='s405b' then return flag=='s407' end
 if resident~='s411' and resident~='s411b' then return false end
 return flag=='s411' and not (mode==2 and source and source~=resident)
end
for _,p in ipairs({'s411','s411b'}) do
 assert(retain(nil,p,'s411',true,0)) -- unrelated cirrus/CB draw: keep
 assert(retain(nil,p,'s411',true,4)) -- detached Cb: keep
 assert(retain(p,p,'s411',true,2))  -- same physical VDB: keep
 assert(not retain('s405b',p,'s411',true,2)) -- genuine physical rollback
 assert(not retain(p,p,'s411',false,2))  -- user opt-out
 assert(not retain(p,p,'s407',true,2)) -- wrong light branch
end
assert(retain(nil,'s405b','s407',true,0))
assert(not retain(nil,'s405b','s411',true,0))
print('S412 independent light-residency truth table PASS (14 assertions)')
