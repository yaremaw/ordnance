def mark(n): P(n,F[0])
def dome(t,a):
    s=(1.0-min(1.0,t)**2.15)**(1/2.15); s*=1.0-0.035*max(0.0,0.14-t)/0.14; c,n=math.cos(a),math.sin(a)
    return (1.25*s*math.copysign(abs(c)**0.96,c),.35+(1.40 if n>0 else 1.34)*s*n-0.16*t,1.53+.8*t)
TT=(0.0,0.07,0.16,0.28,0.42,0.56,0.70,0.82,0.91,0.965); N=40; Z0,Z1=1.53,1.53+.8*.965; C=(0,.35)
DOME=[[dome(t,2*math.pi*i/N) for i in range(N)] for t in TT]
rest(5,(.9,1.0,2.0),(80,60))
# ---- a cylinder, scaled to the ring
c0=Vector((0,.35,1.9))
for r,z0,z1 in ((1.0,1.0,2.8),(1.0,1.0,2.8)): rings('dome',[circ(C,r,z0,N),circ(C,r,z1,N)],'all'); frame((c0,(150,40)),(),'cross')
for k in (.3,.75,1.1,1.0,1.0): r=1+.22*k; rings('dome',[circ(C,r,1.0+.53*k,N),circ(C,r,2.8-(2.8-Z1)*k,N)],'all'); frame((c0,(150+70*k,40+20*k)),[dash(c0)],'scale')
# ---- loop cuts: the wheel adds them
E=lambda n:[Z0+(Z1-Z0)*i/(n+1) for i in range(n+2)]
for n in (1,1,2,4,6,8,8):
    rings('dome',[circ(C,1.22,Z0,N),circ(C,1.22,Z1,N)]); frame((Vector((.86,1.21,1.9)),(0,0)),[dict(k='loops',z=E(n)[1:-1],c=C,r=1.223)],'cross')
S1=[circ(C,1.22,z,N) for z in E(8)]
for _ in range(2): rings('dome',S1,('ring',*range(1,9))); frame((Vector((.86,1.21,1.9)),(8,6)),(),'cross')
# ---- the top scaled in with proportional editing: too far, then back
rs=lambda k:1.25*(1-(k/9*.93)**2.1)**(1/2.0); S2=[circ(C,rs(k),z,N) for k,z in enumerate(E(8))]
top=Vector((0,.35,Z1)); rings('dome',S1,'cap'); rest(3,top,(60,-10)); 
for u in (0,.2,.45,.75,1.0,1.18,1.25,1.25,1.12,.98,1.0): rings('dome',[mix(a,b,u) for a,b in zip(S1,S2)],'cap'); frame((top,(230-120*u,30)),[dash(top),dict(k='prop',p=list(top),r=1.45)],'scale')
mark('prop')
turn(62,14,4.6,(0,.35,1.85),4,(top,(120,30)))
# ---- every ring to its place
S3=[circ(C,1.25*(1-t**2.15)**(1/2.15),1.53+.8*t,N) for t in TT]; cur=[list(r) for r in S2]
for i in (9,8,7,6,4,3,2,1):
    p=Vector((0,.35,S2[i][0][2])); r=S2[i][0][0]
    for k in ((0,.6,1.0) if i in (9,8,7) else (.3,1.0)):
        cur[i]=mix(S2[i],S3[i],k); rings('dome',cur,'cap' if i==9 else ('ring',i)); frame((p+Vector((r*.5,r*.86,0)),(30+14*k,10)),[dash(p)],'scale')
cur=S3; mark('rings')
# ---- stretched along the hull, seen from above
turn(20,52,5.0,(0,.45,1.7),4,(top,(100,20)))
for k in (.25,.7,1.15,1.1,1.0,1.0): rings('dome',[mix(a,b,k) for a,b in zip(S3,DOME)],'all'); frame((c0,(-150-40*k,40+20*k)),[axis(c0,'y')],'scale')
rings('dome',DOME,None); rest(2,c0,(120,60))
rings('dome',DOME,None,smooth=True,edit=False); rest(2); only([]); D['dome'].hide_set(True); show(T(0)); mark('dome')
# ---- the commander's hatch: a circle, extruded and inset
X=(-.46,.05); top=1.53+.8*.965; n=24
turn(118,48,2.9,(-.30,.2,2.2),6,(Vector((X[0],X[1],2.35)),(60,20)))
B=[circ(X,.43,top-.18,n)]; pc=Vector((X[0],X[1],top))
for k in (0,.7,1.0): rings('cup',[circ(X,.62-.19*k,top+.03,n)],'all',cap=(False,True)); frame((pc,(200-60*k,30)),[dash(pc)],'scale')
def ext(r0,z0,r1,z1,ks=(.4,1.08,1.0)):
    for k in ks: rings('cup',B+[circ(X,r0,z0+(z1-z0)*k,n)],'cap',cap=(False,True)); frame((Vector((X[0],X[1],z0+(z1-z0)*k)),(24,-26)),[axis(pc,'z')],'cross')
    if abs(r1-r0)>1e-4:
        for k in (.6,1.0): rings('cup',B+[circ(X,r0+(r1-r0)*k,z1,n)],'cap',cap=(False,True)); frame((Vector((X[0],X[1],z1)),(120-30*k,20)),[dash((X[0],X[1],z1))],'scale')
    B.append(circ(X,r1,z1,n))
def inset(r0,r1,z):
    for k in (.5,1.0): rings('cup',B+[circ(X,r0+(r1-r0)*k,z,n)],'cap',cap=(False,True)); frame((Vector((X[0],X[1],z)),(130-40*k,30)),[dash((X[0],X[1],z))],'scale')
    B.append(circ(X,r1,z,n))
ext(.43,top-.18,.385,top+.035,(.3,.8,1.2,1.0)); inset(.385,.35,top+.035); ext(.35,top+.035,.33,top+.11); inset(.33,.27,top+.11); ext(.27,top+.11,.25,top+.14,(.6,1.0))
rings('cup',B,None,cap=(False,True)); rest(2,pc,(90,40)); only([]); D['cup'].hide_set(True); show(T(3,14,24)); rest(2); mark('cupola')
# bolts: one, then spun around
bolts=sorted(T(*range(77,89)),key=lambda q:math.atan2(CEN[q][1]-X[1],CEN[q][0]-X[0])); place(bolts[:1],(.25,.12,.10),(3,3,3),(0,.7,1),'G','x',0)
for k in (3,5,8,12): show(bolts[:k]); only(bolts[:k]); frame((pc,(110,20)),[dash(pc)],'arrow')
place(T(113,115,121,26,29),(0,0,.2),ks=(0,.8,1.1,1),ax='z',hold=0)
for q,g in (((34,119),(0,.3,0)),((32,118),(-.15,0,0)),((31,112),(.30,0,0))): place(T(*q),g,(1,1,1) if q[0]!=34 else (1.5,3,1.5),(0,.6,1.0) if q[0]!=34 else (0,.4,.8,1.1,1),'G','y' if q[0]==34 else 'x',0)
only([]); rest(3); mark('periscopes')
# ---- copied over for the loader; too far forward first
turn(84,50,3.3,(0,.2,2.2),4,(pc,(60,20)))
cp=[]
for q in (3,14,24): o=D['turret_%02d'%q].copy(); o.name='copy%d'%q; sc.collection.objects.link(o); cp.append(o.name); CEN[o.name]=CEN['turret_%02d'%q]
def mv(x,y,s=1.0,ov=None,kd='arrow',off=(74,10)):
    only(cp); p=pc+Vector((x,y,0)); M=Matrix.Translation(p)@Matrix.Diagonal((s,s,1 if s==1 else .97,1))@Matrix.Translation(-pc)
    for q in cp: D[q].matrix_world=M
    frame((p,off),ov or [axis(p,'x'),giz(p,'x')],kd)
for k in (.2,.55,.9,1.04,1.0): mv(.92*k,0)
for y in (.14,.30,.30): mv(.92,y,ov=[axis(pc+Vector((.92,y,0)),'y')],off=(-50,30))
for y in (0,0,.05,.08): mv(.92,y,ov=[axis(pc+Vector((.92,y,0)),'y')],off=(-50,30))
for s in (.97,.91,.92): mv(.92,.08,s,[dash(pc+Vector((.92,.08,0)))],'scale',(120*s,30))
only([]); [D[q].hide_set(True) for q in cp]; show(T(11,25)); place(T(114,117,120,27,28),(0,0,.2),ks=(0,.8,1),ax='z',hold=0); only([]); rest(3); mark('loader')
# ---- gun mount, lamp, sight
place(T(75),(0,.0,-.2),(1,1,.15),(.1,.6,1.1,1),'S',hold=0); place(T(73),(.0,0,.25),ks=(0,.7,1),ax='z',hold=0); place(T(35,37),(0,.35,0),(2.2,1,1),(0,.5,1.1,1),ax='y',hold=0); place(T(74),(0,.5,0),ks=(0,.6,1),ax='y')
place(T(76),(0,0,-.1),(1,1,.2),(.2,1),'S',hold=0); place(T(1,30,36),(0,.5,.12),(.5,.5,.5),(0,.4,.8,1.1,1),ax='y',hold=0); place(T(33,116),(.0,.2,.3),(1.6,1.6,1.6),(0,.5,1.05,1),ax='z',hold=0); only([]); rest(2); mark('lamp')
turn(104,24,3.6,(0,.75,1.95),4)
place(T(68,70),(-.1,.45,.0),ks=(0,.5,1.1,1),ax='y',hold=0); place(T(69,72),(.1,.4,0),ks=(0,.6,1),ax='y',hold=0)
# search light on the gun
place(['barrel_16','barrel_03'],(0,0,.25),ks=(0,.6,1),ax='z',hold=0); place(['barrel_04','barrel_05','barrel_17','barrel_18','barrel_19'],(0,0,.3),ks=(0,.7,1),ax='z',hold=0)
place(['barrel_02','barrel_06','barrel_13'],(.25,.6,.1),(.45,.45,.45),(0,.25,.6,.95,1.08,1),ax='y'); only([]); rest(3); mark('search light')
place(T(8,91,99),(.2,.2,0),ks=(0,.8,1),ax='x',hold=0); show(T(10,100,103)); only(T(10,100,103)); rest(1)
# ---- rails on the sides, drawn piece by piece
turn(22,26,3.5,(.2,.3,1.95),5)
rr=sorted(pick((.9,2),(-.4,1.1),(1.94,1.99)),key=lambda q:CEN[q][1])
for k in range(3,len(rr)+3,3): show(rr[:k]); only(rr[:k]); e=Vector(CEN[rr[min(k,len(rr))-1]]); frame((e,(6,4)),(),'cross')
show(pick((-2,-.9),(-.4,1.1),(1.94,1.99))); rest(2); mark('rails')
# ---- handles all around the back
only([]); turn(-58,27,4.1,(0,.05,1.86),6); rest(1)
hs=pick((-2,2),(-1.2,0),(1.76,1.80))+pick((-2,2),(-1,0),(2.03,2.07)); hs=[q for q in hs if len(D[q].data.vertices) in (16,88)]
grp={}
for q in hs: c=CEN[q]; grp.setdefault((c[2]>1.9,round(math.degrees(math.atan2(c[1]-.3,c[0]))/ (18 if c[2]<1.9 else 22))),[]).append(q)
G=sorted(grp.values(),key=lambda g:(CEN[g[0]][2]>1.9,-math.atan2(CEN[g[0]][1]-.3,CEN[g[0]][0]))); P('handles',len(G),[len(g) for g in G])
place(G[0],(.15,-.2,.0),(2,2,2),(0,.6,1.1,1),ax='x',hold=0)
for i in range(2,len(G)+1,2): show(sum(G[:i],[])); only(sum(G[max(0,i-2):i],[])); frame((Vector(CEN[G[i-1][0]]),(20,14)),[giz(Vector(CEN[G[i-1][0]]),'x')])
show(hs)
# ---- aerial
place(T(71),(0,-.1,.2),ks=(0,1),ax='z',hold=0)
place(T(90),(0,0,0),(1,1,.02),(0,.25,.6,.9,1),'S',pivot=(-.57,-.21,2.33),hold=0); mark('aerial')
left=[q for q in CEN if q[:4] in('turr','barr') and D[q].hide_get()]; P('forgotten',left); show([q for q in left if not q.startswith('copy')]); only([])
LAST[0]=(Vector((-.4,-.2,2.4)),(120,40))
turn(50,24,5.6,(0,.75,1.72),11); rest(28)
