-- Weather FX S489 PRIVATE / read-only director-to-cloud-population provenance.
-- This module NEVER authors a cloud, changes weather, or claims framebuffer pixels.
-- It describes the existing world-owned descriptor population for research QA.
local M={}
local min,max,floor=math.min,math.max,math.floor
local GENUS={cirrus=true,cirrocumulus=true,cirrostratus=true,
  altocumulus=true,altostratus=true,nimbostratus=true,
  stratocumulus=true,stratus=true,cumulus=true,cumulonimbus=true}
local STORM={nimbostratus=true,cumulonimbus=true}
local function numeric(v)
  v=tonumber(v)
  if v==nil or v~=v or v==math.huge or v==-math.huge then return nil end
  return v
end
local function optionalBounded(v,a,b)
  v=numeric(v)
  if v==nil then return nil end
  return max(a,min(b,v))
end
local function bounded(v,a,b,default)
  v=numeric(v)
  if not v then return default or a end
  return max(a,min(b,v))
end
local function str(v,default)
  if v==nil then return default or 'unknown' end
  return tostring(v)
end
local function dims(c)
  return numeric(c.spanX),numeric(c.spanY),numeric(c.spanZ)
end
local function metricNew()
  return {min=nil,max=nil,sum=0,n=0}
end
local function metricPut(m,v)
  v=numeric(v)
  if not v then return end
  m.n=m.n+1;m.sum=m.sum+v
  m.min=m.min and min(m.min,v) or v
  m.max=m.max and max(m.max,v) or v
end
local function metricFinish(m)
  return {min=m.min,max=m.max,mean=m.n>0 and m.sum/m.n or nil,n=m.n}
end
local function formatOwner(c,front)
  local ix,iz=numeric(c.ix),numeric(c.iz)
  local generation=str(c.genomeFormationSeed or c.cloudSeed or 1,'1')
  if front then
    local key=c._frontVolumeOwnerKey
    if key==nil then key=c._frontOwnerKey or c._stormOwnerKey end
    return 'front:'..str(key,'not-attributed')..':'..str(c._frontCompositeLayer or c._frontDeckRole or c.layerName,'body')
       ..':'..str(ix,'x')..':'..str(iz,'z')..':'..generation
  end
  return 'ambient:'..generation..':'..str(ix,'x')..':'..str(iz,'z')
end

-- The input is the existing renderer's completed descriptor list, not camera pixels.
-- The arch/director/weather snapshots are read but never mutated. Reports contain
-- only bounded copied scalar summaries; no pointer to live cloud/region objects.
function M.capture(arch,director,weather,clouds,cohortWorldReceipt)
  arch=type(arch)=='table' and arch or {}
  director=type(director)=='table' and director or {}
  weather=type(weather)=='table' and weather or {}
  clouds=type(clouds)=='table' and clouds or {}
  local ambientCoverage=optionalBounded(arch.ambientCoverage,0,1)
  local natural=str(arch._naturalAmbientFamily or arch.ambientFamily or arch.primary,'unknown')
  local chosen=str(arch.ambientFamily or arch.primary,'unknown')
  local forced=(natural~='unknown' and chosen~='unknown' and chosen~=natural)
  local frontAmbient=(weather._frontAmbient==true)
  local regime=frontAmbient and (forced and 'manual-family-preview' or 'slow-world-ambient-regime')
     or 'non-fronts-preset-or-manual-weather'
  local report={schema='weather-fx-s489-cloud-intent-v1',
    evidence='DESCRIPTOR_CANDIDATES_ONLY_NOT_VISIBLE_FRAMEBUFFER_PIXELS',
    intent={authority=regime,plannedFamily=chosen,naturalFamily=natural,
      forcedPreview=forced,coverage=ambientCoverage,
      targetCoverage=optionalBounded(arch.ambientTarget,0,1),
      profileCoverage=bounded(weather.coverage,0,1,0),
      regimeSerial=numeric(arch.ambientSerial),age=numeric(arch.ambientAge),
      regimeDuration=numeric(arch.ambientDuration),
      transition=arch.ambientFamilyTransition==true,
      weatherDirectorSource=str(director.source,'unknown'),
      weatherDirectorLocalPrecip=bounded(director.localPrecip,0,1,0),
      weatherDirectorSpatialCloud=bounded(director.spatialCloud,0,1,0),
      frontsWorldActive=director.active==true},
    candidates={total=0,ambient=0,storm=0,byFamily={},bySubtype={},
      byIntent={},distinctWorldIdentity=0,distinctGeometry=0,
      width=nil,height=nil,depth=nil,opacity=nil,samples={}},
    warnings={},notes={
      'Descriptors reflect the world-streaming/search budget and are not all necessarily visible in the camera.',
      'Only A/B/A native framebuffers can establish whether original density actually appeared as pixels.',
      'Ns/Cb must be attributed to persistent physical-front owners; ambient layers must not borrow storm authority.'}}
  -- S491 read-only: do NOT call descriptor presence cloud-pixel proof. These
  -- totals track an actual world-lattice admission audit while retaining the
  -- same Director intent and storm/ambient ownership in the report.
  if type(cohortWorldReceipt)=='table' and cohortWorldReceipt.schema=='wfx-s491-independent-world-cohort-v1' then
    local roleCounts={}
    for _,role in ipairs({'low','mid','high'}) do
      roleCounts[role]=math.max(0,tonumber(cohortWorldReceipt.emittedByRole and cohortWorldReceipt.emittedByRole[role]) or 0)
    end
    report.cohortWorld={evidence='WORLD_LATTICE_TO_DESCRIPTOR_ONLY_NOT_VISIBLE_PIXELS',
      active=cohortWorldReceipt.active==true,
      plannedLayers=math.max(0,tonumber(cohortWorldReceipt.plannedLayers) or 0),
      worldCellsChecked=math.max(0,tonumber(cohortWorldReceipt.worldCellsChecked) or 0),
      latentDonors=math.max(0,tonumber(cohortWorldReceipt.latentDonors) or 0),
      primarySources=math.max(0,tonumber(cohortWorldReceipt.primarySources) or 0),
      emittedFromLatent=math.max(0,tonumber(cohortWorldReceipt.emittedFromLatent) or 0),
      emittedFromPrimary=math.max(0,tonumber(cohortWorldReceipt.emittedFromPrimary) or 0),
      emittedByRole=roleCounts}
  end
  local counts=report.candidates
  local sizeX,sizeY,sizeZ,alpha=metricNew(),metricNew(),metricNew(),metricNew()
  local owners,geometries={},{}
  local unownedFront,unexpectedAmbientStorm,unknownGenus=0,0,0
  -- S490: read the authoritatively planned ambient cohorts without assuming
  -- a candidate list equals a whole visible sky. Do not allocate cloud assets.
  local s490Plan=type(arch._s490Plan)=='table' and arch._s490Plan or nil
  if s490Plan and (tonumber(arch._s490PlanCount) or 0)>0 then
    report.cohorts={evidence='DIRECTOR_PLAN_VS_DESCRIPTOR_ONLY_NOT_PIXEL_PROOF',
      regimeSerial=arch.ambientSerial,planned=s490Plan.count or 0,
      activeDecks=tonumber(arch.layerCount) or 1,layers={},descriptorByRole={}}
    for _,q in ipairs(s490Plan.layers or {}) do
      local rt=arch._s490Actual and arch._s490Actual[q.role] or nil
      report.cohorts.layers[#report.cohorts.layers+1]={role=q.role,
        family=q.family,partialCoverage=q.partialCoverage,
        runtimeCoverage=rt and (tonumber(rt.coverage) or 0) or 0,
        worldOwned=true,stormOwned=false}
    end
  end
  local rowSample={}
  for i=1,#clouds do
    local c=clouds[i]
    if type(c)=='table' then
      local front=(c._frontVolumeOwnerKey~=nil or c._frontCloud==true or c._frontSystemFamily~=nil)
      local genus=str(c.family or c.cloudType or c.layerName,'unknown')
      if genus=='scud' then genus='stratus' end -- Scud is a layer role, not a genus.
      local subtype=str(c.subtype,'unknown')
      local x,y,z=dims(c)
      local a=bounded(c.fadeAlpha,0,1,0)
      local identity=formatOwner(c,front)
      counts.total=counts.total+1
      counts[front and 'storm' or 'ambient']=counts[front and 'storm' or 'ambient']+1
      local reason=front and 'physical-storm-footprint' or regime
      if report.cohorts and c._s490CohortRole then
        local role=tostring(c._s490CohortRole)
        report.cohorts.descriptorByRole[role]=(report.cohorts.descriptorByRole[role] or 0)+1
      end
      counts.byFamily[genus]=(counts.byFamily[genus] or 0)+1
      counts.bySubtype[subtype]=(counts.bySubtype[subtype] or 0)+1
      counts.byIntent[reason]=(counts.byIntent[reason] or 0)+1
      metricPut(sizeX,x);metricPut(sizeY,y);metricPut(sizeZ,z);metricPut(alpha,a)
      owners[identity]=true
      if x and y and z then
        local geo=genus..':'..floor(x*10+.5)..':'..floor(y*10+.5)..':'..floor(z*10+.5)
        geometries[geo]=true
      end
      if front and c._frontVolumeOwnerKey==nil then unownedFront=unownedFront+1 end
      if not front and STORM[genus] and frontAmbient then unexpectedAmbientStorm=unexpectedAmbientStorm+1 end
      if not GENUS[genus] then unknownGenus=unknownGenus+1 end
      do
        rowSample[#rowSample+1]={owner=identity,intent=reason,family=genus,subtype=subtype,
          width=x,height=y,depth=z,opacity=a,worldX=numeric(c.cx),worldY=numeric(c.cy),worldZ=numeric(c.cz)}
      end
    end
  end
  table.sort(rowSample,function(a,b) return a.owner<b.owner end)
  for i=#rowSample,21,-1 do rowSample[i]=nil end
  counts.samples=rowSample
  for _ in pairs(owners) do counts.distinctWorldIdentity=counts.distinctWorldIdentity+1 end
  for _ in pairs(geometries) do counts.distinctGeometry=counts.distinctGeometry+1 end
  counts.width=metricFinish(sizeX);counts.height=metricFinish(sizeY)
  counts.depth=metricFinish(sizeZ);counts.opacity=metricFinish(alpha)
  if unexpectedAmbientStorm>0 then
    report.warnings[#report.warnings+1]='AMBIENT_STORM_GENUS:'..unexpectedAmbientStorm
  end
  if unownedFront>0 then
    report.warnings[#report.warnings+1]='STORM_DESCRIPTOR_WITHOUT_OWNER_KEY:'..unownedFront
  end
  if unknownGenus>0 then
    report.warnings[#report.warnings+1]='UNKNOWN_CLOUD_GENUS:'..unknownGenus
  end
  if frontAmbient and ambientCoverage~=nil and ambientCoverage<.001 and counts.ambient>0 and
     not report.intent.transition then
    report.warnings[#report.warnings+1]='AMBIENT_DESCRIPTORS_DURING_ZERO_COVERAGE'
  end
  return report
end
return M
