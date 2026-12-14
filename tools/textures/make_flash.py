# Muzzle flame seen from the side: a hot core, side jets and ragged tongues. u runs along the shot.
import numpy as np
from PIL import Image
rng=np.random.default_rng(3)
W,H=256,128
u=(np.arange(W)+.5)/W; v=((np.arange(H)+.5)/H-.5)*2
U,V=np.meshgrid(u,v)
def smooth(n,a,b):
    g=rng.random((b,a)); im=Image.fromarray((g*255).astype('uint8')).resize((W,H),Image.BICUBIC); return np.asarray(im)/255.
n=.5*smooth(0,10,9)+.3*smooth(0,24,16)+.2*smooth(0,60,30)
env=np.interp(U,[0,.05,.22,.5,.8,1],[.16,.5,.8,.62,.3,0])
w=env*(.45+.95*n)
core=np.clip(1-np.abs(V)/np.maximum(w,1e-3),0,1)**.8*np.clip((1-U)*1.6,0,1)
for k in range(6):
    a=rng.uniform(-.5,.5); l=rng.uniform(.55,.95); t=rng.uniform(.03,.07)
    c=a*U**1.3
    core=np.maximum(core,np.clip(1-np.abs(V-c)/(t*(1-U/l).clip(0)+1e-4),0,1)*np.clip(1-U/l,0,1)**.5*.9)
edge=np.clip(np.minimum(V+1,1-V)*8,0,1)*np.clip(U*30,0,1)
a=np.clip(core*edge,0,1)
c=np.stack([np.ones_like(a),.45+.5*a**1.2,.1+.75*a**3],-1)
Image.fromarray((np.dstack([c*a[...,None],a])*255).astype('uint8'),'RGBA').save('D:/ordnance/assets/textures/flash.png')
