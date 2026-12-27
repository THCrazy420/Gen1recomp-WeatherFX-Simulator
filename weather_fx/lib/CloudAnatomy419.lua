local V=...
-- S419 PRIVATE OPT-IN. Real, cached, WORLD-OWNED source-space R16F density.
-- The existing CloudFormationSystem413 recipe is the only formation input.
-- There are NO billboards, external textures, camera-dependent seeds, 2D
-- silhouettes, new clocks or VDB changes to physical Ns/Cb storm owners.
local M={}
M.SUPPORTED={stratocumulus=true,cirrocumulus=true}
local sin,cos,abs,max,min,floor=math.sin,math.cos,math.abs,math.max,math.min,math.floor
local pi=math.pi
local function clamp(v,a,b) return max(a,min(b,v)) end
local function smooth(v) v=clamp(v,0,1);return v*v*(3-2*v) end
local function hash01(hash, i)
  local v=(hash+i*104729)%2147483647
  v=(v*48271+17389)%2147483647
  v=(v*69621+4093)%2147483647
  return v/2147483647
end
-- Immutable recipe-local 3D centres, not regularly repeated screen-space
-- particles. The cloud-bank coverage is clustered and interstitially empty.
function M.prepare(recipe)
  if type(recipe)~='table' or not M.SUPPORTED[recipe.family] then return nil end
  if recipe._s419Prepared then return recipe end
  if type(recipe.hash)~='number' or type(recipe.key)~='string' then return nil end
  local p=(hash01(recipe.hash,401)-.5)*2*pi
  recipe._s419Angle=p
  if recipe.family=='cirrocumulus' then
    local cells={}
    local nx,nz=5,4
    for j=0,nz-1 do for i=0,nx-1 do
      local k=j*nx+i+1
      local h=hash01(recipe.hash,501+k*17)
      local z=hash01(recipe.hash,527+k*19)
      local area=hash01(recipe.hash,541+k*23)
      local c={
        x=-.79+i*.38+(h-.5)*.115,
        z=-.73+j*.475+(z-.5)*.125,
        y=.17+(area-.5)*.23,
        rx=.145+.044*hash01(recipe.hash,607+k*31),
        rz=.157+.050*hash01(recipe.hash,641+k*37),
        ry=.105+.034*hash01(recipe.hash,677+k*41),
        -- Real missing cloudlet islands create irregular gaps between groups.
        active=(area>.17 or i==2),
        phase=2*pi*hash01(recipe.hash,703+k*43),
      }
      cells[k]=c
    end end
    recipe._s419Cells=cells
  end
  recipe._s419Prepared=true
  return recipe
end
-- Region-wide stratocumulus BANK: connected lower condensate, crooked
-- roll axes, unequal upper lobes and negative 3D sky corridors. No repeated
-- ellipsoid discs at fixed Y levels. Source/world bounds remain unchanged.
local function stratocumulus(r,x,y,z,phase)
  if y<-.67 or y>.53 or abs(x)>.97 or abs(z)>.97 then return 0 end
  local p=r._s419Angle
  local leanX=tonumber(r.leanX) or 0
  local leanZ=tonumber(r.leanZ) or 0
  -- Coherent UV warp over XYZ, NOT a camera-space translation.
  local u=x+.09*sin(z*3.9+p)+leanX*.06*y
  local w=z+.065*sin(x*5.1-p*.77)+leanZ*.045*y
  local rx=.92+.035*sin(p+.7)
  local rz=.78+.045*cos(p*1.3)
  local footprint=1-(u/rx)^4-(w/rz)^4
  if footprint<=0 then return 0 end
  local bank=smooth(footprint/.28)
  local waveA=sin(u*9.3+w*3.1+p+phase*.14)
  local waveB=sin(w*6.1-u*3.7-p*.63+phase*.08)
  local relief=.11*waveA+.08*waveB+.054*sin(u*4.5-w*8.1+p*.43)
  local upper=.20+relief+.032*(tonumber(r.ascent) or .25)
  local lower=-.43+.037*sin(u*4.9+w*3.6+p*.27)
  local vertical=smooth((y-lower)/.125)*smooth((upper-y)/.18)
  if vertical<=0 then return 0 end
  -- Wind-influenced deep 3D valleys are strongest at the cloud crown; a
  -- permanent lower bank maintains physical connectivity and smooth fades.
  local canyon=w-(.12*sin(u*5.0+p)+.08*sin(u*2.7-p*.8))
  local valley=(1-smooth((abs(canyon)-.055)/.17))
  local high=smooth((y+.12)/.29)
  local valleyCut=.68*valley*high
  local cellular=sin(u*17.3+w*8.9+y*12.1+p+phase*.19)*
                 sin(w*16.5-u*7.2+y*10.3-p*.57)
  local trough=.045+.055*smooth((cellular+.35)/1.15)
  local density=bank*vertical*(.79+.17*waveA)*(.88+.10*cellular)
  density=density*(1-valleyCut)-trough*high
  return clamp(density*(.84+.13*(tonumber(r.saturation) or .75)),0,1)
end
-- Cirrocumulus: heterogeneous small HIGH ice cells, individual real 3D
-- lobes with nonuniform spacing and empty 3D gaps, never a screen-space grid.
-- Cell centres are immutable from the owner seed. Only nearby 3x3 cells are
-- evaluated (global generator retains its 4-slice/frame CPU budget).
local function cirrocumulus(r,x,y,z,phase)
  if y<-.05 or y>.51 or abs(x)>.99 or abs(z)>.99 then return 0 end
  local ix=floor((x+.79)/.38)
  local iz=floor((z+.73)/.475)
  local cells=r._s419Cells
  if not cells then return 0 end
  local sum=0
  for j=max(0,iz-1),min(3,iz+1) do
    for i=max(0,ix-1),min(4,ix+1) do
      local c=cells[j*5+i+1]
      if c.active then
        local wobble=.014*sin(phase*.25+c.phase)
        local ux=(x-c.x-wobble)/c.rx
        local uz=(z-c.z+wobble*.7)/c.rz
        if abs(ux)<1 and abs(uz)<1 then
          local uy=(y-c.y+.014*sin(x*9.7+c.phase+phase*.11))/c.ry
          local q=1-ux*ux-uz*uz-uy*uy
          if q>0 then
            local core=smooth(q/.58)
            -- Coherent 3D micro-relief, with no detached random thresholding.
            local n=sin(ux*4.1+uz*5.7+uy*3.2+c.phase)*
                    sin(uz*5.9-ux*3.8+uy*4.7-c.phase)
            local v=core*(.83+.15*n)
            if v>sum then sum=v end
          end
        end
      end
    end
  end
  local fade=smooth((.995-abs(x))/.07)*smooth((.995-abs(z))/.07)
  return clamp(sum*(.79+.13*(tonumber(r.saturation) or .5))*fade,0,1)
end
function M.sample(recipe,x,y,z,phase)
  if not M.SUPPORTED[recipe and recipe.family] then return nil end
  if not recipe._s419Prepared then
    if not M.prepare(recipe) then return nil end
  end
  phase=tonumber(phase) or 0
  if recipe.family=='stratocumulus' then
    return stratocumulus(recipe,x,y,z,phase)
  end
  return cirrocumulus(recipe,x,y,z,phase)
end
return M
