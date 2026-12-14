"""Sculpt jointed outcrops from intersecting cut planes. Bake two resolutions."""
from pathlib import Path
import numpy as np
from scipy.spatial import ConvexHull, HalfspaceIntersection
from scipy.ndimage import map_coordinates
from PIL import Image
out=Path(__file__).resolve().parents[2]/'game/stone'
rng=np.random.default_rng(1248)
N=1024
y,x=np.mgrid[:N,:N]/N
def field(w,h=None,u=x,v=y):
    if not h:h=w
    return map_coordinates(rng.standard_normal((h,w)),[v*h,u*w],mode='grid-wrap')
f=field(5)*.018+field(13)*.005+field(45)*.0017
a=sum(field(2**i)*.68**(i-2) for i in range(2,10))
b=sum(field(2**i,2**(i+2),x+f,y+f)*.82**(i-2) for i in range(2,9))
c=field(39,73,x+f,y+f)*.5+field(101,117)*.4+field(280)*.26
d=field(7)*.6+field(20)*.38+field(49)*.19+field(114)*.16+field(271)*.15+field(511)*.1
Image.fromarray(np.clip(np.stack([a*.18,b*.135,c*.23,d*.26],2)*255+128,0,255).astype('uint8')).save(out/'gesso.png')
def rock(rng,lod):
    planes=[]
    twist=rng.uniform(-.35,.35)
    for yy,num in [(0,8),(.74,6),(1.7,4),(-.8,6)]:
        for i in range(num):
            angle=(i+rng.random()*.55)*np.pi*2/num
            n=np.array([np.cos(angle),yy+rng.uniform(-.23,.23),np.sin(angle)])
            planes.append([*(n/np.linalg.norm(n)),-rng.uniform(.79,1.15)])
    planes.extend([[twist,1,.06,-.81],[0,-1,0,-.79]])
    pts=HalfspaceIntersection(np.array(planes),np.zeros(3)).intersections
    if not lod:
        # Rounded and chipped edges
        offsets=np.concatenate([np.eye(3),-np.eye(3),np.array(np.meshgrid(*[[-.58,.58]]*3)).reshape(3,-1).T])
        pts=np.vstack([pts+p*.054 for p in offsets])
        hull=ConvexHull(pts)
        pts=pts[hull.vertices]+rng.normal(0,.008,(len(hull.vertices),3))
    hull=ConvexHull(pts)
    tri=pts[hull.simplices]
    norms=hull.equations[:,:3]
    rev=np.sum(np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0])*norms,axis=1)>0
    tri[rev]=tri[rev,::-1]
    n=norms[:,None,:]*.83+tri*.17
    return tri,n/np.linalg.norm(n,axis=2,keepdims=True)
for i in range(12):
    for lod in range(2):
        rng=np.random.default_rng(532+i)
        verts=[]
        cliff=i>=8
        for j in range([1,3,5,2][i%4]+int(cliff)*6):
            angle=j*2.4
            s=1 if j==0 else rng.uniform(.24,.65)
            scale=np.array([1, rng.uniform(1.35,2.8) if cliff else rng.uniform(.5,.99),rng.uniform(.64,.93)])*s
            origin=np.array([np.cos(angle),.0,np.sin(angle)])*(0 if not j else rng.uniform(.67,1.07))
            origin[1]=scale[1]*(.29 if cliff else .09)
            t,n=rock(np.random.default_rng(i*317+j),lod)
            n/=scale
            verts.append(np.concatenate([t*scale+origin,n/np.linalg.norm(n,axis=2,keepdims=True)],axis=2))
        np.vstack(verts).astype('float32').tofile(out/f'crag{i}_{lod}.bin')
