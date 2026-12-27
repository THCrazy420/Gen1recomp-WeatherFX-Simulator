#!/usr/bin/env python3
"""S312: source-conditioned 3D accessory pannus below a protected native cumulonimbus.

Private experimental branch, OFF at boot. Only the eight added basal slices
change. The old 24 layers, source owner, camera/world transform, sunlight, sky,
precipitation and shear in S311 are untouched. This is an independently written
WMO-informed morphology model, NOT Guerrilla/Decima source code.
"""
from pathlib import Path
import numpy as np
from scipy import ndimage as ndi
import hashlib, json

ROOT=Path(__file__).resolve().parents[1]
INPUT=ROOT/'assets/front_cb_s310_private/field_8'
OUTPUT=ROOT/'assets/front_cb_s312_private/field_8'
OUTPUT.mkdir(parents=True,exist_ok=True)
Y,X=np.mgrid[:192,:256]


def source_roots(a):
    m=ndi.gaussian_filter(np.max(a[1:8],axis=0),sigma=(3.4,4.1),mode='constant')
    coords=np.argwhere((m>=ndi.maximum_filter(m,size=27,mode='constant')-1e-6)&(m>.09))
    peaks=sorted(((float(m[y,x]),int(x),int(y)) for y,x in coords), key=lambda p:(-p[0],p[1],p[2]))
    selected=[]
    for v,x,y in peaks:
        if not (19<x<237 and 17<y<175):continue
        if any(((x-px)/29.)**2+((y-py)/27.)**2<1 for _,px,py in selected):continue
        selected.append((v,x,y))
        if len(selected)>=7:break
    if len(selected)<3:raise ValueError('not enough VDB rooted cloud regions')
    return selected


def create(a):
    assert a.shape==(32,192,256)
    upper=a[8:].astype('f4')
    assert upper.shape==(24,192,256)
    output=a.copy()
    base0=upper[0]
    # Source texture, not repeated procedural bubbles: lateral structure
    # comes from *actual* source voxel slices immediately above the cloud base.
    lobe=np.maximum(0,0.65*upper[1]+0.25*upper[2]+0.10*upper[3]-0.030)
    lobe=ndi.gaussian_filter(lobe,0.70,mode='constant')
    support=ndi.gaussian_filter(np.max(upper[0:6],axis=0),sigma=2.0,mode='constant')
    # Parent material must be present in the same XYZ columns: no shelf
    # extending across unsupported sky. Only local source regions may grow.
    support_gate=np.clip((support-0.012)/0.092,0,1)
    support_gate=support_gate**2*(3-2*support_gate)
    peaks=source_roots(upper)
    # Differently elongated real-source-rooted regions, without screen-plane
    # noise, vertical cutout columns, or global XY clipping.
    patches=[]
    for rank,(val,cx,cy) in enumerate(peaks):
        yy=Y-cy;xx=X-cx
        angle=0.16*(cx-128)/128+0.24*(cy-96)/96+rank*0.19
        co,si=np.cos(angle),np.sin(angle)
        u=co*xx+si*yy;v=-si*xx+co*yy
        w=13.5+(rank%3)*2.4+8.3*min(val/.45,1)
        h=11.0+((rank*3)%4)*1.8+7.4*min(val/.45,1)
        footprint=np.exp(-0.92*((u/w)**2+(v/h)**2)).astype('f4')
        # Different cells have different lower-cloud reach, but all taper
        # volumetrically to empty air, never using a fixed column clip.
        reach=3.0+0.70*(rank%3)+0.8*min(val/.45,1)
        gain=0.46+0.11*(rank%4)
        patches.append((footprint,reach,gain,val,cx,cy))
    low_mass=[]
    for layer in range(8):
        depth=7-layer
        if depth==0:
            # Continuity is a fixed SOURCE boundary condition, not a soft
            # wipe that introduces a horizontal optical-density seam.
            output[layer]=base0
            low_mass.append(float(base0.sum()))
            continue
        if layer==0:
            output[layer]=0.0
            low_mass.append(0.0)
            continue
        # Smooth parent-to-lower-cloud attenuation. No repeated 2D stripes:
        # every depth is sampled from source-textured, nonperiodic 3D geometry.
        connected=np.clip(base0*(1.0-depth/6.9)**1.5,0,1)
        fragment=np.zeros_like(base0)
        for rank,(footprint,reach,gain,val,cx,cy) in enumerate(patches):
            # A gradual lateral displacement with cloud-relative height;
            # morphology itself remains world-anchored through S311 UVW.
            dx=(cx-128)/128*0.77*depth
            dy=(cy-96)/96*0.59*depth
            advected=ndi.shift(lobe,shift=(dy,dx),order=1,mode='constant',prefilter=False)
            envelope=max(0,1-(depth-0.30)/(reach+0.7))**1.45
            # Irregular lower fragments from sampled source detail instead of
            # a Gaussian cap or per-XY bottom-height threshold.
            density=advected*footprint*(gain*envelope)
            fragment=np.maximum(fragment,density)
        # The first extra slices near the base should not leap to 4x the
        # original base density as S310 did. Gate by original source columns.
        # More independent accessory material is allowed several levels below.
        join_t=np.clip(depth/3.0,0,1)
        mat=(connected+fragment*(0.28+0.72*join_t))*support_gate
        output[layer]=np.clip(mat,0,1)
        low_mass.append(float(output[layer].sum()))
    result=output.astype('<f2')
    assert np.array_equal(result[8:],a[8:])
    assert np.array_equal(result[7],a[8])
    # Boundary guard, original 24 layers and all original source identities
    # remain unchanged. Natural separate pannus is permitted but no extruded
    # xy texture-wall at atlas limits.
    boundary=float(max(result[:,:,0].max(),result[:,:,-1].max(),result[:,0,:].max(),result[:,-1,:].max()))
    assert boundary<0.018, boundary
    for z in range(1,7):
        # Against pathological detached flat banks: no new nonzero material
        # where original 3D source lacks ANY overhead condensate support.
        assert np.all(result[z][support_gate<1e-6]<1e-3)
    metrics={'root_centers':[{'value':float(v),'x':int(x),'y':int(y)} for v,x,y in peaks],
             's310_low_mass':[round(float(a[z].sum()),3) for z in range(8)],
             's312_low_mass':[round(float(result[z].astype('f4').sum()),3) for z in range(8)],
             'z7_to_original_base_Linf':float(np.max(np.abs(result[7].astype('f4')-result[8].astype('f4')))),
             'max_horizontal_boundary_density':boundary,
             'original_24_slices_byte_identical':True,
             'source_base_layer_kept_as_continuity_condition':True}
    return result, metrics

ledger=[]
for path in sorted(INPUT.glob('frame_*.r16f')):
    a=np.fromfile(path,'<f2').reshape(32,192,256)
    b,m=create(a)
    p=OUTPUT/path.name
    p.write_bytes(b.tobytes())
    assert len(p.read_bytes())==32*192*256*2
    info={'name':p.name,'source_sha256':hashlib.sha256(path.read_bytes()).hexdigest(),
          'output_sha256':hashlib.sha256(p.read_bytes()).hexdigest(),**m}
    ledger.append(info)
    print(p.name,'S310 masses',round(sum(info['s310_low_mass']),1),'S312',round(sum(info['s312_low_mass']),1),'seam',info['z7_to_original_base_Linf'],'roots',len(info['root_centers']))
rec={'version':'S312','base':'S311 8.5.7-dev.201',
 'status':'PRIVATE OFF by default, NOT visually approved',
 'method':'source-driven ragged pannus with explicit source-base continuity, no column clipping',
 'preserves':'Original upper 24 slices EXACT; S311 world mapping/optics unchanged',
 'frames':ledger}
(ROOT/'research/S312_SOURCE_PANNUS_8_FRAME_METRICS.json').write_text(json.dumps(rec,indent=2)+'\n')
