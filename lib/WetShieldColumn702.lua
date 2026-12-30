-- S702. The two zenith rays of the ordinary S638 shield have the same
-- horizontal coordinate as the view sample. Compute its S698 boundary,
-- moisture and S604/636/637 profiles once, then evaluate at each height.
-- Directional taps still prepare their own column at the displaced point.
local M={}
function M.eligible(u)
  local c=u.frontConvective
  local core=u.frontS88Core and u.frontS88Core[1]
  return c and c[1]==0 and type(core)=='table' and core[4]==0 and
    u.frontFlankEnvelope and u.frontFlankEnvelope[1]==0 and
    (not u.frontNativeDetachedOnly or u.frontNativeDetachedOnly[1]==0)
end

-- Source is the exact reflected material after pruning, edge shaping,
-- depth composition and lighting specialization. Refuse an unknown layout.
function M.compile(s)
  local function anchor(a,from)
    local i,j=s:find(a,from or 1,true)
    if not i or s:find(a,j+1,true) then error('S702 layout '..a,0) end
    return i,j
  end
  anchor('const float volumeMode = 2.0;')
  anchor('const float frontVolume = 1.0;')
  anchor('const float frontS105Mode = 0.0;')
  anchor('float recess689=')
  anchor('float share637=')
  anchor('float sigma598=.16*max(0.0,volumeOpacity);')
  local start=anchor('float wxS243OriginalDensityAt(')
  local body=assert(s:find('vec3 q=(wp-volumeCenter)/max(volumeExtent,vec3(0.001));',start,true))
  local stop=anchor('float lowerSoft=',body)
  local medium=anchor('float meso=sheetMeso;',stop)
  local en=anchor('float baseDensity=plan*vertical*internal*familyDepth;',medium)
  local plane=anchor('float depth604=',en)
  local profile=anchor('float s599LayerY=h604',plane)
  local finish=anchor('baseDensity=plan*internal*familyDepth*s599Profile*jac604;',profile)
  local _,last=anchor('return densityAt(wp,towerMaterialDensity,s528IgnoredStages);',finish)
  local close=s:find('}',last,true)
  local horizontal=s:sub(body,stop-1)
  assert(horizontal:find('q698.x+q698.y',1,true))
  horizontal=horizontal:gsub('return 0%.;', 'return false;')
  local warp=s:sub(plane,profile-1):gsub('float y604=.-;',''):gsub('float h604=.-;','')
  local kernel=s:sub(profile,finish-1)
  local relief=assert(kernel:match('float relief636=([^;]+);'))
  local height=kernel:gsub('float relief636=.-;','')
  -- Neither vertical endpoint changes between the view and zenith
  -- samples. Store their common water budget and the crown recession
  -- instead, keeping this local column at thirteen scalar fields.
  local budget='float s599Budget=clamp((min(.30,top)-max(-.44,bot))/.74,0.0,1.0);'
  anchor('float drop714=0.;',body)
  anchor(budget,profile)
  local i,j=assert(height:find(budget,1,true))
  height=height:sub(1,i-1)..height:sub(j+1)
  s=table.concat({s:sub(1,start-1),[[
  struct WetColumn702 {
    float amplitude,budget,drop714,macroField,sheetMeso,sheetDetail,frontBreak,frontLobe;
    float a604,b604,broad604,mid604,relief636;
  };
  bool wetPlane702(vec3 wp,out WetColumn702 p) {
]],horizontal,[[
    if(plan<=0.0) return false;
]],s:sub(medium,en-1),warp,budget,[[
    p=WetColumn702(plan*internal*familyDepth,s599Budget,drop714,macroField,sheetMeso,
        sheetDetail,frontBreak,frontLobe,a604,b604,broad604,mid604,
        ]],relief,[[);
    return true;
  }
  float wetHeight702(WetColumn702 p,float y) {
    float span=max(8.0,frontLowTop-frontLowBase);
    float base=frontLowBase-span*.08;
    float h604=clamp((y-base)/max(1.0,frontLowTop+span*1.10-base),0.0,1.0);
    float s599Budget=p.budget,drop714=p.drop714;
    float macroField=p.macroField,sheetMeso=p.sheetMeso;
    float sheetDetail=p.sheetDetail,frontBreak=p.frontBreak,frontLobe=p.frontLobe;
    float a604=p.a604,b604=p.b604,broad604=p.broad604,mid604=p.mid604,relief636=p.relief636;
]],height,[[
    return clamp(p.amplitude*s599Profile*jac604,0.0,1.0);
  }
  float wetSample702(vec3 wp,out WetColumn702 p) {
    if(!wetPlane702(wp,p)) return 0.0;
    return wetHeight702(p,wp.y);
  }
  float densityAt(vec3 wp,out float tower) {
    tower=0.0;
    WetColumn702 p;
    return wetSample702(wp,p);
  }
  float densityAt(vec3 wp,out float tower,out vec3 stages) {
    stages=vec3(0.0);
    return densityAt(wp,tower);
  }
]],s:sub(close+1)})
  local function replace(a,b)
    local i,j=anchor(a)
    s=s:sub(1,i-1)..b..s:sub(j+1)
  end
  -- M.eligible has already checked these uniforms and the renderer
  -- uses a separate :col702 key. Fold the unused flank and convective
  -- paths out of every lighting tap, including their old edge noise.
  replace('uniform float frontFlankEnvelope;','const float frontFlankEnvelope=0.0;')
  replace('uniform float frontConvective;','const float frontConvective=0.0;')
  replace('bool s594Eligible=frontVolume>0.5 && nim>0.5 &&\n      frontConvective<=0.01 && frontS88Core.w<0.5;', 'const bool s594Eligible=true;')
  replace('float dA=densityAt(wpA,towerDA,s528StageA);',
    'WetColumn702 col702; float dA=wetSample702(wpA,col702);')
  -- A clipped boundary segment uses its own midpoint for both density
  -- and lighting. It must replace the column as well as the sample.
  replace('float shieldD=densityAt(shieldWp,shieldTowerD);',
    'float shieldD=wetSample702(shieldWp,col702);')
  replace('float rho632=max(0.0,densityAt(lp632,tmp632)-max(0.0,tmp632));',
    'float rho632=sky632 ? wetHeight702(col702,lp632.y) : densityAt(lp632,tmp632);')
  -- This owner has no convective volume. Avoid compiling its second
  -- point-sampling loop. Keep thin boundary samples and their alpha tests.
  s=s:gsub('frontS88Core%.w','0.0')
  return s
end
return M
