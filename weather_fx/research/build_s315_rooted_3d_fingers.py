#!/usr/bin/env python3
"""S315 experimental physically rooted 3-D descending pannus field.

Source image: unchanged S312 32x192x256 16-bit atlas, original source 24 layers at [8:].
Produces only eight Field-8 OFF-by-default trial atlases and a numeric receipt.
A pass/receipt does not constitute visual/cloud-art approval.
"""
from pathlib import Path
import hashlib, json
import numpy as np
from scipy import ndimage as ndi
ROOT=Path(__file__).resolve().parents[1]
BASE=ROOT/'assets/front_cb_s312_private/field_8'
OUT=ROOT/'assets/front_cb_s315_private/field_8'
OUT.mkdir(parents=True,exist_ok=True)
Y,X=np.mgrid[0:192,0:256].astype('f4')

def peaks(source):
    m=ndi.gaussian_filter(np.max(source[:7],axis=0),sigma=(4.1,4.8),mode='constant')
    maxima=np.argwhere((m>=ndi.maximum_filter(m,size=37,mode='constant')-1e-6)&(m>.095))
    cand=sorted(((float(m[y,x]),int(x),int(y)) for y,x in maxima),reverse=True)
    output=[]
    for s,x,y in cand:
        if not (24<x<229 and 23<y<170):continue
        if any((x-u)**2+(y-v)**2<33**2 for _,u,v in output):continue
        output.append((s,x,y))
        if len(output)==6:break
    assert len(output)>=3
    return output

def smoothgate(arr,lo,hi):
    t=np.clip((arr-lo)/(hi-lo),0,1)
    return t*t*(3-2*t)

def make(a):
    assert a.shape==(32,192,256)
    upper=a[8:].astype('f4')
    out=a.copy()
    roots=peaks(upper)
    # Matched original VDB anatomy; the 3D detail is not independent noise.
    upper_smoothed=np.asarray([ndi.gaussian_filter(upper[i],0.72,mode='constant') for i in range(8)],dtype='f4')
    support=ndi.gaussian_filter(np.max(upper[:8],axis=0),sigma=1.55,mode='constant')
    support_g=smoothgate(support,.003,.075)
    # Shape axes from actual local covariance of original-VDB high-density tissue.
    groups=[]
    for idx,(height,cx,cy) in enumerate(roots):
        rr=(X-cx)**2+(Y-cy)**2
        w=upper_smoothed[:5].max(axis=0)*np.exp(-rr/(2*22*22))
        sw=float(w.sum()+1.e-6)
        mx=float((X*w).sum()/sw);my=float((Y*w).sum()/sw)
        du,dv=X-mx,Y-my
        covxx=float((du*du*w).sum()/sw)+4.0
        covyy=float((dv*dv*w).sum()/sw)+4.0
        covxy=float((du*dv*w).sum()/sw)
        eig,vec=np.linalg.eigh(np.asarray([[covxx,covxy],[covxy,covyy]],dtype='f4'))
        idxsort=np.argsort(eig)[::-1];eig=eig[idxsort];vec=vec[:,idxsort]
        # Deliberately compact, unequal condensate pockets, not broad low shelves.
        maj=float(np.clip(np.sqrt(eig[0])*1.15,10,24))
        minor=float(np.clip(np.sqrt(eig[1])*1.08,8,19))
        # VDB density centroid drift with height; interpolation gives a coherent
        # curved world-space spine even where the source changes between slices.
        centers=[]
        for layer in range(7):
            w=upper_smoothed[layer]*np.exp(-rr/(2*25*25))
            den=float(w.sum())+1.e-6
            px=float((X*w).sum()/den);py=float((Y*w).sum()/den)
            centers.append((px,py))
        # The strongest updraft cells generate deeper pannus fingers.
        reach=float(np.clip(3.8+4.2*height/.52,4.0,8.0))
        groups.append(dict(x=cx,y=cy,height=height,axes=(maj,minor),dir=vec,
                           center=centers,reach=reach))
    for z in range(8):
        depth=7-z
        if z==7:
            out[z]=a[8]
            continue
        if z==0:
            out[z]=0
            continue
        merged=np.zeros((192,256),dtype='f4')
        # Larger cells touch the parent naturally; narrow varied-depth lobes
        # descend farther. No repeated fixed 2D slices or screen-space cards.
        for k,g in enumerate(groups):
            d=float(depth)
            if d>g['reach']+0.6:continue
            center=g['center']
            # Smooth local trajectory derived from two different source slices.
            blend=np.clip(d/7,0,1)
            px=(1-blend)*center[0][0]+blend*center[6][0]
            py=(1-blend)*center[0][1]+blend*center[6][1]
            # Inflow/downwind falls across original x/y tissue, increasingly
            # mobile in lower levels; no uniform global screen translation.
            vx=np.clip((center[5][0]-center[0][0])*.72,-6,6)
            vy=np.clip((center[5][1]-center[0][1])*.72,-6,6)
            px+=vx*d*.42;py+=vy*d*.42
            u=(X-px)*g['dir'][0,0]+(Y-py)*g['dir'][1,0]
            v=(X-px)*g['dir'][0,1]+(Y-py)*g['dir'][1,1]
            # Source-covariance ellipsoid tapers instead of a bottom slab.
            width=np.clip(1.12-0.082*d,.52,1.06)
            shape=np.exp(-.68*((u/(g['axes'][0]*width))**2+(v/(g['axes'][1]*width))**2))
            # Continuous *fractional* source-depth mix; z-slices differ while
            # avoiding sharp stair-stepped recomposition and ladder artifacts.
            source_at=1.15+0.64*d+.25*(k%3)
            ia=min(6,int(source_at));interp=source_at-ia
            tissue=upper_smoothed[ia]*(1-interp)+upper_smoothed[ia+1]*interp
            shift=(py-g['y'],px-g['x'])
            tissue=ndi.shift(tissue,shift,order=1,mode='constant',prefilter=False)
            # Conditional source attachment: a branch cannot originate from
            # empty air, but its drifted extent may fall below the parent.
            advected=ndi.shift(support_g,shift,order=1,mode='constant',prefilter=False)
            envelope=.62*advected+.38*support_g
            # Coherent bead-to-tail change in actual 3-D, not a scalar gain to
            # every point or repeated opacity profile through all columns.
            t=d/g['reach']
            axial=np.exp(-.60*(t/.79)**2)*smoothgate(np.asarray(g['reach']+0.55-d,dtype='f4'),0,1)
            # Sharpen irregular VDB relief without independent white noise.
            group=np.maximum(tissue-.009,0)*shape*axial*envelope
            merged=np.maximum(merged,group)
        # Parent seam remains EXACT; short connections contain no global shelf.
        parent=upper[0]*np.exp(-1.70*depth*depth)
        # Only localized output receives extra source density. It is not a
        # global opacity/colour multiplier in the shader path.
        # Lobe emerges below parent instead of a 4-5x jump at z6; farther
        # below, the VDB-rooted body may extend *outside* the upper XY
        # footprint (advected support above already bounds every lobe).
        axial_birth=min(1.0,(depth/3.0)**1.7)
        field=np.maximum(parent,merged*1.25*axial_birth)
        out[z]=np.clip(field,0,1)
    b=out.astype('<f2')
    assert np.array_equal(b[8:],a[8:])
    assert np.array_equal(b[7],a[8])
    assert b[0].max()==0
    edge=max(float(np.max(b[:,:1,:])),float(np.max(b[:,-1:,:])),float(np.max(b[:,:,:1])),float(np.max(b[:,:,-1:])))
    assert edge<.019,edge
    return b,roots,{'lower_sums':[round(float(b[i].astype('f4').sum()),2) for i in range(8)],
                    'edge':edge,'seam_max_error':float(np.max(np.abs(b[7].astype('f4')-b[8].astype('f4'))))}

records=[]
for f in sorted(BASE.glob('frame_*.r16f')):
    a=np.fromfile(f,'<f2').reshape(32,192,256)
    out,roots,metrics=make(a)
    target=OUT/f.name
    target.write_bytes(out.tobytes())
    assert target.stat().st_size==32*192*256*2
    row=dict(name=f.name,source_sha256=hashlib.sha256(f.read_bytes()).hexdigest(),
             output_sha256=hashlib.sha256(target.read_bytes()).hexdigest(),
             original_24_byte_identical=bool(np.array_equal(a[8:],out[8:])),
             roots=roots,**metrics)
    records.append(row)
    print(f.name, 'lower-by-slice',metrics['lower_sums'])
assert len(records)==8
(ROOT/'research/S315_SOURCE_INTEGRITY.json').write_text(json.dumps({'coded_build':'S315/8.5.7-dev.205',
 'art_approved':False,'experiment_off_default':True,'frames':records},indent=2)+'\n')
