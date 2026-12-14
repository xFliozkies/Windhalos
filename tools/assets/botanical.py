"""Bake Windhalos' original wrap-around bark fields and branch cutouts.
Run with NumPy, SciPy and Pillow installed."""
from pathlib import Path
out=Path(__file__).resolve().parents[2]/"game/canopy"
import math, random
from PIL import Image, ImageDraw
import numpy as np
from scipy.ndimage import map_coordinates
from scipy.spatial import cKDTree
random.seed(45053)
np.random.seed(985)
rng=random.uniform
# Seamless bark relief, hand-tuned for angular striations broken by hairline fissures and sunspots.
size=1024
y,x=np.mgrid[0:size,0:size]/size
def field(w,h,u=x,v=y):
    return map_coordinates(np.random.rand(h,w),[v*h,u*w],order=3,mode="grid-wrap")
u=x + .009*field(21,6) + .024*field(9,4) + .006*field(60,14) + .0018*field(164,65)
v=y + .04*field(12,6) + .009*field(60,14)
def cell(n,m):
    a=np.random.rand(n*m,2)*[n,m]
    return cKDTree(a, boxsize=[n,m]).query(np.dstack([u*n%n,v*m%m]), k=2,workers=3)[0]
def split(n,m):
    d=cell(n,m)
    return d[...,1]-d[...,0]
d=split(23,4)
e=split(40,6)
f=split(97,19)
h=np.clip(d*5,0,1)*.5+np.minimum(e*7,1)*.23+np.minimum(f*9,1)*.08
h+=.12*field(95,9,u,v)+.08*field(290,36,u,v)+.05*field(650,370,u,v)
grain=field(138,30,u,v)
g=.45*field(35,5,u,v)+.15*grain+.27*h+.13*field(10,3)
g+=(field(56,34)>.785)*.065 + (grain>.85)*.06
moss=field(8,5)+.21*field(40,23)+.22*field(170,109)+.25*field(550,435)
Image.fromarray((np.clip(np.dstack([g,h,moss/1.7]),0,1)*255).astype('uint8')).save(out/'sienna.png')

# Fan-shaped acer leaf sprays. R=paint value, G=backlit vein, B=relative distance to twig.
scale=2
tile=512*scale
atlas=Image.new("RGBA",(tile*2,tile*2))
for p in range(4):
    patch=Image.new("RGBA",(tile,tile))
    ink=ImageDraw.Draw(patch)
    def xy(a,b):
        return (round(tile*(.5+a)), round(tile*(.5+b)))
    spots=[]
    groups=[9,12,7,11][p]
    for i in range(groups):
        theta=i*2*math.pi/groups+rng(-.23,.23)
        ra=rng(.235,.365)
        off=rng(-.25,.25)
        line=[]
        for j in range(6):
            t=(j+.08)/6
            b=theta+off*t
            X=math.cos(b)*ra*t
            Y=math.sin(b)*ra*t*.95
            line.append(xy(X,Y))
            if j>0:
                for sign in (-1,1):
                    spots.append((X,Y,b+sign*rng(.42,1.55),t))
        ink.line(line,(64,19,28,255),width=3)
        spots.append((X,Y,b,1.0))
    # Paired lobes, alternating tooth cuts and three painted veins
    leaf=[(0,-.05),(-.22,.13),(-.33,.12),(-.32,.2),(-.55,.33),(-.42,.34),(-.49,.42),(-.245,.368),(-.45,.67),(-.36,.65),(-.43,.873),(-.11,.573),(-.115,.82),(-.077,.8),(0,1.07)]
    for X,Y,a,t in sorted(spots,key=lambda s:s[3]+random.random()*.95):
        L=rng(.09,.164)*min(1,(.47-max(abs(X),abs(Y)))/.14)
        W=rng(.7,1.04)*L
        def pt(x,y):
            return xy(X+math.cos(a)*L*y-math.sin(a)*W*x,Y+math.sin(a)*L*y+math.cos(a)*W*x)
        shade=round(rng(82,192)+t*40)
        b=int(t*255)
        for sign in (-1,1):
            ink.polygon([pt(i*sign,j) for i,j in leaf],(shade+sign*15,52,b,255))
            ink.line([pt(0,.02),pt(.34*sign,.65)],(shade+17,160,b,255),width=scale)
        ink.line([pt(0,-.14),pt(0,.8)],(shade+22,180,b,255),width=scale)
    atlas.paste(patch, ((p%2)*tile,(p//2)*tile))
atlas.resize((1024,1024),Image.Resampling.LANCZOS).save(out/"acer.png")
