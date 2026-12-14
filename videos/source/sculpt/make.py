import sys, os, json; sys.path.insert(0,'D:/Temp/claude/s/992638834499/scratchpad/sculpt')
from lib import *
A=sys.argv[sys.argv.index('--')+1:]; STEP=int(A[0]); SCALE=int(A[1]); OUT='D:/Temp/claude/s/992638834499/scratchpad/sculpt/'+A[2]+'/'
os.makedirs(OUT,exist_ok=True)
bpy.context.preferences.edit.undo_steps=2
bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete()
bpy.ops.import_scene.gltf(filepath='D:/Temp/claude/s/992638834499/scratchpad/sculpt/tank.glb')
D=bpy.data.objects; bpy.data.objects.remove(D['turret'])
for n in ('barrel',):   # without the search light
    bpy.ops.object.select_all(action='DESELECT'); D[n].select_set(True); bpy.context.view_layer.objects.active=D[n]
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.remove_doubles(threshold=.0001); bpy.ops.mesh.separate(type='LOOSE'); bpy.ops.object.mode_set(mode='OBJECT')
for q in [q for q in D if q.type=='MESH' and q.name.startswith('barrel')]:
    c=[(q.matrix_world@Vector(v)) for v in q.bound_box]; mx=sum(v.x for v in c)/8; mz=max(v.z for v in c)
    if mx>.12 or mz>2.2: bpy.data.objects.remove(q)
GREY=(.30,.31,.33,1)
for q in D:
    if q.type=='MESH': q.color=GREY
# the lump
bpy.ops.mesh.primitive_cube_add(size=2); o=bpy.context.object; o.name='lump'; m=o.modifiers.new('s','SUBSURF'); m.subdivision_type='SIMPLE'; m.levels=8
bpy.ops.object.modifier_apply(modifier='s')
C=np.array((0,.32,1.62),'f')
c=co(o); t=np.tan(c*math.pi/4*.999); c=t/np.linalg.norm(t,axis=1)[:,None]; c=c*np.array((.92,.98,.56),'f')+C; c[:,2]=np.maximum(c[:,2],1.50)
o.data.vertices.foreach_set('co',c.ravel()); o.data.update(); o.data.shade_smooth(); o.color=(.80,.79,.77,1)
bpy.context.view_layer.objects.active=o; bpy.ops.object.select_all(action='DESELECT'); o.select_set(True)
sc=bpy.context.scene; cam=D.new('c',bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera=cam; cam.data.lens=42
sc.render.engine='BLENDER_WORKBENCH'; sh=sc.display.shading; sh.light='MATCAP'; sh.show_cavity=True; sh.cavity_type='BOTH'; sh.color_type='OBJECT'; sh.cavity_ridge_factor=1.1; sh.cavity_valley_factor=1.3
sh.curvature_ridge_factor=1.2; sh.curvature_valley_factor=1.2
sc.display.render_aa='8'; sc.render.film_transparent=True; sc.render.resolution_percentage=SCALE; sc.render.image_settings.compression=10
s=S()
def mode(x): bpy.ops.object.mode_set(mode=x)
mode('SCULPT'); o.use_mesh_mirror_x=True
with s.ctx(): bpy.ops.ed.undo_push(message='start')
FROM=int(A[4]) if len(A)>4 else 0; F=[0]; log=[]; VIEW=[0,0,0,Vector()]
def eye(az,el,d,at): a,e=math.radians(az),math.radians(el); return Vector(at)+Vector((math.cos(a)*math.cos(e),math.sin(a)*math.cos(e),math.sin(e)))*d
def setview(az,el,d,at):
    VIEW[:]=[az,el,d,Vector(at)]; s.view(eye(*VIEW),at)
def dirs():
    q=co(o)-C; return q/np.linalg.norm(q,axis=1)[:,None]
def at(az,el,q=None):
    q=dirs() if q is None else q; a,e=math.radians(az),math.radians(el)
    i=int((q@np.array((math.cos(a)*math.cos(e),math.sin(a)*math.cos(e),math.sin(e)),'f')).argmax()); return i
def pos(i): return Vector(o.data.vertices[i].co)
def norm(p,r):
    d=co(o)-np.array(p,'f'); k=(d*d).sum(1)<(max(r*.6,.03))**2
    n=np.empty(len(d)*3,'f'); o.data.vertex_normals.foreach_get('vector',n); n=n.reshape(-1,3)[k].mean(0); return Vector(n).normalized()
def frame(cur=None):
    """one picture. cur: (point, radius) of the brush"""
    F[0]+=1
    if (F[0]-1)%STEP or F[0]<FROM: return
    mode('OBJECT')
    rec=dict(f=F[0])
    n=norm(*cur) if cur else None
    for tag,(w,h),k in (('w',(1920,1080),1.0),('t',(1080,1920),1.42))[:int(A[3]) if len(A)>3 else 2]:
        e=eye(VIEW[0],VIEW[1],VIEW[2]*k,VIEW[3]); cam.location=e; cam.rotation_euler=(VIEW[3]-e).to_track_quat('-Z','Y').to_euler()
        sc.render.resolution_x=w; sc.render.resolution_y=h; sc.render.filepath=f'{OUT}{tag}_{F[0]:04d}.png'
        bpy.context.view_layer.update(); bpy.ops.render.render(write_still=True)
        M=cam.calc_matrix_camera(bpy.context.evaluated_depsgraph_get(),x=w,y=h)@cam.matrix_world.inverted()
        def px(p): v=M@Vector((p[0],p[1],p[2],1)); return [round((v.x/v.w+1)/2*w,2),round((1-v.y/v.w)/2*h,2)]
        r=dict(M=[list(x) for x in M])
        if cur:
            p,R=cur; u=n.orthogonal().normalized(); v=n.cross(u)
            r['ring']=[px(p+n*.01+(u*math.cos(a)+v*math.sin(a))*R) for a in np.linspace(0,2*math.pi,73)]
            r['dot']=px(p); q=Vector((-p.x,p.y,p.z))
            if o.use_mesh_mirror_x: r['mirror']=px(q) if (Vector((-n.x,n.y,n.z)).dot(e-q)>0) else None
        rec[tag]=r
    log.append(rec); json.dump(log,open(OUT+'log.json','w'))
    mode('SCULPT')
def turn(az,el,d,to,n):
    a=VIEW[:]
    for i in range(1,n+1):
        k=i/n; k=k*k*(3-2*k); setview(a[0]+(az-a[0])*k,a[1]+(el-a[1])*k,a[2]+(d-a[2])*k,a[3].lerp(Vector(to),k)); frame()
def line(name,path,size,strength=1,n=2,mode_='NORMAL',passes=1,dabs=9,show=True,opt=None):
    """a stroke along (az, el) corners in n pictures"""
    L=np.array(path,float); u=np.linspace(0,len(L)-1,n*dabs+1); P_=[(np.interp(x,range(len(L)),L[:,0]),np.interp(x,range(len(L)),L[:,1])) for x in u]
    for k in range(n):
        for z in range(passes):
            q=dirs(); pts=[pos(at(a,e,q)) for a,e in P_[k*dabs:(k+1)*dabs+1]]
            s.stroke(name,pts,size,strength,mode_,opt=opt)
        if show: frame((pts[-1],size))
def grab(az,el,delta,size,n=4,name='Grab'):
    p=pos(at(az,el)); d=Vector(delta)/n
    for k in range(n):
        s.stroke(name,[p+d*x for x in np.linspace(0,1,5)],size,1.0); p=p+d; frame((p,size))
def dab(name,az,el,size,strength,times,mode_='NORMAL',opt=None):
    for _ in range(times):
        p=pos(at(az,el)); s.stroke(name,[p,p+Vector((.002,0,0)),p],size,strength,mode_,opt=opt)
    return pos(at(az,el))
def ae(x,y,z):
    q=Vector((x,y,z))-Vector(C); return math.degrees(math.atan2(q.y,q.x)),math.degrees(math.asin(q.normalized().z))
def circle(cx,cy,z,r,n=24,a0=0,a1=360): return [ae(cx+r*math.cos(a),cy+r*math.sin(a),z) for a in np.radians(np.linspace(a0,a1,n))]
def target(az,el):
    "the cast turret of the game, seen from C"
    a,e=math.radians(az),math.radians(el); d=np.array((math.cos(a)*math.cos(e),math.sin(a)*math.cos(e),math.sin(e))); lo,hi=.2,2
    for _ in range(24):
        m=(lo+hi)/2; q=C+d*m-np.array((0,.35,1.53)); hh=max(0,q[2]/.80)
        f=(abs(q[0])/1.22)**2.1+(abs(q[1]+.1*hh)/(1.38 if q[1]>0 else 1.30))**2.1+hh**2.1; lo,hi=(m,hi) if f<1 else (lo,m)
    return Vector(C+d*lo)
def reach(d):
    lo=np.full(len(d),.2); hi=np.full(len(d),2.)
    for _ in range(18):
        m=(lo+hi)/2; q=C+d*m[:,None]-np.array((0,.35,1.53)); hh=np.maximum(0,q[:,2]/.80)
        f=(np.abs(q[:,0])/1.22)**2.1+(np.abs(q[:,1]+.1*hh)/np.where(q[:,1]>0,1.38,1.30))**2.1+hh**2.1; lo=np.where(f<1,m,lo); hi=np.where(f<1,hi,m)
    return lo
def shape(path,R,n=2,k=.5,dabs=10):
    "smooths, and settles the clay to the form under the brush, on both sides"
    L=np.array(path,float); u=np.linspace(0,len(L)-1,n*dabs+1); Q=[(np.interp(x,range(len(L)),L[:,0]),np.interp(x,range(len(L)),L[:,1])) for x in u]
    for j in range(n):
        q=dirs(); pts=[pos(at(a,e,q)) for a,e in Q[j*dabs:(j+1)*dabs+1]]
        for _ in range(2): s.stroke('Smooth',pts,R,1)
        mode('OBJECT'); c=co(o).astype('d'); w=np.zeros(len(c))
        for p in pts[1:]:
            for sx in (1,-1):
                d2=((c-np.array((p.x*sx,p.y,p.z)))**2).sum(1)/(R*R); w=1-(1-w)*(1-k*np.clip(1-d2,0,1)**1.5)
        i=np.nonzero(w>.002)[0]; v=c[i]-C; r=np.linalg.norm(v,axis=1); d=v/r[:,None]; keep=c[i][:,2]>1.515
        r2=r+(reach(d)-r)*w[i]*keep; c[i]=C+d*r2[:,None]; o.data.vertices.foreach_set('co',c.astype('f').ravel()); o.data.update(); mode('SCULPT'); frame((pts[-1],R))
def pull(az,el,size,n=4,k=1.0):
    p=pos(at(az,el)); grab(az,el,(target(az,el)-p)*k,size,n)
exec(open('D:/Temp/claude/s/992638834499/scratchpad/sculpt/plan.py').read())
P('frames',F[0])
