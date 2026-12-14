T0=time.time()
def mark(n): P(n,F[0],round(time.time()-T0,1))
setview(50,25,5.0,(0,.62,1.72)); [frame() for _ in range(6)]
def zt(x,y): c=co(o); return float(c[np.hypot(c[:,0]-x,c[:,1]-y)<.05][:,2].max())
def tier(x,y,r,rise,n,hard=.88):
    a=.12; z0=zt(x,y)
    for k in range(n):
        goal=z0+rise*(k+1)/n
        for _ in range(8):
            z=zt(x,y); left=goal-z
            if left<.002: break
            dab('Draw',*ae(x,y,z),r,a,1,opt=dict(hardness=hard,sculpt_plane='Z')); got=zt(x,y)-z
            if got>left*1.02: a*=.6
            elif got<left*.3: a=min(1,a*1.6)
        frame((pos(at(*ae(x,y,zt(x,y)))),r))
    P('tier',a,zt(x,y)-z0)
# 1 pull the lump to the size of a turret
for az,el,n in ((20,10,4),(55,8,4),(-15,12,3)): pull(az,el,.75,n)
pull(89,8,.6,3); turn(-38,28,4.9,(0,.35,1.75),5)
for az,el,n in ((-50,10,4),(-88,10,3),(0,9,3),(-60,50,3)): pull(az,el,.75,n)
pull(88,80,.8,4); mark('grab')
# 2 clay, every stroke goes the way the armour runs
CL=dict(dabs=20)
for a,b,e0,e1 in [(-86,-30,8,12),(-40,18,10,8),(-88,-36,28,30),(-44,12,28,26),(-80,-10,46,48),(-86,-20,64,60),(-20,24,14,44),(-70,-40,16,50),(-60,-5,36,16)]: line('Clay Strips',[(a,e0),((a+b)/2,(e0+e1)/2+3),(b,e1)],.15,.75,2,**CL)
turn(42,27,4.7,(0,.62,1.78),5)
for a,b,e0,e1 in [(8,66,6,9),(70,10,21,19),(0,66,33,36),(72,12,48,46),(14,40,10,44),(44,62,42,12),(0,80,62,60),(66,30,14,30),(10,36,52,18),(52,78,26,30),(22,60,30,12)]: line('Clay Strips',[(a,e0),((a+b)/2,(e0+e1)/2+3),(b,e1)],.13,.75,2,**CL)
mark('clay')
# 3 scrape and polish
for a,b,e0,e1 in [(0,72,8,10),(74,0,24,22),(0,74,38,40)]: line('Scrape/Fill',[(a,e0),(b,e1)],.26,1,2,passes=2,dabs=16)
for a,b,e0,e1 in [(-4,80,6,8),(82,-4,24,24),(-4,80,42,44),(88,0,64,64),(60,90,14,34)]: shape([(a,e0),(b,e1)],.36,2)
turn(-12,38,4.5,(0,.35,1.8),4)
for a,b,e0,e1 in [(-90,10,6,6),(10,-90,22,22),(-90,10,40,40),(0,-90,60,60),(-90,90,78,82),(60,-90,50,20)]: shape([(a,e0),(b,e1)],.38,2)
mark('smooth')
# 4 the two hatches
turn(28,47,3.9,(0,.35,2.05),5)
X,Y=.47,.10
hat=ae(X,Y,zt(X,Y))
tier(X,Y,.40,.15,5)
for k in range(2): line('Flatten/Contrast',circle(X,Y,zt(X,Y),.16),.2,.7,1,dabs=20)
tier(X,Y,.30,.05,2,.92)
z=zt(X,Y); line('Draw Sharp',circle(X,Y,z,.225,40),.028,.9,4,dabs=34); mark('hatch')
for k in range(2): line('Smooth',circle(X,Y,z-.10,.42,24,-110+k*70,-20+k*70),.09,.5,1,dabs=14)
line('Clay Strips',[ae(X-.10,Y-.24,z),ae(X+.10,Y-.24,z)],.045,1,1,dabs=24,passes=3)
line('Draw',[ae(X-.09,Y+.05,z),ae(X+.09,Y+.05,z)],.022,1,1,dabs=40,passes=3); mark('ring')
# 5 weld seams and bolts
# periscopes in front of the hatches, the commander's on the left has more
for a in (62,90,118): line('Clay Strips',[ae(X+.335*math.cos(math.radians(a-7)),Y+.335*math.sin(math.radians(a-7)),z-.05),ae(X+.335*math.cos(math.radians(a+7)),Y+.335*math.sin(math.radians(a+7)),z-.05)],.04,1,1,dabs=22,passes=3)
def stud(az,el,r,rise,n,hard=.85):
    a=.1; z0=(pos(at(az,el))-Vector(C)).length
    for k in range(n):
        for _ in range(9):
            z=(pos(at(az,el))-Vector(C)).length; left=z0+rise*(k+1)/n-z
            if left*(1 if rise>0 else -1)<.0015: break
            dab('Draw',az,el,r,a,1,'NORMAL' if rise>0 else 'INVERT',opt=dict(hardness=hard)); got=(pos(at(az,el))-Vector(C)).length-z
            if abs(got)>abs(left)*1.02: a*=.6
            elif abs(got)<abs(left)*.3: a=min(1,a*1.6)
        frame((pos(at(az,el)),r))
turn(40,22,3.7,(0,.80,1.9),5)
# 5 seams, ports, rails
line('Draw Sharp',[ae(.41*math.cos(a),1.45,1.83+.41*math.sin(a)) for a in np.radians(np.linspace(-38,90,20))],.030,.55,4,dabs=44)
line('Draw Sharp',[(a,-1.5) for a in range(-10,72,6)],.022,.30,4,dabs=44); mark('seam')
stud(60,33,.085,.022,2); stud(60,33,.052,-.030,2); stud(50,21,.055,.014,1); stud(50,21,.030,-.018,1)
for a in (2,20): line('Draw',[(a,25),(a+7.5,25),(a+15,25)],.017,.42,2,dabs=48,passes=2,opt=dict(hardness=.2))
for a in (8,24,40): stud(a,9,.030,.016,1,.6)
mark('ports')
turn(54,28,5.0,(0,.62,1.75),9); [frame() for _ in range(22)]
