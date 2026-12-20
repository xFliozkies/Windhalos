"""Windhalos sound library. Render original waveforms for Godot (no samples)."""
from pathlib import Path
import numpy as np, wave
from scipy.signal import butter,sosfilt
out=Path(__file__).resolve().parents[2]/'game/sound'
sr=24000
R=np.random.default_rng(710)
def clock(sec):return np.arange(int(sr*sec))/sr
def noise(t,f,q=1):
 v=sosfilt(butter(2,[f*q,f*2],btype='band',fs=sr,output='sos'),R.normal(size=len(t)))
 return v/np.std(v)
def write(name,v,loop=False):
 if loop:
  a=np.linspace(0,1,sr)
  v[:sr]=v[:sr]*a+v[-sr:]*(1-a)
  v=v[:-sr]
 else:
  v*=np.clip(np.linspace(5,0,len(v)),0,1)
 with wave.open(str(out/(name+'.wav')),'wb') as w:
  w.setparams((1,2,sr,len(v),'NONE',''))
  w.writeframes((v*30200/max(abs(v))).astype('<i2').tobytes())
t=clock(21)
wind=noise(t,165,.3)*.42+noise(t,620,.55)*.15+noise(t,3400)*.05
write('wind',wind*(.92+.045*np.sin(t*.73)+.035*np.sin(t*1.13)),True)
write('surf',(noise(t,380,.3)+.26*noise(t,2250,.4))*(.67+.33*np.sin(t*2.46+np.sin(t*.85))+.25*np.sin(t*1.56)),True)
write('rain',noise(t,1270,.14)+noise(t,4300,.46)*.8,True)
t=clock(.52)
for name,low,hi,d in [('grass',180,2730,17),('grit',142,1700,24),('wade',320,1340,9)]:
 v=(noise(t,low,.36)+.32*noise(t,hi,.54))*np.exp(-t*d)*np.minimum(1,t*155)
 v+=noise(t,hi)*np.exp(-((t-.133)/.042)**2)*.11
 write(name,v)
for i in range(4):
 t=clock(1.46)
 f=1450+R.random()*1250
 v=sum(np.sin(6.283*t*(f*(1.+j*.086)+np.sin(t*16.8)*48))*np.exp(-((t-.18-j*.268)/.068)**2) for j in range(2+i%3))
 write('bird'+str(i),v)
t=clock(9)
def note(f,ratios,speed):
 return sum(np.sin(t*np.pi*2*f*r)*(np.exp(-t*speed*(1+r*.26))*(1-np.exp(-t*90)))/r for r in ratios)
write('halo',note(196,[.5,1,1.001,1.51,2.02,2.7,3.94,5.1],.45))
write('lyre',note(293.66,[1,1.003,2,3.01,4.005,6],.82))
write('thunder',noise(t,108,.22)*(np.exp(-t*.62)*(.74+.45*np.sin(t*9+np.sin(t*13))))*np.minimum(1,t*12))
