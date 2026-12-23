"""Which bones stick out of the skin? Run after body.py and skeleton.py; prints nothing if all is well."""
import os
import bpy
HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".mdl")
import struct,numpy as np,sys
from mathutils.bvhtree import BVHTree
from mathutils import Vector
def load(p):
    f=open(p,'rb').read(); m,n,skin,box=struct.unpack('<4i',f[:16]); o=16
    P=np.frombuffer(f,'<f4',n*3,o).reshape(-1,3); o+=n*12*3; o+=n*16+n*8
    W=np.frombuffer(f,'<f4',n*7,o).reshape(-1,7) if skin else None
    return P,W
S,WS=load(os.path.join(HERE, 'body.mdl')); B,WB=load(os.path.join(HERE, 'skeleton.mdl'))
t=BVHTree.FromPolygons([tuple(p) for p in S],[(i,i+1,i+2) for i in range(0,len(S),3)])
seen=set(); R={}
import math
D=[Vector((math.sqrt(1-z*z)*math.cos(i*2.4),math.sqrt(1-z*z)*math.sin(i*2.4),z)) for i,z in ((i,1-(i+.5)/60) if i%2 else (i,-1+(i+.5)/60) for i in range(120)) if abs(z)<=1]
for p,w in zip(B,WB):
    k=tuple(np.round(p,4))
    if k in seen: continue
    seen.add(k)
    # inside if rays in most directions cross an odd number
    v=Vector([float(x) for x in p])
    out=sum(t.ray_cast(v,d)[0] is None for d in D)
    near=t.find_nearest(v)
    if out>3: R.setdefault((int(w[0]),int(w[3])),[]).append((near[3]*1000,[round(float(x),3) for x in p],out))
for k in sorted(R): print('part',k[0],'shell',k[1],'points out',len(R[k]),'worst %.1f mm at %s'%max(R[k])[:2])
