-- S527 PRIVATE source-stage loss math test. Runs on original Gen1Recomp LuaJIT.
-- This asserts the subtractive envelope and occupied-base operations cannot
-- increase the selected source share. Not a GLSL compile or visual approval.
local abs,max,min=math.abs,math.max,math.min
local checks=0
local function test(cond,why)
  checks=checks+1;assert(cond,why or ('assertion '..checks))
end
local seed=527
local function rand()
  seed=(1103515245*seed+12345)%2147483648
  return seed/2147483648
end
for i=1,40000 do
  local background=rand()
  local source=rand()
  local env=rand()
  local base=rand()
  local before=max(background,source)-background
  local withEnv=max(background,source)*env
  local withoutEnv=background*env
  local afterEnv=max(0,withEnv-withoutEnv)
  local afterBase=max(0,withEnv*base-withoutEnv*base)
  test(before>=0 and before<=1)
  test(afterEnv>=0 and afterEnv<=before+1e-12)
  test(afterBase>=0 and afterBase<=afterEnv+1e-12)
  test(abs(afterEnv-before*env)<1e-12)
  test(abs(afterBase-afterEnv*base)<1e-12)
  local stages={before,afterEnv,afterBase}
  for _,s in ipairs(stages) do
    test(s>=0 and s<=1)
  end
end
print('S527_SOURCE_PASS',checks,'stage-loss assertions; source-only; art/no-native not approved')
return checks
