"""Sola / hand-drafted profiles, sweeps and skinning. Y up, face +Z.
Run from project root with numpy and scipy. Dimensions in mm."""
import numpy as np, struct
from scipy.interpolate import PchipInterpolator
from math import *
from pathlib import Path
out=(Path(__file__).resolve().parents[2]/'game/traveler/sola.bin').open('wb')
groups={}; bones=[]; group='head'; bone='face'
gold='ffca61'; brass='b66830'; ink='231931'; teal='047e81'; sea='09aaa1'; dark='10354a'; linen='fff1c9'; hide='623337'; hair='351e33'; auburn='843939'
def col(c):
 if isinstance(c,str):return np.array(list(bytes.fromhex(c)))/255.
 return np.array(c)
def grid(p,c,weight=None,flip=False,wrap=False):
 p=np.array(p); h,w=p.shape[:2]
 n=np.cross(np.gradient(p,axis=1),np.gradient(p,axis=0))
 if wrap:n[:,0]=n[:,-1]=(n[:,0]+n[:,-1])*.5
 n/=np.maximum(1.e-12,np.linalg.norm(n,axis=-1,keepdims=True))
 if flip:n=-n
 color=np.broadcast_to(col(c),p.shape)
 i=np.arange(h*w).reshape(h,w)[:-1,:-1].ravel()
 tris=np.stack([i,i+w,i+1,i+1,i+w,i+w+1],1)
 if flip:tris=tris[:,::-1]
 if weight is None:weight=bone
 wt=np.zeros((h,w,3))
 if isinstance(weight,str):weight=(weight,weight,0.)
 for k,b in enumerate(weight[:2]):
  if b not in bones:bones.append(b)
  wt[:,:,k]=bones.index(b)
 wt[:,:,2]=np.clip(weight[2],0,1)
 groups.setdefault(group,[]).append((np.concatenate((p*.001,n,color.clip(0,1),wt),2).reshape(-1,12),tris))
def loft(rows,c,n=36,m=0,fn=None,weight=None):
 # rows y, rx, rz, center z, center x
 rows=np.array([list(r)+[0]*(5-len(r)) for r in rows])
 if m:rows=PchipInterpolator(np.arange(len(rows)),rows)(np.linspace(0,len(rows)-1,m))
 y,a,b,z,x=rows.T[:,:,None]; t=np.linspace(-pi,pi,n+1)[None,:]
 p=np.stack([x+a*np.sin(t),y+0*t,z+b*np.cos(t)],2)
 colors=np.broadcast_to(col(c),p.shape).copy()
 if fn:fn(p,colors,t)
 grid(p,colors,weight(p) if callable(weight) else weight,wrap=True)
def oval(o,r,c,n=24,weight=None):
 x,y,z=o; a,b,d=r
 loft([(y+b*sin(t),a*cos(t),d*cos(t),z,x) for t in np.linspace(-1.569,1.569,n//2+1)],c,n,weight=weight)
def cord(path,r,c,sides=10,steps=0,weight=None,ratio=1,ripple=0):
 q=np.array(path,float)
 r=np.broadcast_to(r,len(q))
 if steps:
  u=np.linspace(0,len(q)-1,steps)
  r=PchipInterpolator(np.arange(len(q)),r)(u)
  q=PchipInterpolator(np.arange(len(q)),q)(u)
 v=np.gradient(q,axis=0); v/=np.linalg.norm(v,axis=1)[:,None]
 a=np.eye(3)[abs(v[0]).argmin()]
 t=np.linspace(0,tau,sides+1)[:,None]; p=[]
 for j,d in enumerate(v):
  a=a-d*a.dot(d); a/=np.linalg.norm(a)
  p.append(q[j]+r[j]*(1+ripple*np.sin(t*5+j*.2))*(np.sin(t)*a+ratio*np.cos(t)*np.cross(a,d)))
 p=np.array(p)
 grid(p,col(c)*(1+ripple*2*np.cos(t[None,:,:]*5+np.arange(len(p))[:,None,None]*.2)),weight,wrap=True)
def ring(o,r,w,c):
 cord([np.array(o)+np.array([sin(a),cos(a),0])*r for a in np.linspace(0,tau,41)],w,c)
def gem(x,y,z,r,c):
 loft([(y-r*1.45,.3,.3,z,x),(y,r,r*.52,z,x),(y+r*1.45,.3,.3,z,x)],c,4)
def band(y,a,b,z,x,h,c):
 loft([(y-h*.5,a-3,b-3,z,x),(y-h*.39,a,b,z,x),(y+h*.39,a,b,z,x),(y+h*.5,a-3,b-3,z,x)],c)
skin='ce7956'
profile=np.array([[1473,2,3,56],[1480,24,25,47],[1496,44,54,19],[1520,64,74,1],[1552,80,86,-4],[1580,84,91,-8],[1610,85,94,-10],[1650,83,93,-12],[1680,71,80,-12],[1702,42,42,-12],[1710,1,1,-10]])
prof=PchipInterpolator(profile[:,0],profile[:,1:])
def ga(x,y,a,b):return np.exp(-(x/a)**2-(y/b)**2)
def sculpt(x,y):
 u=abs(x)
 return 7*ga(u-48,y-1552,23,17)-7*ga(u-36,y-1581,26,16)+5*ga(u-33,y-1602,26,9)+14*ga(x,y-1561,10,28)+13*ga(x,y-1542,13,10)+8*ga(u-11,y-1539,7,5)+7*ga(x,y-1517,26,13)+3*ga(x,y-1490,20,9)
def face(x,y):
 a,b,z=np.moveaxis(prof(y),-1,0)
 return z+b*np.sqrt(np.maximum(0,1-(x/a)**2))+sculpt(x,y)
def paint(p,c,t):
 x,y,z=np.moveaxis(p,-1,0); u=abs(x)
 z+=sculpt(x,y)*np.clip(np.cos(t)*2,0,1)
 c*=1-.21*ga(u-34,y-1586,29,14)[:,:,None]
 c+=ga(u-49,y-1550,23,14)[:,:,None]*[.09,-.08,-.045]
 c+=ga(x,y-1594,55,90)[:,:,None]*[.105,.114,.078]
loft(profile,skin,180,128,paint)
for s in [-1,1]:
 oval((s*82,1554,-9),(15,26,15),skin)
 oval((s*88,1554,1),(8,16,6),'9a4941')
 ring((s*91,1528,6),12,2.6,gold);gem(s*91,1508,6,6,sea)
 oval((s*9,1537,face(9,1537)),(3.7,1.4,1.3),'6b3032')
 # almond sockets with gradient irises and two catch lights
 u,v=np.meshgrid(np.linspace(-1,1,81),np.linspace(0,1,32))
 x=(36+21*u)*s; base=1575+1.65*u
 y=base+(v*17-6)*(1-u*u)**.8
 z=face(x,y)+1.1+6*(1-u*u)*np.sin(v*pi)
 dx=x-34*s; dy=y-1578
 d=np.hypot(dx,dy); c=col('fff0dc')*(1-.4*v[:,:,None]**3)
 c[d<11.5]=col(ink)
 t=(d<9.8); c[t]=col('b9632c')-dy[t,None]*[.041,.024,.008]
 c[d<5.7]=col('201528')
 c[np.hypot(dx+4,dy-4)<2.5]=1
 c[np.hypot(dx-5,dy+5)<1.16]=col('ffeb89')
 grid(np.stack([x,y,z],2),c,'blink',s<0)
 for j in [0,-1]:
  pts=np.stack([x[j],y[j],z[j]],1)
  if j:pts=np.vstack((pts,[s*64,1580,face(64,1580)+1]))
  cord(pts,np.linspace(.45,1.45 if j else .58,len(pts))+(np.sin(np.linspace(0,pi,len(pts)))*(1.14 if j else .11)),ink,7,weight='blink')
 pts=[(s*a,b,face(a,b)+1.8) for a,b in [(14,1600),(25,1603),(42,1605),(53,1604),(66,1597)]]
 cord(pts,[1,3.3,3.6,2.6,.24],hair,10,20)
 for j in range(7):
  x=s*(29+j*5); y=1557+4*sin(j*4.2)
  oval((x,y,face(x,y)),(.69,.73,.7),'9f5043',8)
# bowed lips
x,v=np.meshgrid(np.linspace(-23,23,48),np.linspace(-1,1,18))
y=1516+.004*x*x+v*(6-abs(x)*.25)*(1-.32*np.exp(-(x/4)**2))
z=face(x,y)+.8+3.5*(1-v*v)*(1-(x/23)**2)
grid(np.stack([x,y,z],2),np.where((v>0)[:,:,None],col('a74243'),col('e17469')))
cord([(a,1516+.004*a*a,face(a,1516+.004*a*a)+1+3.5*(1-(a/23)**2)) for a in range(-23,24)],.83,'642539',8)
# hair shell, swept bun, scalloped locks
def cap(p,c,t):
 p[:,:,1]-=(1-np.cos(t))*68*np.linspace(1,0,len(p))[:,None]
 c*=.84+.11*np.cos(18*t[:,:,None])+.09*np.sin(37*t[:,:,None])
loft([(1627,84,91,-11),(1643,99,109,-14),(1681,91,101,-19),(1717,60,73,-30),(1735,2,4,-37)],hair,96,32,cap)
for i in range(26):
 t=i*tau/26; x=sin(t); z=cos(t)
 cord([(x*82,1628-58*(1-z),z*85-10),(x*93,1656-43*(1-z),z*105-17),(x*81,1700-29*(1-z),z*78-44),(x*44,1711,z*34-84),(0,1706,-102)],[5,17,22,18,3],['492439','512539','61293b'][i%3],16,23,ripple=.085)
oval((0,1718,-107),(49,36,42),brass)
band(1727,53,48,-105,0,12,gold)
bone='knot'
for i in range(13):
 t=tau*i/13
 cord([(0,1720,-105),(sin(t)*48,1752,-109+cos(t)*38),(sin(t+.5)*57,1796,-111+cos(t+.5)*48),(sin(t+1)*27,1825,-105+cos(t+1)*28),(0,1814,-103)],[8,23,24,17,8],['432138','60263a','782e38'][i%3],16,20,ripple=.1)
bone='face'
for s in [-1,1]:
 for i in range(4):
  cord([(s*28,1723-i*8,-11),(s*(48-i*19),1690-i*6,74),(s*(71-i*9),1640-i*4,69+i*6),(s*87,1598-i*8,27+i*6),(s*(86-i),1565-i*10,25+i*5),(s*(91+i*2),1544-i*11,36+i*6)],[7,19,14,10,6,.14],['49243b','642c40','53253a','7b303b'][i],18,32,ripple=.066)
cord([(-81,1621,39),(-64,1628,73),(0,1621,103),(66,1628,73),(81,1621,39)],2.1,gold,10,32)
gem(0,1621,104,9,gold);gem(0,1621,109,5,sea)
# Hide the neck with the head in first person, but keep its torso weights.
bone='torso'
loft([(1345,79,66),(1413,52,49),(1472,43,43,-5),(1522,45,44,-7)],skin,36,20)
group='cloth'
def folds(p,c,t):
 f=np.cos(t*12+p[:,:,1]*.009)+.46*np.sin(19*t)
 p[:,:,2]+=f*3
 c*=.94+.061*f[:,:,None]
loft([(883,158,120),(957,161,113),(1050,120,90),(1110,127,95),(1190,147,101,7),(1268,172,132,14),(1304,182,122,9),(1358,196,85),(1396,110,65),(1414,51,49)],linen,72,44,folds)
for y,r,h,c in [(887,164,14,gold),(903,164,19,teal),(919,164,6,brass)]:band(y,r,126,0,0,h,c)
for s in [-1,1]:
 cord([(s*149,1366,-48),(s*132,1320,-99),(0,1190,-108),(-s*94,1056,-82)],17,hide,12,32)
 ring((s*100,1324,-142),37,8,brass)
 ring((s*100,1324,-148),29,4,gold)
ring((0,1190,-129),48,6,gold)
gem(0,1190,-130,27,gold);gem(0,1190,-144,19,sea)
band(1030,136,104,0,0,87,hide)
for y in (996,1058):band(y,140,107,0,0,5,gold)
for s in [-1,1]:
 cord([(s*151,1360,-54),(s*151,1375,14),(s*128,1311,95),(s*92,1260,132),(s*50,1176,110),(0,1048,93)],[20,20,20,21,19,16],hide,12,40,ratio=.43)
 ring((s*98,1260,140),20,5,gold)
 gem(s*98,1260,141,10,sea)
# split riding coat
for s in [-1,1]:
 t,v=np.meshgrid(np.linspace(.52,3.10,48),np.linspace(0,1,38))
 y=988-v*(265-79*np.sin(t)-41*np.cos(t)+55*np.sin(t*3)**2)
 x=s*np.sin(t)*(155+101*v+9*np.cos(12*t))
 z=np.cos(t)*(123+77*v+12*v*np.sin(11*t))-67*v**2
 c=col(teal)*(1+.18*np.sin(t*11)[:,:,None]-.28*v[:,:,None])
 c[(v>.88)&(v<.98)]=col(sea);c[(v>.93)&(v<.96)|(v>.98)|(t<.59)]=col(gold)
 grid(np.stack([x,y,z],2),c,('torso','tail',v*v),s>0)
# draped collar
def mantle(p,c,t):
 y=p[:,:,1]
 y-=64*np.clip(np.cos(t),0,1)**4*np.clip((1420-y)/86,0,1)
 folds(p,c,t)
 c[:2]=col(gold);c[3:5]=col(sea);c[6]=col(gold)
loft([(1300,289,154),(1347,264,143),(1386,180,94),(1400,121,82),(1419,107,79),(1452,88,73),(1438,56,53)],teal,84,38,mantle)
ring((0,1275,148),30,5,gold);gem(0,1275,153,15,sea)
loft([(1182,26,26,136),(1192,29,29,136),(1200,21,21,136),(1224,15,15,136),(1231,2,2,136)],gold)
oval((0,1180,136),(9,9,9),brass)
gem(0,1030,108,26,gold);gem(0,1030,121,16,teal)
# satchel
for y,h,a,b,x,z,c in [(957,171,71,102,161,-28,hide),(992,80,74,104,162,-28,'a65231'),(961,9,75,106,162,-28,gold)]:
 band(y,a,b,z,x,h,c)
oval((233,962,-29),(8,15,15),gold)
for s in [-1,1]:
 x=94*s; side=str(s)
 bone='leg'+side
 def knee(p):return bone,'shin'+side,(548-p[:,:,1])/93
 loft([(388,48,46,-2,x),(468,59,62,8,x),(513,64,69,11,x),(541,62,63,6,x),(705,86,88,0,x),(855,96,111,-7,x),(936,90,102,-8,x),(980,61,72,0,x)],dark,40,40,folds,knee)
 bone='shin'+side
 loft([(55,46,57,0,x),(103,50,55,0,x),(121,54,59,0,x),(142,46,48,0,x),(279,61,66,-12,x),(350,59,62,-7,x),(398,65,69,-3,x),(408,63,65,-3,x)],hide,40,36,folds)
 for y,r,z,h,c in [(135,55,0,16,brass),(326,64,-7,17,brass),(382,68,-3,41,'914438'),(401,71,-3,7,gold)]:
  band(y,r,r+5,z,x,h,c)
 gem(x,376,71,17,gold)
 bone='foot'+side
 loft([(4,59,132,64,x),(24,62,133,64,x),(49,60,130,64,x),(67,54,108,46,x),(100,49,68,9,x),(132,47,47,0,x)],hide,40,32)
 band(14,64,136,63,x,24,ink)
 band(27,63,135,63,x,6,brass)
 for i in range(3):
  cord([(x-48,48,79+i*23),(x,88-i*8,83+i*23),(x+48,48,79+i*23)],5,brass,8,14)
 bone='arm'+side
 x=s*211
 def elbow(p):return bone,'fore'+side,(1110-p[:,:,1])/110
 loft([(902,40,43,0,x),(1010,55,54,0,x),(1062,57,60,0,x),(1096,64,65,0,x),(1125,61,63,0,x),(1222,76,78,0,x),(1305,79,83,0,x),(1341,68,66,0,x),(1368,20,26,0,x)],linen,44,44,folds,elbow)
 band(1230,85,88,0,x,44,teal)
 band(1211,86,88,0,x,6,gold)
 bone='fore'+side
 loft([(766,32,33,0,x),(819,37,39,0,x),(919,47,54,0,x),(973,58,61,0,x),(991,55,59,0,x)],hide)
 for y,a,h,c in [(980,64,28,brass),(990,65,5,gold),(811,44,56,teal),(830,46,6,gold),(786,45,5,gold)]:band(y,a,a+4,0,x,h,c)
 for j in range(3):gem(x+s*(45+j*4),858+j*33,0,10,gold)
 bone='hand'+side
 loft([(695,17,32,0,x),(712,23,43,0,x),(750,22,41,0,x),(796,28,31,0,x),(810,21,28,0,x)],hide,24,22)
 band(716,26,46,0,x,9,brass)
 gem(x+s*24,746,0,10,gold)
 for j in range(4):
  z=30-j*20; h=[69,78,73,59][j]
  cord([(x,724,z),(x+s*3,689,z),(x-s*6,700-h*.65,z*1.05),(x-s*18,702-h,z*1.07),(x-s*21,700-h,z*1.07)],[11,10,9,8,2],'7e4036',12,19,('hand'+side,'grip'+side,np.linspace(0,1,19)[:,None]))
 cord([(x,757,14),(x-s*16,736,46),(x-s*26,710,51),(x-s*30,692,43)],[21,16,12,3],'894531',12,15)
def word(n):out.write(struct.pack('<I',n))
def name(n):word(len(n));out.write(n.encode())
word(len(bones))
for b in bones:name(b)
word(len(groups))
for k,g in groups.items():
 name(k); v=[]; ix=[]; num=0
 for a,b in g:v.append(a);ix.append(b+num);num+=len(a)
 word(num);np.concatenate(v).astype('<f').tofile(out)
 i=np.concatenate(ix);word(i.size);i.astype('<i').tofile(out)
 print(k,num,len(i)*2)
