import json,sys,glob,os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
B='D:/Temp/claude/s/992638834499/scratchpad/sculpt/'
def bg(w,h,M):
    """the floor grid of the viewport"""
    im=Image.new('RGB',(w*2,h*2),(61,61,61)); d=ImageDraw.Draw(im); M=np.array(M)
    def seg(a,b,c,wd):
        P=[]
        for t in np.linspace(0,1,60):
            p=np.array([a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t,0,1]); v=M@p
            P.append(((v[0]/v[3]+1)*w,(1-v[1]/v[3])*h) if v[3]>.1 else None)
        for p,q in zip(P,P[1:]):
            if p and q: d.line([p,q],fill=c,width=wd)
    for i in range(-14,15):
        c=(74,74,74) if i else None
        seg((i,-14),(i,14),c or (92,128,48),2 if i else 3); seg((-14,i),(14,i),c or (138,56,66),2 if i else 3)
    return im.resize((w,h),Image.LANCZOS)
def comp(dirn,rec,tag):
    a=Image.open(f'{B}{dirn}/{tag}_{rec["f"]:04d}.png').convert('RGBA'); w,h=a.size; r=rec[tag]; W=1920 if tag=='w' else 1080; k=w/W
    im=bg(w,h,r['M']).convert('RGBA'); im.alpha_composite(a)
    if 'ring' in r:
        z=3; l=Image.new('RGBA',(w*z,h*z),(255,120,110,0)); d=ImageDraw.Draw(l); q=[(x*k*z,y*k*z) for x,y in r['ring']]
        wd=max(2,round(3.0*k*z)); d.line(q+q[:2],fill=(255,120,110,235),width=wd,joint='curve')
        c=np.array(q).mean(0); x,y=r['dot']; x*=k*z; y*=k*z; t=3.4*k*z; d.ellipse((x-t,y-t,x+t,y+t),fill=(255,235,230,240))
        if r.get('mirror'): x,y=[v*k*z for v in r['mirror']]; t*=1.0; d.ellipse((x-t,y-t,x+t,y+t),fill=(255,120,110,200))
        im.alpha_composite(l.resize((w,h),Image.LANCZOS))
    return im.convert('RGB')
if __name__=='__main__':
    dirn,tag,cols=sys.argv[1],sys.argv[2],int(sys.argv[3]); L=json.load(open(f'{B}{dirn}/log.json')); I=[comp(dirn,r,tag) for r in L]
    w,h=I[0].size; s=float(sys.argv[4]) if len(sys.argv)>4 else 1; w,h=int(w*s),int(h*s); o=Image.new('RGB',(w*cols,h*((len(I)+cols-1)//cols)))
    for i,m in enumerate(I): o.paste(m.resize((w,h)),(i%cols*w,i//cols*h))
    o.save(B+'sheet.png'); print(o.size,len(I))
