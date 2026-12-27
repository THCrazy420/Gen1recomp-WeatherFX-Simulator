#!/usr/bin/env python3
"""S309 private/opt-in: 3D source-attached pannus, NOT base-height clipping.

Meteorology: mature cumulonimbus can have a level condensation base with
source-rooted ragged pannus under selected active updraft/feeder regions.
The original authored VDB, S305, S306, S307, and S308 arrays are never edited.
New condensate is a bounded extension of the actual local 3D scalar field,
not a screen-space smoke card, stamped sine, 2D per-column cut, or alpha pass.
"""
from __future__ import annotations
from pathlib import Path
import hashlib,json
import numpy as np
from scipy import ndimage as ndi
ROOT=Path(__file__).resolve().parents[1]
SOURCE=ROOT/'assets/front_cb_s308_private/field_8'
OUTPUT=ROOT/'assets/front_cb_s309_private/field_8'
OUTPUT.mkdir(parents=True,exist_ok=True)
SHAPE=(24,192,256)
Y,X=np.mgrid[0:192,0:256]

def pick_peaks(source, limit=9):
    # Recompute deterministic rooted pockets for EVERY original animation frame.
    # Long-wavelength LOW-SOURCE SUPPORT (not noise) determines the pockets.
    support=ndi.gaussian_filter(np.max(source[2:11],axis=0),sigma=(3.8,4.5),mode='constant')
    maxima=(support>=ndi.maximum_filter(support,size=(21,21),mode='constant')-1.e-7) & (support>0.116)
    ys,xs=np.nonzero(maxima)
    ranking=sorted(zip(support[ys,xs],xs,ys),key=lambda p:(-float(p[0]),int(p[1]),int(p[2])))
    selected=[]
    for score,x,y in ranking:
        if x<18 or x>235 or y<15 or y>176:continue
        if any(((x-sx)/17.)**2+((y-sy)/19.)**2<1 for _,sx,sy in selected):continue
        selected.append((float(score),int(x),int(y)))
        if len(selected)==limit:break
    return selected

def compute(original):
    # Sparse cloudlets inherit the source's 3D lobes and cavities. The lowest
    # handful of layers are evaluated from physically adjacent SOURCE layers,
    # then advected (downwind + downward), as a weak cloud-fragment tail.
    roots=pick_peaks(original)
    assert len(roots)>=5,len(roots)
    smooth_source=ndi.gaussian_filter(original,sigma=(.72,1.85,2.5),mode='constant')
    adv1=ndi.shift(smooth_source,shift=(-1.4,1.2,-1.5),order=1,mode='constant',cval=0,prefilter=False)
    adv2=ndi.shift(smooth_source,shift=(-2.6,2.1,-2.3),order=1,mode='constant',cval=0,prefilter=False)
    # Low-hanging pocket masks are nonuniform because their actual source
    # attachment sites, radii and material are all determined by this frame.
    gate=np.zeros((192,256),dtype=np.float32)
    for rank,(density,cx,cy) in enumerate(roots):
        sx=10.0+8.0*np.clip(density/.5,0,1)+(rank%3)*1.9
        sy=10.5+7.0*np.clip(density/.5,0,1)+((rank+1)%3)*1.7
        r2=((X-cx)/sx)**2+((Y-cy)/sy)**2
        # Densest mature updraft, then unequal younger feeder fragments.
        strength=(.92 if rank==0 else 1.10 if rank>=4 else .96)
        gate=np.maximum(gate,strength*np.exp(-.78*r2).astype('f4'))
    # No Z-column cutting: each added voxel comes from filtered 3D parent
    # transport. A taper in Z bounds the additions smoothly before layer 0/8.
    zshape=np.array([.16,.47,.78,1.0,1.0,.80,.52,.25,.07]+[0.]*15,dtype='f4')
    transported=(.88*adv1+.40*adv2)*gate[None,:,:]*zshape[:,None,None]
    # A source-relative proximity gate prevents mist birth in empty sky.
    lower_support=ndi.gaussian_filter(np.max(original[2:10],axis=0),sigma=3.1,mode='constant')
    prox=np.clip((lower_support-.035)/.19,0.,1.)
    prox=prox*prox*(3-2*prox)
    transported*=prox[None,:,:]
    # Soft 3D union for the LOWER 8 layers only; preserve all previous
    # original density, upper towers, anvil, storm IDs and source provenance.
    result=np.maximum(original,transported)
    result[:9]=np.maximum(original[:9],result[:9])
    # Horizontal texture edges remain clean; no rectangular wall/tower.
    rim=np.minimum.reduce([X,255-X,Y,191-Y]).astype('f4') if False else np.minimum(np.minimum(X,255-X),np.minimum(Y,191-Y)).astype('f4')
    ramp=np.clip(rim/13.,0.,1.)
    ramp=ramp*ramp*(3.-2.*ramp)
    result=original+np.maximum(0,result-original)*ramp[None]
    result=np.clip(result,0,1).astype('<f2')
    assert np.all(result.astype('f4')>=original-1.e-5)
    assert np.array_equal(result[9:],original[9:].astype('<f2'))
    orig_vdb=original[:,48:144,64:192]
    assert np.all(result[:,48:144,64:192].astype('f4')>=orig_vdb-1.e-5)
    bmax=max(float(result[:,:,0].max()),float(result[:,:,-1].max()),float(result[:,0,:].max()),float(result[:,-1,:].max()))
    assert bmax<.017,bmax
    return result,roots,bmax

receipts=[]
for path in sorted(SOURCE.glob('frame_*.r16f')):
    old=np.fromfile(path,dtype='<f2').reshape(SHAPE).astype('f4')
    new,peaks,boundary=compute(old)
    target=OUTPUT/path.name
    target.write_bytes(new.tobytes())
    a=np.fromfile(target,'<f2').reshape(SHAPE).astype('f4')
    dl=(a-old).clip(min=0)
    rec=dict(frame=path.name,sha256=hashlib.sha256(target.read_bytes()).hexdigest(),
        inherited_sha256=hashlib.sha256(path.read_bytes()).hexdigest(),
        additional_density_mass=float(dl.sum()),lower_additional_mass=float(dl[:9].sum()),
        upper_additional_mass=float(dl[9:].sum()),
        atlas_boundary_max=boundary,original_unchanged=True,
        frame_root_peaks=[{'x':x,'y':y,'support':score} for score,x,y in peaks],
        added_active_voxels=int(np.count_nonzero(dl>.003)))
    assert rec['upper_additional_mass']==0.0
    receipts.append(rec)
    print(path.name,'peaks',len(peaks),'low-added',round(rec['lower_additional_mass'],1),'rim',round(boundary,4))
(ROOT/'research/S309_SOURCE_ROOTED_PANNUS_QA.json').write_text(json.dumps({'version':'S309','status':'OFF by default; native visual test required',
   'method':'local 3D VDB advection + nonperiodic root maxima / no per-column clipping / original source preserved',
   'frames':receipts},indent=2)+'\n')
