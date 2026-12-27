#!/usr/bin/env python3
"""Small deterministic CPU evaluation of S450R2 vs S451 source math.
This is ONLY a sampled source-geometry sanity check, NOT native graphics QA.
A faithful port of the cited wxHash21, wxNoise2, mode-8 pre-density formula
and new S451 branch, for four representative coverage, phase and source-scale combinations.
"""
import json,numpy as np
F=np.float64
def fract(x):return x-np.floor(x)
def hash21(x,y):
    p=fract(np.stack((x,y,x),axis=-1)*.1031)
    p=p+np.sum(p*np.roll(p,-1,axis=-1)+33.33*p,axis=-1)[...,None]
    return fract((p[...,0]+p[...,1])*p[...,2])
def noise2(x,y):
    ix=np.floor(x);iy=np.floor(y)
    fx=fract(x);fy=fract(y)
    fx=fx*fx*(3.-2.*fx);fy=fy*fy*(3.-2.*fy)
    a=hash21(ix,iy);b=hash21(ix+1.,iy)
    c=hash21(ix,iy+1.);d=hash21(ix+1.,iy+1.)
    return (a+(b-a)*fx)*(1.-fy)+(c+(d-c)*fx)*fy
def smooth(lo,hi,x):
    t=np.clip((x-lo)/(hi-lo),0.,1.)
    return t*t*(3.-2.*t)
qY,qZ,qX=np.meshgrid(np.linspace(-.67,.67,19),np.linspace(-1.03,1.03,67),np.linspace(-1.03,1.03,67),indexing='ij')
checks=[]
for scale,coverage,phase in [(2.7,.57,.04),(2.7,.78,.47),(5.1,.57,.21),(5.1,.82,.63)]:
    px=qX*scale;py=qY*scale;pz=qZ*scale
    ph=phase*6.28318530718+42*.0018
    wx=px*1.2+ph*.021;wz=pz*1.2-ph*.015
    macro=noise2(wx*.48+7.3,wz*.48-4.6)
    cells=noise2(wx*1.77-11,wz*1.77+4.2)
    fine=noise2(wx*3.11+8.,wz*3.11+2.7)
    yz=noise2(py*2.18+3.8,wz*.83+ph*.021)
    xy=noise2(wx*.89-5.3,py*2.13-ph*.012)
    xz=noise2(wx*1.29+17.3,wz*1.29+6.1)
    verticalWarp=(yz+xy-1.)*.13
    y=qY+verticalWarp
    core=1.-smooth(.44*.62,.44*1.26,np.abs(y))
    geom=.47*macro+.40*noise2(wx*.31+wz*.08,wz*.87+py*.34)+.13*fine
    threshold=.44-.22*coverage+.095
    diff=smooth(threshold,threshold+.20,geom)
    span=1.-smooth(.81,.99,np.maximum(np.abs(qX),np.abs(qZ))+(xz-.5)*.12+(xy-.5)*.035)
    substructure=.60+.24*yz+.16*xy
    baseline=np.clip(diff*core*span*substructure*(.95+.16*xz),0.,1.)
    a=wx*.913545+wz*.406737
    b=-wx*.406737+wz*.913545
    bend=.20*(xz-.5)+.12*(xy-.5)+.10*(yz-.5)
    iceX=a*.61+bend
    iceY=b*2.25+py*.38+.26*(yz-.5)
    primary=noise2(iceX+21.7,iceY-8.9)
    secondary=noise2(iceX*.53-11.4,iceY*1.43+17.6)
    fiber=smooth(.36,.67,.72*primary+.28*secondary)
    wet=smooth(.30,.62,.72*macro+.28*cells)
    gain=.87+(1.11-.87)*fiber
    bridge=.045*wet*fiber*core*span
    trial=np.clip(baseline*gain+bridge*(1.-smooth(.13,.43,baseline)),0.,1.)
    mass0=float(np.sum(baseline));mass1=float(np.sum(trial)); ratio=mass1/mass0
    preserved=np.mean((trial>0.08)[baseline>0.08])
    # Very low extras are part of existing wet core, bounded to <=.045 source units
    extras=trial[baseline<.001]
    maxnew=float(np.max(extras))
    assert 0.88 <=ratio<=1.15,(scale,coverage,phase,ratio)
    assert preserved>.90,(scale,coverage,phase,preserved)
    assert maxnew<=.0462,maxnew
    assert np.all((trial>=0)&(trial<=1))
    checks.append({'source_scale':scale,'coverage':coverage,'phase':phase,
      'sample_points':int(baseline.size),'mass_ratio':round(ratio,6),
      'fraction_baseline_dense_voxels_still_dense':round(float(preserved),6),
      'maximum_density_at_parent_below_0p001':round(maxnew,7)})
print(json.dumps({'status':'PASS_SOURCE_MATH_ONLY','evaluated':checks,
    'native_qa':'NOT_RUN','visual_approval':'NOT_GRANTED'},indent=2))
