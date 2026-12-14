import bpy, math, time
import numpy as np
from mathutils import Matrix, Vector
from bpy_extras.view3d_utils import location_3d_to_region_2d as to2d
import gpu
try: gpu.init()
except Exception as e: print("B gpu.init",e)
P=lambda *a: print('B',*a,flush=True)
class S:
    def __init__(s):
        s.w=bpy.context.window_manager.windows[0]
        s.area=[a for a in s.w.screen.areas if a.type=='VIEW_3D'][0]
        s.reg=[r for r in s.area.regions if r.type=='WINDOW'][0]
        s.r3=s.area.spaces.active.region_3d
        s.ts=bpy.context.scene.tool_settings; s.cur=None
    def ctx(s): return bpy.context.temp_override(window=s.w,area=s.area,region=s.reg)
    def view(s,eye,at):
        eye=Vector(eye); at=Vector(at); q=(at-eye).to_track_quat('-Z','Y')
        s.r3.view_perspective='PERSP'; s.r3.view_rotation=q; s.r3.view_location=at; s.r3.view_distance=(at-eye).length
        s.r3.update()
    def brush(s,name):
        if s.cur!=name:
            with s.ctx(): bpy.ops.brush.asset_activate(asset_library_type='ESSENTIALS',relative_asset_identifier='brushes/essentials_brushes-mesh_sculpt.blend/Brush/'+name)
            s.cur=name
        return s.ts.sculpt.brush
    def stroke(s,name,pts,size,strength=None,mode='NORMAL',press=None,opt=None):
        """pts in object space, size = radius in metres"""
        b=s.brush(name)
        ups=getattr(s.ts.sculpt,'unified_paint_settings',None) or s.ts.unified_paint_settings
        for q in (ups,b):
            try: q.use_locked_size='SCENE'
            except Exception: pass
            try: q.unprojected_size=size*2
            except Exception: q.unprojected_radius=size
            if strength is not None: q.strength=strength
        for k,v in ({'hardness':0.0,'sculpt_plane':'AREA',**(opt or {})} if name=='Draw' else (opt or {})).items(): setattr(b,k,v)
        el=[]
        for i,p in enumerate(pts):
            m=to2d(s.reg,s.r3,Vector(p))
            if m is None: P('lost',name,tuple(p),list(s.r3.view_location),s.r3.view_distance,s.reg.width,[list(x) for x in s.r3.perspective_matrix]); m=(s.reg.width/2,s.reg.height/2)
            el.append(dict(name='',location=tuple(p),mouse=tuple(m),mouse_event=tuple(m),pressure=1.0 if press is None else press[i],size=10,pen_flip=False,x_tilt=0,y_tilt=0,time=i*0.02,is_start=i==0))
            el[-1].pop('pen_flip')
        with s.ctx(): return bpy.ops.sculpt.brush_stroke(stroke=el,mode=mode)
def co(o):
    a=np.empty(len(o.data.vertices)*3,'f'); o.data.vertices.foreach_get('co',a); return a.reshape(-1,3)
