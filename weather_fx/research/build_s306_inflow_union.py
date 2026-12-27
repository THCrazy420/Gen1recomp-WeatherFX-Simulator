#!/usr/bin/env python3
"""S306: source-driven 3D flanking-line convergence, no new cloud samplers.

Does not overwrite original or earlier source banks. Uses the exact S305 3D
atlas, transports *original derived donor geometry* along two differently
curving feeder paths, and attenuates the newly made material at atlas edges.
All output is experimental, OFF by default; native visual approval mandatory.
"""
from __future__ import annotations
from pathlib import Path
import numpy as np
from scipy import ndimage as ndi
import hashlib,json

ROOT=Path(__file__).resolve().parents[1]
IN=ROOT/'assets/front_cb_s305_private/field_8'
OUT=ROOT/'assets/front_cb_s306_private/field_8'
OUT.mkdir(parents=True,exist_ok=True)
SH=(24,192,256)
Z,Y,X=np.ogrid[:24,:192,:256]

def smooth(a,b,v):
    t=np.clip((v-a)/(b-a),0,1); return t*t*(3-2*t)

def compstats(vol,threshold=.06):
    label,n=ndi.label(vol>threshold,structure=ndi.generate_binary_structure(3,1))
    sizes=np.bincount(label.ravel())[1:]
    return dict(components=int(n),largest=int(sizes.max(initial=0)),total=int(sizes.sum()),largest_share=float(sizes.max(initial=0)/max(1,sizes.sum())))

def compute(a):
    # Source region genuinely belonging to the younger Field 6 cells from
    # S305; do not fabricate new tower cores or alter parent Field 8 voxels.
    # Two distinct donor pockets have their own support envelopes/trajectories.
    channels=(
      # Feeder away downshear: starts at x205 / y153, converges toward x160/y116.
      dict(name='far_feeder',x=206.,y=155.,z=6.,dx=-44.,dy=-38.,dz=2.6,radx=39.,rady=31.,radz=10.,strength=.62),
      # Intermediate younger tower: starts at x214/y107, joins x159/y106.
      dict(name='side_feeder',x=212.,y=107.,z=6.,dx=-52.,dy=-13.,dz=1.8,radx=37.,rady=29.,radz=9.,strength=.50),
    )
    joined=a.copy(); mass_add=0
    for cfg in channels:
        # Select only this source neighborhood. Source-derived interior
        # lobe/valley density is retained; not a uniform cylindrical tube.
        radial=((X-cfg['x'])/cfg['radx'])**2+((Y-cfg['y'])/cfg['rady'])**2
        donor=a*np.exp(-2.0*radial)*smooth(0.1,2.8,Z)* (1.-smooth(cfg['radz']+4.,cfg['radz']+13.,Z))
        for t in (.17,.34,.51,.68,.85):
            # Curve up into the main storm as the feeder reaches its root.
            # Multiple partial advections join into one continuous world
            # condensate volume; each has the unique source 3D anatomy.
            travel=t*t*(3.-2.*t)
            shift=(cfg['dz']*travel, cfg['dy']*t+2.*np.sin(t*np.pi), cfg['dx']*t)
            advected=ndi.shift(donor,shift=shift,order=1,mode='constant',cval=0.,prefilter=False)
            # Keep the connecting trunk broad near the main rooted source,
            # but light enough to retain deep empty 3D cavities.
            weight=cfg['strength']*(.86+.17*np.cos(t*np.pi))
            joined=np.maximum(joined,advected*weight)
    # Small source-conditioned base lobes (not a rectangle or repeated 2D
    # texture): only beneath columns already supported by young donor volume.
    # A Z- and world-position-dependent rise/fall breaks the straight bank.
    low=np.max(a[2:8],axis=0)
    roots=ndi.gaussian_filter(low,sigma=2.4,mode='constant')
    for z in range(1,6):
        # Ridges and valleys come from original neighborhood densities; only
        # outside the protected central 128x96 original VDB rectangle.
        undulate=(np.sin(X[0,0,:]/12.1+Y[0,:,0,None]/13.7)
                   *np.sin(X[0,0,:]/7.8-Y[0,:,0,None]/11.4))
        floor=2.2+2.0*smooth(.04,.21,roots)+.9*undulate
        scud=(.09+.32*roots)*smooth(.018,.13,roots)*(1.-smooth(floor,floor+3.,float(z)))
        mask=(X[0]>=150)&(Y[0]>=58)
        joined[z]=np.maximum(joined[z],scud*mask)
    # Guarantee that the source's original voxel coordinates and the entire
    # upstream S305 field have not been erased, and avoid hard cuboid edges.
    assert np.all(joined>=a-1.e-7)
    # Cut *additions only*, never the protected source: guard 10 voxels at
    # horizontal atlas edges using a conservative smooth fade.
    boundary=np.minimum(np.minimum(X,255-X),np.minimum(Y,191-Y))
    pad=smooth(0.,11.,boundary)
    extra=np.maximum(0.,joined-a)*pad
    result=np.clip(a+extra,0,1).astype('f4')
    # Exact retention of all S305 high-density source cores; the experiment
    # only fills previously under-supported connected-space cavities.
    result=np.where(a>=.18,a,result)
    # Native VolumeImage support is exactly 24 x 192 x 256 floats.
    assert np.all(result[:,48:144,64:192]>=a[:,48:144,64:192]-2.e-7)
    return result

summary=[]
for p in sorted(IN.glob('frame_*.r16f')):
    a=np.fromfile(p,'<f2').astype('f4').reshape(SH)
    o=compute(a)
    dst=OUT/p.name;dst.write_bytes(o.astype('<f2').tobytes())
    b=np.fromfile(dst,'<f2').astype('f4').reshape(SH)
    # Verify *bitwise* preservation of old source, not just total density.
    assert np.all(b>=a-1.e-5)
    assert np.array_equal(b[:,48:144,64:192][a[:,48:144,64:192]>0.18],a[:,48:144,64:192][a[:,48:144,64:192]>0.18])
    old=compstats(a);new=compstats(b)
    border=max(float(b[:,:,0].max()),float(b[:,:,-1].max()),float(b[:,0,:].max()),float(b[:,-1,:].max()))
    assert border<.017, (p.name,border)
    data={'frame':p.name,'base_sha':hashlib.sha256(p.read_bytes()).hexdigest(),'out_sha':hashlib.sha256(dst.read_bytes()).hexdigest(),
          'density_added':float((b-a).clip(min=0).sum()),'border_max':border,'old_topology':old,'new_topology':new,
          'low_z_added':float((b[:8]-a[:8]).clip(min=0).sum()), 'middle_z_added':float((b[8:16]-a[8:16]).clip(min=0).sum())}
    summary.append(data)
    print(p.name,'added',round(data['density_added'],1),'base-largest',old['largest'],'after-largest',new['largest'],'components',old['components'],'->',new['components'])
(ROOT/'research/S306_CONNECTED_FLANKING_SOURCE_ORACLE.json').write_text(json.dumps({'method':'source-conditioned 3D donor advection with 2 nonparallel younger feeder paths','frames':summary,'approval':'OFF/default NO AAA visual approval'},indent=2)+'\n')
