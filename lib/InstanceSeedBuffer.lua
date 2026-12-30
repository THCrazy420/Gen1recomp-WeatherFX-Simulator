-- Weather FX: shared static per-instance ID buffers.
--
-- LÖVE 11 can expose per-instance Mesh attributes even on some drivers that do
-- not provide GLSL3/love_InstanceID.  Procedural weather renderers attach this
-- tiny immutable buffer and add `instanceBase` per draw chunk.  Nothing here is
-- updated per frame, so a 200k field does not imply a 200k upload.
local V=...
local B={}
local state={mesh=nil,capacity=8192,failed=false,reason=nil,builds=0}

local function supportedGraphics()
  local g=love and love.graphics
  if not(g and type(g.newMesh)=='function' and type(g.drawInstanced)=='function') then return false,'instancing api unavailable' end
  if type(g.getSupported)=='function' then
    local ok,s=pcall(g.getSupported)
    if ok and type(s)=='table' and s.instancing==false then return false,'instancing unsupported' end
  end
  return true
end

local function create(count)
  local rows={}
  for i=1,count do rows[i]={i-1} end
  local mok,m=pcall(love.graphics.newMesh,{{'InstanceSeed','float',1}},rows,nil,'static')
  if mok and m then state.builds=state.builds+1;return m end
end

function B.get()
  if state.failed then return nil,state.reason end
  if state.mesh then return state.mesh,state.capacity end
  local ok,reason=supportedGraphics(); if not ok then state.reason=reason; return nil,reason end
  state.mesh=create(state.capacity)
  if not state.mesh then state.failed=true;state.reason='instance seed mesh creation failed';return nil,state.reason end
  return state.mesh,state.capacity
end

function B.supported() local m=B.get(); return m~=nil end
function B.capacity() return state.capacity end

-- Many drivers run tiny four-vertex instances with poor lane occupancy.
-- Use the unused Z coordinate of the billboard to address a static page of
-- cards. Keep the original topology and winding within each card.
local PAGE=64
local function submit(m,page)
  local n=page[2]
  -- A probe or a tiny last batch should only submit its live cards.
  -- Larger batches mask the last partial page directly in the shader.
  local limit=math.min(n,PAGE)
  if m.setDrawRange and (page.limit or PAGE)~=limit then
    m:setDrawRange(1,limit*6)
    page.limit=limit
  end
  love.graphics.drawInstanced(m,math.ceil(n/PAGE))
end
-- Only our paged submit path can promise one hardware instance per 64
-- cards. Keep the 8192-card batch and all shader IDs unchanged. If a full
-- buffer already exists, let the caller reuse it instead of building two.
function B.pageSeeds(page)
  if not page or page.submit~=submit or page[1]~=PAGE or state.mesh or state.failed then return nil end
  if not state.pageMesh and supportedGraphics() then
    state.pageMesh=create(math.ceil(state.capacity/PAGE))
  end
  return state.pageMesh,state.capacity
end
local function cardMesh(corners,indices,size)
  local rows,map={},{}
  for i=0,size-1 do
    for j=1,4 do
      rows[4*i+j]={corners[j][1],corners[j][2],i}
    end
    for j=1,6 do map[6*i+j]=indices[j]+4*i end
  end
  local m=love.graphics.newMesh({{'VertexPosition','float',3}},rows,'triangles','static')
  if m and m.setVertexMap and pcall(m.setVertexMap,m,map) then return m end
  if m and m.release then pcall(m.release,m) end
end
function B.cardPage(corners,indices)
  local ok,m=pcall(cardMesh,corners,indices,PAGE)
  if ok and m then return m,{PAGE,0,submit=submit} end
  -- Legacy setup keeps one logical card per instance.
  return nil,{1,0}
end

function B.invalidate()
  if state.mesh and state.mesh.release then pcall(state.mesh.release,state.mesh) end
  if state.pageMesh and state.pageMesh.release then pcall(state.pageMesh.release,state.pageMesh) end
  state.pageMesh=nil;state.mesh=nil;state.failed=false;state.reason=nil
end
function B.stats() return {capacity=state.capacity,built=state.mesh~=nil or state.pageMesh~=nil,failed=state.failed,reason=state.reason,builds=state.builds} end
return B
