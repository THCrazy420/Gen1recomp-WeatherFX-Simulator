"""S317 ordered-ray budget topology: regression without real GPU claims."""
import numpy as np

def portions(lo,hi,seam,positive,n=64):
    coreN=n; frac=(seam-lo)/(hi-lo) if positive else (hi-seam)/(hi-lo)
    basal=int(np.clip(np.floor(coreN*frac*1.3+.5),min(8,np.floor(coreN*.35)),coreN-8))
    ends=(lo,seam,hi)
    counts=(basal,coreN-basal) if positive else (coreN-basal,basal)
    edges=[]
    for a,b,count in zip(ends[:-1],ends[1:],counts):
        edges.extend(np.linspace(a,b,int(count)+1)[:-1])
    edges.append(hi)
    return np.asarray(edges),basal

rng=np.random.default_rng(317)
valid=0
for _ in range(15000):
 lo=float(rng.uniform(1,100));hi=lo+float(rng.uniform(10,2000))
 seam=float(rng.uniform(lo+1.e-3,hi-1.e-3))
 positive=bool(rng.integers(0,2))
 n=int(rng.choice([16,20,24,32,48,64,96,128]))
 edges,basal=portions(lo,hi,seam,positive,n)
 assert len(edges)==n+1,(n,len(edges))
 assert abs(edges[0]-lo)<1e-7 and abs(edges[-1]-hi)<1e-7
 assert (np.diff(edges)>0).all()
 assert (abs(edges-seam)<1.e-7).sum()==1
 # Midpoint integral of constant extinction is EXACT with the same ray length;
 # any changed cloud result must be sampling resolution, not opacity gain.
 dt=np.diff(edges)
 assert abs(float(dt.sum())-(hi-lo))<1e-8
 valid+=1
print('S317 constant-medium / seam / ordered-ray-budget PASS',valid,'cases')
