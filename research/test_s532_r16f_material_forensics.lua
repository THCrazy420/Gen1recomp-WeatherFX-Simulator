-- S532 source-only forensic: sample EXACT R16F makeSlice bytes, then decode
-- packed values before inferring ANY scene optical transfer. This cannot prove
-- GPU fetch, shader Beer tau, silhouette, sky-gap closure or native beauty.
local root=assert(os.getenv('WFX_S531_SOURCE_ROOT'))
local grammar=assert(loadfile(root..'/lib/CloudFormationSystem413.lua'))({})
local a419=assert(loadfile(root..'/lib/CloudAnatomy419.lua'))({})
local a531=assert(loadfile(root..'/lib/CloudAnatomy531.lua'))({})
local d={CloudFormationSystem413=grammar,CloudAnatomy419=a419,CloudAnatomy531=a531}
local G=assert(loadfile(root..'/lib/CloudVolumeGenerator414.lua'))({require=function(k)return assert(d[k]) end})
local families={'cirrus','cirrocumulus','cirrostratus','altocumulus',
 'altostratus','cumulus','stratocumulus','stratus','nimbostratus','cumulonimbus'}
local W,H,D=24,20,24
local function half(lo,hi)
 local bits=lo+256*hi
 local sign=bits>=32768 and -1 or 1
 local exponent=math.floor(bits/1024)%32
 local mantissa=bits%1024
 if exponent==0 then return sign*(mantissa/1024)*2^-14 end
 if exponent==31 then error('R16F value not finite') end
 return sign*(1+mantissa/1024)*2^(exponent-15)
end
local count=0
local function chk(x,msg)assert(x,msg);count=count+1 end
local out=assert(io.open(root..'/research/S532_R16F_DIAGNOSTIC_GENERATED.csv','w'))
out:write('family,sourceRevision,agePhase,voxels,meanR16F,peakR16F,occupiedGt0035,occupiedGt01,horizontalColumnsMassGt010,emptyColumns,meanColumnMass,peakColumnMass,meanAfterErosion003,opacityProxyNoWorldUnits\n')
for _,family in ipairs(families) do
 local key='S532:material-forensic:original-world:'..family
 local env={humidity=.74,shear=.41,convection=.68}
 for _,rev in ipairs({'S531_3D','S529_legacy'}) do
  G._S531AllGenusSourceAnatomyTrial=(rev=='S531_3D')
  local r=assert(G.recipe(key,family,env))
  local result={}
  for age=0,1 do
   local sum,top,g35,g10,eroded=0,0,0,0,0
   local columns={}
   for z=1,W*H do columns[z]=0 end
   for layer=1,D do
    local raw=G.makeSlice(r,layer,age,W,H,D)
    chk(#raw==W*H*2,'actual R16F makeSlice byte count')
    for z=1,W*H do
     local i=2*z-1
     local v=half(raw:byte(i),raw:byte(i+1))
     chk(v>=0 and v<=1.001 and v==v,'R16F invalid density')
     sum=sum+v;top=math.max(top,v)
     if v>.035 then g35=g35+1 end
     if v>.10 then g10=g10+1 end
     local surviving=math.max(0,v-.03)
     eroded=eroded+surviving
     columns[z]=columns[z]+v
    end
   end
   local occupiedColumns,emptyColumns,totalColumnMass,highest=0,0,0,0
   for _,mass in ipairs(columns) do
    totalColumnMass=totalColumnMass+mass
    highest=math.max(highest,mass)
    if mass>.10 then occupiedColumns=occupiedColumns+1 end
    if mass<=.005 then emptyColumns=emptyColumns+1 end
   end
   result[age+1]={mean=sum/(W*H*D),peak=top,occ35=g35/(W*H*D),
     occ10=g10/(W*H*D),col=occupiedColumns/(W*H),empty=emptyColumns/(W*H),
     colmass=totalColumnMass/(W*H),peakcol=highest,post=eroded/(W*H*D)}
   local q=result[age+1]
   -- "opacityProxy" deliberately assumes sigma=1 in source normalized UVY
   -- rather than the real world-space shader Beer integration. DIAGNOSTIC ONLY.
   local tau=q.post*2*.9
   out:write(string.format('%s,%s,%d,%d,%.8f,%.8f,%.8f,%.8f,%.8f,%.8f,%.8f,%.8f,%.8f,%.8f\n',
     family,rev,age,W*H*D,q.mean,q.peak,q.occ35,q.occ10,q.col,q.empty,q.colmass,q.peakcol,q.post,1-math.exp(-tau)))
  end
  print('S532_R16F_SOURCE_ONLY',family,rev,'meanA',string.format('%.5f',result[1].mean),
    'meanB',string.format('%.5f',result[2].mean),'columnsA',string.format('%.3f',result[1].col),
    'emptyA',string.format('%.3f',result[1].empty))
 end
end
out:close()
print('WFX_S532_R16F_SOURCE_ONLY_MATERIAL_PASS','assertions',count,'realR16Fbytes',
  W*H*D*2*10*2*2,'nativePixelProof',false)
