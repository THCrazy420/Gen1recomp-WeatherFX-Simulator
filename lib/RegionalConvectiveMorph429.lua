local V=...
-- S429 PRIVATE, opt-in only. Resize ONLY correctly owned S425 regional daughter
-- cells and their real world proxy, without changing the original VDB, maps,
-- weather clocks, cameras or any other cloud family.
local M={}
local function finite(x) return type(x)=='number' and x==x and x>-math.huge and x<math.huge end
local function clamp(x,lo,hi) return math.max(lo,math.min(hi,x)) end
local function basic(f)
  if not(type(f)=='table' and f.worldOwned==true and
    type(f.sourceKey)=='string' and #f.sourceKey>0 and
    type(f.ownerKey)=='string' and #f.ownerKey>0 and
    type(f.band)=='table' and #f.band==4 and
    type(f.cell0)=='table' and type(f.cell1)=='table' and type(f.cell2)=='table') then return false end
  for k=0,2 do
    local c=f['cell'..k]
    if #c~=4 then return false end
    for i=1,4 do if not finite(c[i]) then return false end end
    if c[3]<280 or c[3]>990 or c[4]<=0 or c[4]>1 then return false end
  end
  for j=1,4 do if not finite(f.band[j]) then return false end end
  return f.band[2]>f.band[1]+80 and f.band[4]>.01 and f.band[4]<=1
end
function M.build(field,front,f425)
  if not(basic(f425) and type(field)=='table' and field.worldOwned==true and
    field.sourceKey==f425.sourceKey and field.ownerKey==f425.ownerKey and
    type(front)=='table' and front.front==true and front.mode==2 and
    front.key==f425.ownerKey and not front._detachedWispOnly and
    finite(field.low) and finite(field.high) and
    field.high>field.low+50 and finite(field.coverage) and field.coverage>=.5) then return nil end
  local rad=math.max(f425.cell0[3],f425.cell1[3],f425.cell2[3])
  -- Raise the top above the mature Ns deck by ~2 cell diameters, not a flat
  -- painted canopy. The root, XZ loci, per-cell source phase and opacity
  -- remain those of the immutable S425 world-owned regional storm.
  local top=math.max(f425.band[2]+350,field.high+clamp(rad*2.10,1000,2080))
  if not finite(top) or top>field.low+4000 then return nil end
  local band={f425.band[1],top,f425.band[3],f425.band[4]}
  return {worldOwned=true,sourceKey=f425.sourceKey,ownerKey=f425.ownerKey,
    cell0=f425.cell0,cell1=f425.cell1,cell2=f425.cell2,band=band}
end
function M.qualified(f429,f425,front,owner,vdbReady,sourceQualified)
  if not(basic(f429) and basic(f425) and type(front)=='table' and
    front.front==true and front.mode==2 and front.key==f429.ownerKey and
    not front._detachedWispOnly and f429.worldOwned and f425.worldOwned and
    f429.sourceKey==f425.sourceKey and f429.ownerKey==f425.ownerKey and
    owner and owner.field==8 and vdbReady==true and sourceQualified==true and
    f429.band[1]==f425.band[1] and f429.band[2]>=f425.band[2]+250 and
    f429.band[3]==f425.band[3] and f429.band[4]==f425.band[4]) then return false end
  for k=0,2 do
    local a,b=f429['cell'..k],f425['cell'..k]
    for i=1,4 do if a[i]~=b[i] then return false end end
  end
  return true
end
-- Conservative per-cell bounds validated independently against the shader:
-- cell radius times 4.35 in each world horizontal axis, and a band vertical
-- rooted at the S425 storm source. No camera-dependent coordinate systems.
function M.bounds(f)
  if not basic(f) then return nil end
  local out={}
  for k=0,2 do
    local c=f['cell'..k]
    out[k+1]={c[1]-4.35*c[3],c[1]+4.35*c[3],
      f.band[1],f.band[2],c[2]-4.35*c[3],c[2]+4.35*c[3]}
  end
  return out
end
return M
