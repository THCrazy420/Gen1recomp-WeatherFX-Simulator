-- S483 PRIVATE / SOURCE-ONLY. Read-only certificate for the ORIGINAL S414
-- generated R16F density. No new clouds, GPU textures, pixels, shaders, weather
-- managers, or sampling: this observes the density already being packed.
-- A shader uniform ACK or draw-submitted status is NOT native-pixel proof.
local M={}
local min,max,floor=math.min,math.max,math.floor
local function finite(x)
  return type(x)=='number' and x==x and x> -1e12 and x<1e12
end
function M.newObserver(width,height,depth)
  assert(width>=1 and height>=1 and depth>=1)
  return {width=width,height=height,depth=depth,threshold=0.035,
    xMin=width+1,xMax=0,yMin=depth+1,yMax=0,zMin=height+1,zMax=0,
    occupied=0,edgeCells=0,columns={},heights={},columnCount=0,heightCount=0,
    sampleCount=0,faceContact={xMin=0,xMax=0,yMin=0,yMax=0,zMin=0,zMax=0},
    packed={cells=0,xMin=width+1,xMax=0,yMin=depth+1,yMax=0,
      zMin=height+1,zMax=0}}
end
-- Generator axes are X=horizontal texture U; Z=horizontal texture V;
-- Y=24-layer texture W. Shader uses Texel(tex,vec3(uv.x,uv.z,uv.y)).
function M.observe(o,x,y,z,density,packedIndex)
  if type(o)~='table' or not finite(density) then return false end
  o.sampleCount=o.sampleCount+1
  -- S484: canonical R16F payload uses floor(clamp(rho,0,1)*1024+.5).
  -- A source sample with packedIndex>0 is optically real even if <0.035.
  -- Only these true packed samples can seed a conservative ray bound.
  local q=packedIndex
  if type(q)~='number' then q=floor(max(0,min(1,density))*1024+.5) end
  if q>0 then
    local p=o.packed
    p.cells=p.cells+1
    p.xMin=min(p.xMin,x);p.xMax=max(p.xMax,x)
    p.yMin=min(p.yMin,y);p.yMax=max(p.yMax,y)
    p.zMin=min(p.zMin,z);p.zMax=max(p.zMax,z)
  end
  if density<=o.threshold then return true end
  o.occupied=o.occupied+1
  o.xMin=min(o.xMin,x);o.xMax=max(o.xMax,x)
  o.yMin=min(o.yMin,y);o.yMax=max(o.yMax,y)
  o.zMin=min(o.zMin,z);o.zMax=max(o.zMax,z)
  if x<=2 or x>=o.width-1 or z<=2 or z>=o.height-1 or
      y<=2 or y>=o.depth-1 then o.edgeCells=o.edgeCells+1 end
  -- True one-voxel face contact is a potential source clipping warning,
  -- not proof that a visible rectangle appears in a native game frame.
  local f=o.faceContact
  if x==1 then f.xMin=f.xMin+1 end
  if x==o.width then f.xMax=f.xMax+1 end
  if y==1 then f.yMin=f.yMin+1 end
  if y==o.depth then f.yMax=f.yMax+1 end
  if z==1 then f.zMin=f.zMin+1 end
  if z==o.height then f.zMax=f.zMax+1 end
  local key=(z-1)*o.width+x
  if not o.columns[key] then o.columns[key]=true;o.columnCount=o.columnCount+1 end
  if not o.heights[y] then o.heights[y]=true;o.heightCount=o.heightCount+1 end
  return true
end
local function perAge(o,source,center,extent)
  if type(o)~='table' or o.sampleCount~=o.width*o.height*o.depth or
      type(source)~='table' or source.samples~=o.sampleCount or
      source.occupied~=o.occupied then return nil,'incomplete-source-evidence' end
  local row={actualSampleCells=o.sampleCount,occupiedCells=o.occupied,
    occupiedFraction=o.occupied/o.sampleCount,
    occupiedHorizontalColumns=o.columnCount,
    horizontalColumnsFraction=o.columnCount/(o.width*o.height),
    occupiedVerticalLayers=o.heightCount,
    verticalLayerFraction=o.heightCount/o.depth,
    nearGridBoundaryCells=o.edgeCells,
    sourceFaceContact={xMin=o.faceContact.xMin,xMax=o.faceContact.xMax,
      yMin=o.faceContact.yMin,yMax=o.faceContact.yMax,
      zMin=o.faceContact.zMin,zMax=o.faceContact.zMax},
    meanDensity=source.mass/o.sampleCount,peakDensity=source.peak,
    sourceIsEmpty=o.occupied==0,nativePixelProof=false}
  row.touchesSamplingFace=(o.faceContact.xMin+o.faceContact.xMax+
    o.faceContact.yMin+o.faceContact.yMax+
    o.faceContact.zMin+o.faceContact.zMax)>0
  -- Source voxel-centre bounds with ONE neighbouring centre of padding:
  -- 3D trilinear filtering cannot create non-zero values beyond this band
  -- when surrounding packed R16F texels are zero. Both age fields will be
  -- unioned before a single original-owner ray is ever shortened.
  local p=o.packed
  row.packedNonzeroCells=p.cells
  if p.cells>0 then
    row.packedBoundsUVW={
      min={max(0,(p.xMin-1.5)/o.width),max(0,(p.yMin-1.5)/o.depth),max(0,(p.zMin-1.5)/o.height)},
      max={min(1,(p.xMax+.5)/o.width),min(1,(p.yMax+.5)/o.depth),min(1,(p.zMax+.5)/o.height)}}
    row.packedWorldBounds={min={},max={}}
    for i=1,3 do
      row.packedWorldBounds.min[i]=center[i]+(2*row.packedBoundsUVW.min[i]-1)*extent[i]
      row.packedWorldBounds.max[i]=center[i]+(2*row.packedBoundsUVW.max[i]-1)*extent[i]
    end
  end
  if o.occupied>0 then
    -- Include one whole voxel spacing on EITHER side of the occupied
    -- cell centre: linear filtering can produce nonzero density between
    -- an occupied texel centre and the NEXT empty texel centre.
    -- Clip to the original physical UVW cube; this is a report, not a new
    -- mesh, texture lookup, cloud bound or camera movement.
    row.boundsUVW={
      min={max(0,(o.xMin-1.5)/o.width),max(0,(o.yMin-1.5)/o.depth),max(0,(o.zMin-1.5)/o.height)},
      max={min(1,(o.xMax+.5)/o.width),min(1,(o.yMax+.5)/o.depth),min(1,(o.zMax+.5)/o.height)}}
    row.worldBounds={min={},max={}}
    for i=1,3 do
      local u0,u1=row.boundsUVW.min[i],row.boundsUVW.max[i]
      row.worldBounds.min[i]=center[i]+(2*u0-1)*extent[i]
      row.worldBounds.max[i]=center[i]+(2*u1-1)*extent[i]
    end
    row.allMaterialInsideWorldBox=true
    for i=1,3 do
      if row.worldBounds.min[i]<center[i]-extent[i]-1e-6 or
          row.worldBounds.max[i]>center[i]+extent[i]+1e-6 then
        row.allMaterialInsideWorldBox=false
      end
    end
  end
  return row
end
function M.report(entry,center,extent)
  if type(entry)~='table' then return nil,'missing-source-entry' end
  if type(center)~='table' or type(extent)~='table' then return nil,'missing-world-transform' end
  for i=1,3 do
    if not finite(center[i]) or not finite(extent[i]) or extent[i]<=0 then
      return nil,'invalid-world-box'
    end
  end
  local both=entry._s446Material
  if type(both)~='table' or type(both[1])~='table' or type(both[2])~='table' or
      type(both[1]._s483)~='table' or type(both[2]._s483)~='table' then
    return nil,'source-envelope-observer-not-enabled'
  end
  local a,whyA=perAge(both[1]._s483,both[1],center,extent)
  if not a then return nil,'age-A-'..whyA end
  local b,whyB=perAge(both[2]._s483,both[2],center,extent)
  if not b then return nil,'age-B-'..whyB end
  local recipe=entry.recipe
  if not recipe or recipe.family~=entry.family or
      entry.owner==nil or entry.owner=='' then return nil,'source-identity-mismatch' end
  return {status='SOURCE_ONLY_AUDIT',sourceOwner=entry.owner,
    cachedSourceKey=entry.key,structuralRecipeKey=recipe.key,
    genus=entry.family,sourceAgePair={a,b},sourceCpuComplete=entry.phase>2,
    sourceGpuResident=entry.state=='ready' and entry.textureA~=nil and entry.textureB~=nil,
    eyeRayValidated=false,lightMarchValidated=false,nativePixelProof=false,
    onlySourceTextureSupport=true,lifecycleRemapNotIncluded=true,
    sourceAxes='world XYZ -> voxel texture XZY',
    registeredWorldCenter={center[1],center[2],center[3]},
    registeredWorldExtent={extent[1],extent[2],extent[3]}},nil
end
-- S484: conservative physical world-space bound for both actual resident
-- generated R16F age textures. Never guess from the >0.035 S483 threshold;
-- require *all* samples and both real textures. No cloud density is changed.
function M.conservativeRayBounds(entry,center,extent)
  local report,why=M.report(entry,center,extent)
  if not report then return nil,why end
  if not report.sourceCpuComplete or not report.sourceGpuResident then
    return nil,'not-both-ages-complete-and-resident'
  end
  local ages=report.sourceAgePair
  if not ages[1].packedWorldBounds or not ages[2].packedWorldBounds then
    return nil,'empty-or-missing-packed-r16f-support'
  end
  local out={min={},max={},sourceOwner=report.sourceOwner,genus=report.genus,
    ageAStoredNonzeroCells=ages[1].packedNonzeroCells,
    ageBStoredNonzeroCells=ages[2].packedNonzeroCells,
    sourceGpuResident=true,nativePixelProof=false}
  for i=1,3 do
    out.min[i]=min(ages[1].packedWorldBounds.min[i],ages[2].packedWorldBounds.min[i])
    out.max[i]=max(ages[1].packedWorldBounds.max[i],ages[2].packedWorldBounds.max[i])
    local fullMin,fullMax=center[i]-extent[i],center[i]+extent[i]
    if not finite(out.min[i]) or not finite(out.max[i]) or out.min[i]<fullMin-1e-6 or
        out.max[i]>fullMax+1e-6 or out.min[i]>=out.max[i] then
      return nil,'invalid-conservative-world-bound'
    end
  end
  return out,nil
end
return M
