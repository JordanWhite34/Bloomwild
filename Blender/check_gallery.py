"""Compare posed vertices in a reopened Blender scene with Godot samples."""
from pathlib import Path
import bpy, numpy as np, os,json
sc=bpy.context.scene
level=Path(__file__).resolve().parent.parent
work=Path(os.environ.get('BLOOM_STAGE',level/'work'))
catalog=json.loads((work/'gallery.json').read_text())
shapes=[o for o in sc.objects if o.type=='MESH' and 'gallery_key' in o]
assert len({o.parent for o in shapes})==len(catalog)==len(shapes)
assert len(catalog)>=45 and 'Gallery_Epic_ridgeback' in catalog
assert {'Gallery_Study_mantle', 'Gallery_Study_shoal', 'Gallery_Study_deepbell'} <= catalog.keys()
assert {o['gallery_key'] for o in shapes}==set(catalog)
assert all(o.data.has_custom_normals for o in shapes)
def sample(key,t,count):
    raw=np.fromfile(work/(key+'.cage'),'<f4',count*13).reshape(count,13)
    planes=np.fromfile(work/(key+'.pose'),'<f4').reshape(97,-1,4,3)[t-1]
    def place(ix):
        x=planes[raw[:,ix].astype(np.int32)]
        return np.einsum('ij,ijk->ik',raw[:,:3],x[:,:3,:])+x[:,3,:]
    return (1-raw[:,12:13])*place(10)+raw[:,12:13]*place(11)
evaluations=0
peak=0.
accum=0.
for time in [1,13,45,65,83,95]:
    sc.frame_set(time)
    graph=bpy.context.evaluated_depsgraph_get()
    for ob in shapes:
        k=ob['gallery_key']
        evaluated=ob.evaluated_get(graph)
        deformed=evaluated.to_mesh()
        count=catalog[k]['n']
        assert count==len(deformed.vertices)
        co=np.empty((count,3),np.float32)
        deformed.vertices.foreach_get('co',co.ravel())
        co=co[:,[0,2,1]]
        co[:,2]*=-1
        native=sample(k,time,count)
        errors=np.linalg.norm(co-native,axis=1)
        assert np.isfinite(errors).all()
        peak=max(peak,errors.max())
        evaluations+=len(errors)
        accum+=np.sum(errors)
        evaluated.to_mesh_clear()
        if errors.max()>.002:print('Review',k,time,errors.max(),errors.mean(),flush=True)
    print('Frame',time,'total vertices',evaluations,'worst deviation',peak,'mean',accum/evaluations,flush=True)
assert accum/evaluations<.0001 and peak<.006
print('Checked',len(shapes),'armatures with animation')

