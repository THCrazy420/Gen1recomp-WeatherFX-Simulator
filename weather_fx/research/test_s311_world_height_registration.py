#!/usr/bin/env python3
"""Deterministic CPU mirror of wxS288RegisteredUVW for original/extended wind coordinates.
Not a GPU proof. Compare source domain [0,1] and eight added basal layers [-1/3,0)."""
import math, random, json
from pathlib import Path

def smoothstep(a,b,x):
    x=max(0.0,min(1.0,(x-a)/(b-a)))
    return x*x*(3.0-2.0*x)

def registered(wp,original_bottom,original_height,width,length,
               rotation,front_cross,front_dir,shear,phase,center,
               mode):
    delta=(wp[0]-center[0],wp[2]-center[1])
    r=(delta[0]*front_cross[0]+delta[1]*front_cross[1],
       delta[0]*front_dir[0]+delta[1]*front_dir[1])
    cs,sn=math.cos(rotation),math.sin(rotation)
    r=(cs*r[0]-sn*r[1],sn*r[0]+cs*r[1])
    if mode in ('s310','s311'):
        low=original_bottom-original_height/3
        height=original_height*4/3
    else:
        low=original_bottom
        height=original_height
    tex_y=(wp[1]-low)/height
    physical_y=(wp[1]-original_bottom)/original_height
    wind_y=physical_y if mode=='s311' else tex_y
    up=smoothstep(-.08,.88,wind_y)
    ds=(shear[0]*front_cross[0]+shear[1]*front_cross[1],
        shear[0]*front_dir[0]+shear[1]*front_dir[1])
    r=(r[0]-ds[0]*up,r[1]-ds[1]*up)
    eddy=(math.sin(r[0]/max(1,width)*8.5+wind_y*12.3+phase*.34)
       *math.cos(r[1]/max(1,length)*6.1-wind_y*8.2+phase*.23))
    s=.019*(.35+.65*up)*min(width,length)
    r=(r[0]-.72*eddy*s,r[1]+.45*eddy*s)
    uv=(r[0]/(2*width)+.5,.5-r[1]/(2*length),tex_y)
    return uv, wind_y

rng=random.Random(311)
max_xz_error=0.0
max_tex_error=0.0
max_s310_error=0.0
max_wind_error=0.0
n=40000
new_basal=0
for i in range(n):
    H=rng.uniform(120,920); bottom=rng.uniform(40,310)
    physicalY=rng.uniform(-1/3,1) if i%4==0 else rng.uniform(0,1)
    new_basal+=physicalY<0
    wp=(rng.uniform(-2000,2000),bottom+H*physicalY,rng.uniform(-2000,2000))
    center=(rng.uniform(-300,300),rng.uniform(-300,300))
    yaw=rng.uniform(-math.pi,math.pi)
    d=(math.cos(yaw),math.sin(yaw)); cross=(-d[1],d[0])
    width=rng.uniform(300,2100);length=rng.uniform(300,2100)
    shear=(rng.uniform(-300,300),rng.uniform(-300,300)); phase=rng.uniform(0,100)
    extra=(wp,bottom,H,width,length,rng.uniform(-math.pi,math.pi),cross,d,shear,phase,center)
    old,old_y=registered(*extra,'old')
    ext,ext_y=registered(*extra,'s310')
    new,new_y=registered(*extra,'s311')
    max_xz_error=max(max_xz_error,abs(old[0]-new[0]),abs(old[1]-new[1]))
    max_wind_error=max(max_wind_error,abs(old_y-new_y))
    max_tex_error=max(max_tex_error,abs(new[2]-(.75*old[2]+.25)))
    max_s310_error=max(max_s310_error,abs(old[0]-ext[0]),abs(old[1]-ext[1]))
# source center identity, no resampling/voxel count changes
assert max_xz_error<1e-12, max_xz_error
assert max_wind_error<1e-12, max_wind_error
assert max_tex_error<1e-12, max_tex_error
assert max_s310_error>0.001, max_s310_error
root=Path(__file__).resolve().parent
result={'test':'S311 CPU mirror — original physical height preserves wind motion',
    'samples':n,'added_basal_samples':new_basal,
    'max_original_S309_vs_S311_xz_UV_error':max_xz_error,
    'max_original_S309_vs_S311_windY_error':max_wind_error,
    'max_expected_S311_extended_v_texture_mapping_error':max_tex_error,
    'max_old_S310_vs_original_xz_UV_drift':max_s310_error,
    'note':'CPU scalar oracle, NOT native GPU or visually accepted screenshot validation',
    'pass':True}
(root/'S311_WIND_COORDINATE_CPU_ORACLE.json').write_text(json.dumps(result,indent=2)+'\n')
print(json.dumps(result,indent=2))
