"""Bake the S547 connected moist-convection fields in local forward/cross/height coordinates.

Each 3-D texture contains a source-water field. Illumination is computed at draw time.
Run with Python, NumPy and SciPy from an editable mod directory.
"""
import argparse
from pathlib import Path
import numpy as np
from scipy.ndimage import map_coordinates
NX,NZ,NY=144,144,80
def smooth(a,b,v):
    t=np.clip((v-a)/(b-a),0,1);return t*t*(3-2*t)
def build_turret_relief(water, fantasy, variant):
    """Unequal, entraining thermals on the convective body, with finer sheared ice at the top."""
    from scipy.ndimage import distance_transform_edt, gaussian_filter
    from scipy.spatial import cKDTree

    rng=np.random.default_rng(9329+int(fantasy)*79+variant*131)
    yy,zz,xx=np.indices(water.shape,dtype=np.float32)
    # Measure distance in the source grid. Smoothing the boundary before
    # measuring avoids turning the source's quantization into new streaks.
    bulk=gaussian_filter(water,.85)>.16
    signed=distance_transform_edt(bulk)-distance_transform_edt(~bulk)
    def turbulence(scale):
        grid=rng.normal(size=tuple(int(n/scale)+6 for n in water.shape))
        return map_coordinates(grid,[2+yy/scale,2+zz/scale,2+xx/scale],order=3,mode='nearest',prefilter=True)
    warp=turbulence(15)
    twist=turbulence(23)
    def lobes(cell_size):
        # 3-D irregular seeds; a second, warped coordinate scale breaks up
        # the smooth faces where neighboring large thermals merge.
        u=(xx+3.9*warp+yy*.10)/cell_size
        v=(zz+3.1*twist)/cell_size
        h=(yy+1.8*twist)/(.84*cell_size)
        lo=np.floor([u.min(),v.min(),h.min()]).astype(int)-1
        hi=np.ceil([u.max(),v.max(),h.max()]).astype(int)+2
        seeds=np.column_stack([a.ravel() for a in np.mgrid[lo[0]:hi[0],lo[1]:hi[1],lo[2]:hi[2]]])
        seeds=seeds+rng.uniform(.04,.96,seeds.shape)
        dist=cKDTree(seeds).query(np.column_stack([u.ravel(),v.ravel(),h.ravel()]))[0].reshape(water.shape)
        return np.clip(1.15-1.75*dist,-1,1)
    humid=lobes(15)
    fine=lobes(6.4)
    height=(yy+.5)/water.shape[0]
    feeder=smooth(.07,.23,height)*(1-.66*smooth(.63,.83,height))
    # More mass near individual rising parcels, deeper folds in the
    # entrainment zones between them. Preserve the common shelf below.
    envelope=np.clip(1-abs(signed)/16,0,1)
    raised=signed+envelope*(feeder*(9.8*humid+2.2*fine+1.15*warp)-.9)
    skin=smooth(-.18,3.8,raised)
    wet=np.clip(.55+.36*humid+.24*fine+.11*warp,.19,.96)
    joined=skin*(.29+.70*wet)
    blend=.22+.76*smooth(.07,.27,height)
    out=(1-blend)*water+blend*joined
    # The thin, ice-rich fringe retains some partially transparent water.
    out=np.maximum(out,np.minimum(water*.46,.28)*smooth(.59,.79,height))
    return np.clip(out,0,1)

def make(fantasy,variant):
    rng=np.random.default_rng(547+variant*77+997*fantasy)
    y,z,x=np.meshgrid((np.arange(NY)+.5)/NY,(np.arange(NZ)+.5)*2/NZ-1,(np.arange(NX)+.5)*2/NX-1,indexing='ij')
    phase=rng.uniform(0,2*np.pi)
    def noise(scales):
        # Cubic interpolation of a seeded 3D lattice, independent of camera/light.
        uy,uz,ux=scales
        grid=rng.uniform(-1,1,(int(uy)+8,int(2*uz)+8,int(2*ux)+8))
        return map_coordinates(grid,[3+y*uy,3+(z+1)*uz,3+(x+1)*ux],order=3,mode='nearest').astype('f4')
    macro=noise((4,3.7,3.5));corr=noise((8,7.4,7));ripple=noise((17,17,16));fine=noise((35,34,34))
    xw=x+.040*macro+.016*ripple
    zw=z+.042*corr+.021*macro
    yw=y+.025*macro+.011*corr+.006*ripple
    # Below the lifting condensation level the base gives way to clear air.
    cloud_floor=.052+.024*macro+.015*corr+.016*np.sin(3.5*z+phase)
    entry=smooth(cloud_floor,cloud_floor+.035,y)
    field=np.full_like(x,-10)
    def ell(cx,cy,cz,rx,ry,rz):
        nonlocal field
        # Weighted signed distance in physical proportion so a narrow anvil
        # can have sharper top/bottom than its horizontally extended mass.
        v=1-((xw-cx)/rx)**2-((yw-cy)/ry)**2-((zw-cz)/rz)**2
        field=np.maximum(field,v*min(ry,rx*.62,rz*.62))
    # Common lower water deck and the lifted, convex shelf at the leading edge.
    ell(.02,.115,.025,.70,.11,.76)
    shelf=.53-.37*(zw/.88)**2+.053*np.sin(4.5*zw+phase)
    low=1-((xw-shelf)/.26)**2-((yw-(.124+.035*zw))/.065)**2-((zw-.01)/.94)**4
    field=np.maximum(field,low*.067)
    # Attached ascending updraft columns of unequal maturity, curved and entraining.
    if fantasy:
        centers=[(.05,-.28,.79,.25),(.16,.23,.63,.165),(-.25,.47,.54,.13),(.34,-.52,.42,.12)]
    else:
        centers=[(.03,-.20,.78,.27),(.16,.22,.52,.19),(.23,.51,.33,.15),(-.24,-.50,.45,.18)]
    if variant==2:centers=[(cx+.04,-cz+.04,ht*(1+(i%2)*.09),r) for i,(cx,cz,ht,r) in enumerate(centers)]
    for k,(cx,cz,ht,rad) in enumerate(centers):
        # The core retains buoyant connection across levels. Individual turrets
        # roll out and shear into the surrounding stratiform/anvil reservoir.
        for iy in range(6):
            f=iy/5;cy=.14+f*(ht-.14);taper=(1-.36*f);lean=-.21*f*f+(.045 if fantasy else 0)*np.sin(f*4+k)
            cz1=cz+.095*f*np.sin(phase+k)
            ell(cx+lean,cy,cz1,rad*taper*1.10,max(.095,ht*.21)*taper,rad*taper)
            for j in range(5 if k==0 else 3):
                angle=phase+iy*.95+j*2.4+rng.uniform(-.48,.48)
                amp=rng.uniform(.45,1)*rad*taper;size=rad*taper*rng.uniform(.36,.68)
                ell(cx+lean+np.cos(angle)*amp,cy+rng.uniform(-.045,.05),cz1+np.sin(angle)*amp,
                    size*1.13,size*.90,size)
    # Sheared upper ice. The canopy lengthens and flattens downwind. Finite
    # length and irregular margins avoid a rectangular lid or a ring of puffs.
    zg=(-.21 if variant==1 else .20)
    for j in range(8):
        t=j/7
        ell(-.11-.59*t,.755-.074*t+.022*np.sin(t*4+phase),zg*(1-.33*t)+.05*np.sin(5*t+phase),
            .32-.12*t,.078-.049*t,.31+.075*np.sin(np.pi*t)-.106*t)
    ell(-.33,.696,zg+.11,.33,.104,.27)
    if fantasy:
        # A second elevated ice stream connects to the eastern turret. It is
        # held apart from the main anvil by an open shear channel.
        for j in range(5):
            f=j/4
            ell(.11-.47*f,.594-.07*f,(.23 if variant==1 else -.21)+.13*f,.21,.055-.023*f,.16-.055*f)
    # Entrainment varies jointly in XYZ and bites into the surface; the centers
    # of the broad volumes retain mass. High frequency has diminishing strength.
    detail=.026*macro+.023*corr+.0145*ripple+.0068*fine
    # Downwind fallstreak margins in the ice canopy and broad lower turbulence.
    ice=smooth(.56,.78,y);detail+=ice*.011*np.sin(15*zw+3*macro+18*yw+phase)
    edge=field+detail
    water=smooth(-.002,.068,edge)*entry
    interior=.51+.24*macro+.13*corr+.08*ripple+.04*fine
    rho=np.clip(water*(.54+.46*np.clip(interior,0,1))*(1-.28*ice),0,1)
    # All six faces have a zero-density gutter for linear edge filtering.
    shell=np.minimum(1-np.maximum(abs(x),abs(z)),np.minimum(y,1-y))
    rho=build_turret_relief(rho,fantasy,variant)*smooth(.01,.04,shell)
    return np.round(rho*255).astype(np.uint8)
def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('directory',type=Path);a=p.parse_args();a.directory.mkdir(parents=True,exist_ok=True)
    for fantasy in [False,True]:
        for index in [1,2]:
            v=make(fantasy,index);name=('dragon' if fantasy else 'thunder')+str(index)+'.r8'
            assert v.shape==(NY,NZ,NX) and v.max()>120 and .04<(v>12).mean()<.45
            target=a.directory/name;target.write_bytes(v.tobytes());print(name,int(v.max()),round(float((v>12).mean()),4),flush=True)
if __name__=='__main__':main()
