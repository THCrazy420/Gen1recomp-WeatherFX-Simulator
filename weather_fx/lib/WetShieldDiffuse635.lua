-- S635: approximate diffuse transport, not a full-field scattering solve.
-- Beer extinction still governs the view ray and sharp incident image.
-- Conservative reciprocal two-stream-inspired transmission of diffuse
-- flux; the HG mixture has mean cosine 0.72*0.38. No light is emitted.
local M={g=.72*.38,k=.5}
local function once(s,a,b)
 local i,j=s:find(a,1,true)
 if not i or s:find(a,j+1,true) then return nil end
 return s:sub(1,i-1)..b..s:sub(j+1)
end
function M.compile(s,mode)
 if type(s)~='string' or (mode~=33 and mode~=34) then return nil end
 if not s:find('s632SunRGB',1,true) or not s:find('float sigma598=.16*max(0.0,volumeOpacity);',1,true) then return nil end
 s=once(s,'float trans632=exp(-min(80.0,sigma598*column632));',[[float tau635=max(0.0,sigma598*column632);
            float trans632=exp(-min(80.0,tau635));
            float total635=max(trans632,1.0/(1.0+0.5*(1.0-.72*.38)*tau635));
            float diffuse635=max(0.0,total635-trans632);]])
 if not s then return nil end
 s=once(s,'if(sky632){skyT598=trans632;lightC598+=rgb632*(trans632+.18*(1.0-trans632));}',
          'if(sky632){skyT598=trans632;lightC598+=rgb632*total635;}')
 if not s then return nil end
 return once(s,'lightC598+=rgb632*trans632*(.28+.72*hg632);',
          'lightC598+=rgb632*(trans632*(.28+.72*hg632)+diffuse635);')
end
return M
