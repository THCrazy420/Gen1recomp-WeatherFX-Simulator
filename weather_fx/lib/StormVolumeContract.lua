-- S158 PRIVATE, AAA Gate A: source-registered storm descriptor.
-- Pure QA inspection of the existing StormCell render descriptor and actual
-- shader uniform axes; NOT a weather manager, source replacement or new renderer.
-- Does not generate clouds, adjust any physics, lighting, rain, or textures.
local M={}
local max,min,sqrt=math.max,math.min,math.sqrt
local function finite(x)
  return type(x)=='number' and x==x and x<1e12 and x>-1e12
end
local function val(v) local n=tonumber(v);return finite(n) and n or nil end
function M.fromShaderRegion(r,dims,owner,core,vertical,cellFrame)
  if type(r)~='table' or type(dims)~='table' or type(owner)~='table'
      or type(core)~='table' or type(vertical)~='table'
      or type(cellFrame)~='table' then return nil,'missing 3D StormCell material input' end
  if not (r.front and r.mode==2 and r.key and owner.field==8) then
    return nil,'outside qualified Field8 Director front gate'
  end
  local id,seed=tostring(r.key):match('^(%d+):(%d+)$')
  if not id or not seed or tonumber(id)~=tonumber(cellFrame.stableOwnerId)
      or tonumber(seed)~=tonumber(cellFrame.field8SourceId) then
    return nil,'owner identity mismatch'
  end
  local dx,dy,dz=val(dims[1]),val(dims[2]),val(dims[3])
  local cr,lowBase,lowTop,stormTop=val(core[3]),val(r.lowBase),val(r.lowTop),val(r.stormTop)
  local bottom,top=val(vertical[1]),val(vertical[2])
  if not (dx and dy and dz and cr and lowBase and lowTop and stormTop and bottom and top)
      or dx<=0 or dy<=0 or dz<=0 or cr<50 or lowTop<=lowBase or top<=bottom then
    return nil,'invalid original VDB dimensions or cloud height fields'
  end
  local pitch=1.80*max(90,cr)/max(dx,dz)
  local authoredHeight=dy*pitch
  local registeredHeight=top-bottom
  local lowSpan=max(8,lowTop-lowBase)
  local cloudRootY=bottom+0.24*max(64,registeredHeight)
  local rootRadiusY=min(0.43*max(64,registeredHeight),max(24,(cloudRootY-lowBase)/1.28))
  local shieldBase=lowBase-lowSpan*(.08+.08*(tonumber(r.convective) or 1))
  local shieldTop=lowTop+lowSpan*(1.10+.45*(tonumber(r.convective) or 1))
  local rainX=cellFrame.x+cellFrame.dirX*cellFrame.rx*.10+cellFrame.crossX*cellFrame.rz*.08
  local rainZ=cellFrame.z+cellFrame.dirZ*cellFrame.rx*.10+cellFrame.crossZ*cellFrame.rz*.08
  local rootX,rootZ=val(core[1]),val(core[2])
  if not (rootX and rootZ) then return nil,'invalid root coordinate' end
  local drift=sqrt((rainX-rootX)^2+(rainZ-rootZ)^2)
  local out={
    ownerKey=tostring(r.key),fieldId=owner.field,
    sourceDims={dx,dy,dz},sourceWorldPitch=pitch,
    sourceAspectRatio=dy/max(dx,dz),
    sourceOriginalHeightIfIsotropicPitch=authoredHeight,
    actualShaderY0=bottom,actualShaderY1=top,
    verticalRemapFactor=registeredHeight/max(1,authoredHeight),
    tracerY0=min(shieldBase,cloudRootY-1.34*rootRadiusY),
    tracerY1=max(shieldTop,cloudRootY+1.34*rootRadiusY),
    descriptorStormTop=stormTop,
    rootX=rootX,rootZ=rootZ,rainX=rainX,rainZ=rainZ,
    rootToRainDistance=drift,
    stage='S158 Gate A ONLY: source index / live physical height, not density or optical transport',
  }
  return out,nil
end
function M.formatEvidence(d,label)
  if type(d)~='table' then return nil end
  return ('WX_S158_SOURCE_CONTRACT stage=%s owner=%s field=%s dims=%.0fx%.0fx%.0f sourceAspect=%.5f sourcePitch=%.5f sourceNaturalY=%.3f shaderActualY=%.3f:%.3f remapFactor=%.3f tracerY=%.3f:%.3f stormTop=%.3f rootToRainXZ=%.3f'):format(
    tostring(label),tostring(d.ownerKey),tostring(d.fieldId),
    d.sourceDims[1],d.sourceDims[2],d.sourceDims[3],d.sourceAspectRatio,
    d.sourceWorldPitch,d.sourceOriginalHeightIfIsotropicPitch,
    d.actualShaderY0,d.actualShaderY1,d.verticalRemapFactor,
    d.tracerY0,d.tracerY1,d.descriptorStormTop,d.rootToRainDistance)
end
return M
