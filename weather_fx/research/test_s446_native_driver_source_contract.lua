-- S446 native drivers must preserve genuine executable Yellow/Crystal QA,
-- source/world/camera matching and reversible fallback, not fabricate PNGs.
local root=assert(os.getenv('WFX_S446_SOURCE'))
local tests=0
for _,game in ipairs({'yellow','crystal'}) do
 local f=assert(io.open(root..'/research/native_s446_'..game..'_real_material_fallback_ab.lua')):read('*a')
 for _,v in ipairs({
 'love.graphics.captureScreenshot(',"require('src.render.PaletteFX').setMode('redpp')",
 'weather=', 'Match.compare(reference,now)',
 'Cin._S446LowMaterialCardFallbackTrial=true',
 "Cin._S446LowMaterialCardFallbackTrial=false",
 "take('S446_GENERATED_NO_GUARD',false)",
 "take('S446_MEASURED_CARD_FALLBACK',true)",
 "take('S446_GENERATED_RESTORED',false)",
 'family.originalPrimaryQuads>0',
 'family.generatedDraws==0','WFX_S446_NATIVE_COMPLETE',
 "assert(data,'missing disposable save')",
 }) do assert(f:find(v,1,true),game..' missing genuine host QA step '..v) end
 assert(not f:find('fake%-pixel'),game..' fake pixel path')
 tests=tests+1
end
print('WFX_S446_TWO_GAME_NATIVE_DRIVER_CONTRACT_PASS',tests,'NO native game was launched')
