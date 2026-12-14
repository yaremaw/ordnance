import bpy, numpy as np, json
P=lambda *a: print('B',*a,flush=True)
from mathutils import Vector
bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete()
bpy.ops.import_scene.gltf(filepath='D:/Temp/claude/s/992638834499/scratchpad/sculpt/tank.glb')
D=bpy.data.objects
for q in list(D):   # plain objects without parents
    if q.type=='MESH': m=q.matrix_world.copy(); q.parent=None; q.matrix_world=m
bpy.ops.object.select_all(action='DESELECT')
for q in D:
    if q.type=='MESH': q.select_set(True); bpy.context.view_layer.objects.active=q
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
def split(name):
    o=D[name]; me=o.data; n=len(me.vertices); c=np.empty(n*3,'f'); me.vertices.foreach_get('co',c); c=c.reshape(-1,3)
    _,inv=np.unique(np.round(c/2e-4).astype(int),axis=0,return_inverse=True); inv=inv.ravel(); par=list(range(inv.max()+1))
    def f(x):
        while par[x]!=x: par[x]=par[par[x]]; x=par[x]
        return x
    for p in me.polygons:
        v=[f(inv[i]) for i in p.vertices]
        for b in v[1:]: par[f(b)]=f(v[0])
    root=np.array([f(i) for i in inv]); R=sorted(set(root),key=lambda r:-(root==r).sum()); out=[]
    lay=me.attributes.new('comp','INT','POINT'); idx={r:k for k,r in enumerate(R)}; lay.data.foreach_set('value',[idx[r] for r in root])
    for k in range(1,len(R)):
        bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active=o
        v=np.empty(len(o.data.vertices),'i'); o.data.attributes['comp'].data.foreach_get('value',v)
        bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_mode(type='VERT'); bpy.ops.mesh.select_all(action='DESELECT'); bpy.ops.object.mode_set(mode='OBJECT')
        o.data.vertices.foreach_set('select',v==k); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.separate(type='SELECTED'); bpy.ops.object.mode_set(mode='OBJECT')
        new=[q for q in bpy.context.selected_objects if q!=o][0]; new.name=f'{name}_{k:02d}'
    o.name=f'{name}_00'
for n in ('turret','barrel'): split(n)
for q in sorted(D,key=lambda q:q.name):
    if q.type=='MESH' and '_' in q.name:
        v=np.array([x.co[:] for x in q.data.vertices]); a,b=v.min(0),v.max(0); P(q.name,len(v),'c',np.round((a+b)/2,2).tolist(),'s',np.round(b-a,2).tolist())
for q in list(D):
    if q.type!='MESH': D.remove(q)
bpy.ops.wm.save_as_mainfile(filepath='D:/Temp/claude/s/992638834499/scratchpad/hard/parts.blend')
