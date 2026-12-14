import json,sys,os,math
import numpy as np
from PIL import Image, ImageDraw
B='D:/Temp/claude/s/992638834499/scratchpad/hard/'
COL={'x':(255,80,90),'y':(140,210,50),'z':(70,150,255)}; AX={'x':(1,0,0),'y':(0,1,0),'z':(0,0,1)}
SZ={'w':(1920,1080),'t':(1080,1920)}
def proj(M,p,W,H):
    v=M@np.array([p[0],p[1],p[2],1.0]); return np.array([(v[0]/v[3]+1)/2*W,(1-v[1]/v[3])/2*H]) if v[3]>.05 else None
def cursors(L,t):
    "the hand: follows its goal with a little delay"
    W,H=SZ[t]; out=[]; p=None
    for r in L:
        q=None
        if r['cur']: q=proj(np.array(r[t]),r['cur'][0],W,H)+np.array(r['cur'][1])
        if q is None: out.append(None if p is None else p.copy()); continue
        p=q if p is None else p+(q-p)*.62
        p=np.clip(p,20,[W-40,H-40]); out.append(p.copy())
    return out
ARROW=[(0,0),(0,17),(4,13.2),(6.8,19.4),(9.4,18.2),(6.7,12.3),(12,12.3)]
def draw(a,r,t,cp):
    W,H=SZ[t]; z=2; M=np.array(r[t]); e=np.array(r[t+'e']); l=Image.new('RGBA',(W*z,H*z),(0,0,0,0)); d=ImageDraw.Draw(l)
    P=lambda p: proj(M,p,W,H)
    def ln(p,q,c,w): d.line([tuple(p*z),tuple(q*z)],fill=c,width=max(1,round(w*z)))
    for o in r['ov']:
        if o['k']=='axis':
            v=np.array(AX[o['a']],float); p=np.array(o['p']); pts=[P(p+v*s) for s in np.linspace(-9,9,73)]; pts=[q for q in pts if q is not None and abs(q).max()<9000]
            for a_,b_ in zip(pts,pts[1:]): ln(a_,b_,COL[o['a']]+(190,),2)
        elif o['k']=='dash' and cp is not None:
            p=P(o['p']); v=cp-p; n=np.linalg.norm(v)
            for s in np.arange(0,n,12): ln(p+v*s/n,p+v*min(n,s+6)/n,(20,20,20,230),2.2); 
            for s in np.arange(6,n,12): ln(p+v*s/n,p+v*min(n,s+6)/n,(235,235,235,230),2.2)
        elif o['k']=='gizmo':
            p=P(o['p']); sc=np.linalg.norm(P(np.array(o['p'])+np.array([0,0,.1]))-p)/.1/max(1e-3,math.sqrt(max(.05,1-((e[2]-o['p'][2])/np.linalg.norm(e-np.array(o['p'])))**2)))
            L=84/sc   # arrows have the same length on the screen at any distance
            for k in sorted('xyz',key=lambda k:-np.linalg.norm(np.array(o['p'])+np.array(AX[k])*L-e)):
                q=P(np.array(o['p'])+np.array(AX[k])*L); c=COL[k] if o['hl']!=k else (255,255,255); v=q-p; n=np.linalg.norm(v)
                if n<6: continue
                u=v/n; s=np.array([-u[1],u[0]]); ln(p+u*13,q-u*4,c+(255,),3.2)
                d.polygon([tuple((q+u*13)*z),tuple((q+s*6.5-u*5)*z),tuple((q-s*6.5-u*5)*z)],fill=c+(255,))
            d.ellipse([*(p-12)*z,*(p+12)*z],outline=(240,240,240,230),width=4)
        elif o['k']=='loops':
            for row in o[t]:
                for p0,p1 in zip(row,row[1:]):
                    if p0 and p1: ln(P(p0),P(p1),(255,232,60,255),2.4)
        elif o['k']=='prop':
            p=P(o['p']); f=(e-np.array(o['p'])); f/=np.linalg.norm(f); s=np.cross(f,[0,0,1]); s/=np.linalg.norm(s); rr=np.linalg.norm(P(np.array(o['p'])+s*o['r'])-p)
            d.ellipse([*(p-rr)*z,*(p+rr)*z],outline=(20,20,20,160),width=6); d.ellipse([*(p-rr)*z,*(p+rr)*z],outline=(225,225,225,230),width=3)
    if cp is not None:
        k=r['kind']; q=cp
        if k=='arrow':
            pts=[tuple((q+np.array(v)*1.55)*z) for v in ARROW]; d.polygon(pts,fill=(255,255,255,255)); d.line(pts+pts[:2],fill=(0,0,0,255),width=4,joint='curve')
        elif k=='cross':
            for c,w in (((0,0,0,255),4.6),((255,255,255,255),2)):
                for v in ((1,0),(-1,0),(0,1),(0,-1)): v=np.array(v,float); ln(q+v*(4.5 if w<4 else 3.6),q+v*(15 if w<4 else 16),c,w)
        else:
            p=next((P(o['p']) for o in r['ov'] if 'p' in o),q-np.array([1,0])); u=q-p; u=u/max(1e-6,np.linalg.norm(u)); s=np.array([-u[1],u[0]])
            for c,w,g in (((0,0,0,255),5,1.5),((255,255,255,255),2.2,0)):
                for m in (1,-1):
                    ln(q+u*m*4,q+u*m*16,c,w); d.polygon([tuple((q+u*m*(23+g))*z),tuple((q+u*m*(14-g)+s*(6+g))*z),tuple((q+u*m*(14-g)-s*(6+g))*z)],fill=c)
    im=Image.fromarray(a).convert('RGBA'); im.alpha_composite(l.resize((W,H),Image.LANCZOS)); return im.convert('RGB')
def get(dirn,L,C,i,t): r=L[i]; return draw(np.ascontiguousarray(np.load(f'{B}{dirn}/{t}_{r["f"]:04d}.npy')),r,t,C[i])
if __name__=='__main__':
    dirn,t,f0,f1,st,cols,s=sys.argv[1],sys.argv[2],*map(int,sys.argv[3:7]),float(sys.argv[7]); L=json.load(open(f'{B}{dirn}/log.json')); C=cursors(L,t)
    I=[get(dirn,L,C,i,t) for i in range(f0,min(f1,len(L)),st)]; w,h=int(SZ[t][0]*s),int(SZ[t][1]*s); o=Image.new('RGB',(w*cols,h*((len(I)+cols-1)//cols)))
    for i,m in enumerate(I): o.paste(m.resize((w,h),Image.LANCZOS),(i%cols*w,i//cols*h))
    o.save(B+'sheet.png'); print(o.size,len(I))
