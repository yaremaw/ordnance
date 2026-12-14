import bpy, gpu, bmesh, math, time, json, os, sys, random, numpy as np
gpu.init()
from mathutils import Vector, Matrix
P=lambda *a: print('B',*a,flush=True)
A=sys.argv[sys.argv.index('--')+1:]; STEP=int(A[0]); OUT='D:/Temp/claude/s/992638834499/scratchpad/hard/'+A[1]+'/'; TAGS=A[2]; os.makedirs(OUT,exist_ok=True)
bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete()
with bpy.data.libraries.load('D:/Temp/claude/s/992638834499/scratchpad/hard/parts.blend') as (a,b): b.objects=list(a.objects)
sc=bpy.context.scene
for o in b.objects: sc.collection.objects.link(o)
D=bpy.data.objects; R=random.Random(7)
def box(q): v=np.array([x.co[:] for x in q.data.vertices]); return (v.min(0)+v.max(0))/2
CEN={q.name:box(q) for q in D if q.name[:4] in('turr','barr')}
def pick(x=(-9,9),y=(-9,9),z=(-9,9),k='turret'): return [n for n,c in CEN.items() if n.startswith(k) and x[0]<=c[0]<=x[1] and y[0]<=c[1]<=y[1] and z[0]<=c[2]<=z[1]]
T=lambda *i: ['turret_%02d'%k for k in i]
LAMP=['barrel_%02d'%k for k in (2,3,4,5,6,13,16,17,18,19)]
for n in CEN:
    if n.startswith('turret') or n in LAMP: D[n].hide_set(True)
show=lambda l,v=True: [D[n].hide_set(not v) for n in l]
show(T(2))
w=bpy.context.window_manager.windows[0]; area=[a for a in w.screen.areas if a.type=='VIEW_3D'][0]; reg=[r for r in area.regions if r.type=='WINDOW'][0]; sp=area.spaces.active
sh=sp.shading; sh.type='SOLID'; sh.light='MATCAP'; sh.show_cavity=True; sh.cavity_type='BOTH'; sh.color_type='OBJECT'
sp.overlay.show_object_origins=False; sp.overlay.show_cursor=False; sp.overlay.show_relationship_lines=False
for n in CEN: D[n].color=(.80,.80,.79,1) if (n.startswith('turret') or n in LAMP) else (.40,.41,.43,1)
for q in D:
    if q.type=='MESH' and q.name not in CEN: q.color=(.40,.41,.43,1)
cam=D.new('cam',bpy.data.cameras.new('cam')); cam.data.lens=42; sc.collection.objects.link(cam); cam.hide_set(True)
VIEW=[50,25,5.2,Vector((0,.6,1.7))]; F=[0]; LOG=[]
SIZE={'w':(1920,1080,1.0),'t':(1080,1920,1.42)}; OFF={t:gpu.types.GPUOffScreen(SIZE[t][0],SIZE[t][1],format='RGBA8') for t in TAGS}
def eyeof(k):
    a,e=math.radians(VIEW[0]),math.radians(VIEW[1]); return VIEW[3]+Vector((math.cos(a)*math.cos(e),math.sin(a)*math.cos(e),math.sin(e)))*VIEW[2]*k
def frame(cur=None,ov=(),kind='arrow'):
    """cur: (world point, px offset) ; ov: things drawn over the picture"""
    F[0]+=1
    if (F[0]-1)%STEP: return
    bpy.context.view_layer.update(); rec=dict(f=F[0],kind=kind,ov=list(ov),cur=None if cur is None else [list(cur[0]),list(cur[1])])
    for t in TAGS:
        W,H,k=SIZE[t]; e=eyeof(k); cam.matrix_world=Matrix.Translation(e)@(VIEW[3]-e).to_track_quat('-Z','Y').to_matrix().to_4x4()
        pm=cam.calc_matrix_camera(bpy.context.evaluated_depsgraph_get(),x=W,y=H); vm=cam.matrix_world.inverted()
        for _ in range(3 if F[0]==1 else 1): OFF[t].draw_view3d(sc,bpy.context.view_layer,sp,reg,vm,pm,do_color_management=True)
        with OFF[t].bind(): b=gpu.state.active_framebuffer_get().read_color(0,0,W,H,4,0,'UBYTE')
        b.dimensions=W*H*4; np.save(f'{OUT}{t}_{F[0]:04d}.npy',np.array(b,dtype=np.uint8).reshape(H,W,4)[::-1,:,:3]); rec[t]=[list(r) for r in pm@vm]; rec[t+'e']=list(e)
        for v in rec['ov']:
            if v['k']=='loops':
                v[t]=[]; dg=bpy.context.evaluated_depsgraph_get()
                for z in v['z']:
                    row=[]
                    for i in range(121):
                        a=2*math.pi*i/120; n=Vector((math.cos(a),math.sin(a),0)); p=Vector((v['c'][0],v['c'][1],z))+n*v['r']; d=p-e
                        row.append(list(p) if n.dot(d)<0 and not sc.ray_cast(dg,e,d.normalized(),distance=d.length-.03)[0] else None)
                    v[t].append(row)
    LOG.append(rec)
SM=lambda k:k*k*(3-2*k)
def turn(az,el,d,to,n,cur=None):
    a=VIEW[:]
    for i in range(1,n+1):
        k=SM(i/n); VIEW[:]=[a[0]+(az-a[0])*k,a[1]+(el-a[1])*k,a[2]+(d-a[2])*k,a[3].lerp(Vector(to),k)]; frame(cur or LAST[0])
LAST=[(Vector((.9,1.2,1.9)),(60,40))]
def rest(n,p=None,off=(30,30),ov=()):
    if p is not None: LAST[0]=(Vector(p),off)
    for _ in range(n): frame((LAST[0][0],(LAST[0][1][0]+R.uniform(-5,5),LAST[0][1][1]+R.uniform(-5,5))),ov)
def mode(m):
    if bpy.context.view_layer.objects.active and bpy.context.object.mode!=m: bpy.ops.object.mode_set(mode=m)
def only(names,active=None):
    mode('OBJECT'); [q.select_set(False) for q in bpy.context.selected_objects]
    for n in names: D[n].select_set(True)
    if names: bpy.context.view_layer.objects.active=D[active or names[0]]
# ---------------------------------------------------------------- edit mode
def rings(name,L,sel=None,cap=(True,True),smooth=False,edit=True):
    """a body of rings in edit mode. sel: 'all', 'cap', ('ring',i..)"""
    mode('OBJECT'); o=D.get(name)
    if o is None: o=D.new(name,bpy.data.meshes.new(name)); sc.collection.objects.link(o); o.color=(.80,.80,.79,1)
    n=len(L[0]); me=bpy.data.meshes.new(name); f=[(r*n+i,r*n+(i+1)%n,(r+1)*n+(i+1)%n,(r+1)*n+i) for r in range(len(L)-1) for i in range(n)]
    if cap[0]: f.append(tuple(reversed(range(n))))
    if cap[1]: f.append(tuple(range((len(L)-1)*n,len(L)*n)))
    me.from_pydata([tuple(v) for r in L for v in r],[] if len(L)>1 else [(i,(i+1)%n) for i in range(n)],f if len(L)>1 or cap[1] else [])
    old=o.data; o.data=me; bpy.data.meshes.remove(old)
    if smooth: me.shade_smooth()
    only([name])
    if not edit: return o
    sc.tool_settings.mesh_select_mode=(False,True,False) if isinstance(sel,tuple) else (False,False,True) if sel=='cap' else (True,False,False)
    mode('EDIT'); bm=bmesh.from_edit_mesh(me); bm.verts.ensure_lookup_table()
    for v in bm.verts: v.select=False
    for e in bm.edges: e.select=False
    for q in bm.faces: q.select=False
    if sel=='all':
        for q in bm.faces: q.select=True
        for v in bm.verts: v.select=True
    elif sel=='cap': [setattr(q,'select',True) for q in bm.faces if len(q.verts)>4 and q.calc_center_median().z>np.mean([v[2] for v in L[-1]])-.001]
    elif sel:
        for e in bm.edges:
            a,b=e.verts[0].index//n,e.verts[1].index//n
            if a==b and a in sel[1:]: e.select=True
    bmesh.update_edit_mesh(me); return o
def circ(c,r,z,n,ry=None): return [(c[0]+r*math.cos(2*math.pi*i/n),c[1]+(ry or r)*math.sin(2*math.pi*i/n),z) for i in range(n)]
mix=lambda a,b,k:[tuple(np.array(p)+(np.array(q)-np.array(p))*k) for p,q in zip(a,b)]
dash=lambda p:dict(k='dash',p=list(p)); axis=lambda p,a:dict(k='axis',p=list(p),a=a); giz=lambda p,hl=None:dict(k='gizmo',p=list(p),hl=hl)
# -------------------------------------------------------------- object mode
def place(names,off=(0,0,0),s=(1,1,1),ks=(0,.45,.9,1.06,1),tool='G',ax=None,hold=1,pivot=None):
    """adds parts and moves or scales them into place"""
    show(names); only(names); c=Vector(pivot) if pivot else Vector(np.mean([CEN[n] for n in names],axis=0))
    for k in list(ks)+[1]*hold:
        S=Matrix.Diagonal((*[s[i]+(1-s[i])*k for i in range(3)],1)); p=c+Vector(off)*(1-k); M=Matrix.Translation(p)@S@Matrix.Translation(-c)
        for n in names: D[n].matrix_world=M
        if tool=='S': ov=[dash(p)]; cur=(p,(90+110*k,60+20*k)); kd='scale'
        else: ov=[giz(p,ax)]; cur=(p+Vector([(a==ax)*.0 for a in 'xyz']),{'x':(74,10),'y':(-60,24),'z':(4,-76)}.get(ax,(8,8))); kd='arrow'
        if tool=='G' and ax: ov=[axis(p,ax),giz(p,ax)]
        frame(cur,ov,kd)
    LAST[0]=cur
exec(open('D:/Temp/claude/s/992638834499/scratchpad/hard/plan.py').read())
json.dump(LOG,open(OUT+'log.json','w')); P('frames',F[0])
