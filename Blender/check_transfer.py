"""Open native editor GLBs in Blender and compare the evaluated skin in motion.
Run from the Bloomwild folder after Godot's portable scene with --qa emit.
BLOOM_STAGE is the shared output directory.
"""
from pathlib import Path
import json
import struct
import os
import bpy
import numpy as np

stage=Path(os.environ['BLOOM_STAGE'])
moments=[0,8,19,38,51,72,89,96]
def compare(file):
    data=file.read_bytes()
    magic,version,length,js,kind=struct.unpack_from('<5I', data)
    assert magic==0x46546C67 and version==2 and length==len(data) and kind==0x4E4F534A
    doc=json.loads(data[20:20+js].decode())
    base=28+js
    assert doc["extras"]["Bloomwild"]["version"]==1
    def raw(index):
        info=doc['accessors'][index]
        entry=doc['bufferViews'][info['bufferView']]
        dtype={5121:'<u1',5123:'<u2',5125:'<u4',5126:'<f4'}[info['componentType']]
        buf=np.frombuffer(data,dtype,entry["byteLength"]//np.dtype(dtype).itemsize,base+entry["byteOffset"])
        return buf.reshape(info["count"],-1)
    parts=doc["meshes"][0]["primitives"]
    attrs=parts[0]["attributes"]
    order=np.concatenate([np.unique(raw(p['indices'])) for p in parts])
    source=raw(attrs['POSITION'])
    raw_joints=raw(attrs['JOINTS_0'])
    idx=np.array([doc["nodes"][i].get("extras",{}).get("pivot",-1) for i in doc['skins'][0]['joints']])
    weights=raw(attrs["WEIGHTS_0"]).astype('float32')/65535
    assert np.all((idx[raw_joints]>=0)|(weights==0))
    assert (weights[:,2:]==0).all()
    assert abs(weights.sum(axis=1)-1).max()<.00001
    clips=[a["name"] for a in doc["animations"]]
    assert clips==["Field study","Swim"]
    native=np.fromfile(file.with_suffix(".motion"),dtype="<f4").reshape(len(clips),len(moments),-1,4,3)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    scene.render.fps=24
    scene.render.fps_base=1
    result=bpy.ops.import_scene.gltf(filepath=str(file),merge_vertices=False,import_shading="NORMALS")
    assert result=={"FINISHED"}
    mesh,=[ob for ob in scene.objects if ob.type=='MESH' and len(ob.data.vertices)>1000]
    rig,=[ob for ob in scene.objects if ob.type=='ARMATURE']
    assert rig.animation_data and len(mesh.modifiers)>=1
    assert len(mesh.data.polygons)==sum(raw(p["indices"]).size//3 for p in parts)
    assert len(mesh.data.materials)==len(parts)
    assert mesh.data.color_attributes and mesh.data.uv_layers
    if doc["extras"]["Bloomwild"]["model"].get("markings",{}).get("glow"):
        assert len(mesh.data.uv_layers) >= 2
        emitters = [node for mat in mesh.data.materials if mat and mat.use_nodes
                    for node in mat.node_tree.nodes if node.type == "BSDF_PRINCIPLED"
                    and node.inputs["Emission Color"].is_linked]
        assert emitters and any(img.name.startswith("Coldlight") for img in bpy.data.images)
        luminosity = np.empty((len(mesh.data.loops), 2), dtype=np.float32)
        mesh.data.uv_layers[1].data.foreach_get("uv", luminosity.ravel())
        print("Coldlight    UV loops above half power:", int(np.count_nonzero(luminosity[:,0] > .5)))
        assert 50 < np.count_nonzero(luminosity[:,0] > .5) < len(luminosity) // 5
    def points(obj):
        vertices=np.empty((len(obj.data.vertices),3),'f')
        obj.data.vertices.foreach_get('co',vertices.ravel())
        m=np.asarray(obj.matrix_world)
        xyz=vertices@m[:3,:3].T+m[:3,3]
        return xyz[:,[0,2,1]]*np.array([1.,1.,-1.])
    rest=points(mesh)
    if len(rest)==len(source) and abs(source-rest).max()<1e-5:
        order=np.arange(len(rest))
    assert len(order)==len(rest),(len(rest),len(order),len(source))
    assert abs(rest-source[order]).max()<1e-5,('order',rest[0],source[order[0]])
    bindings=idx[raw_joints[order,:2]]
    vertices=np.column_stack([source[order], np.ones(len(order),'f')])
    avg=peak=.0
    frames=[(take,step,frame) for take in range(len(clips)) for step,frame in enumerate(moments)]
    actions=list(bpy.data.actions)
    rig.animation_data.use_nla=False
    for take,step,frame in frames:
        if step==0:
            choices=[a for a in actions if a.name.startswith(clips[take])]
            assert len(choices)==1, (clips[take], [a.name for a in actions])
            rig.animation_data.action=choices[0]
            print("Checking",rig.animation_data.action.name)
        scene.frame_set(frame)
        dg=bpy.context.evaluated_depsgraph_get()
        sample=points(mesh.evaluated_get(dg))
        result=np.zeros_like(sample)
        for j in range(2):
            m=native[take,step,bindings[:,j]]
            result+=np.einsum("na,nab->nb",vertices,m)*weights[order,j,None]
        errors=np.linalg.norm(result-sample,axis=1)
        print(file.stem,frame,"mean",round(errors.mean(),8),"max",round(errors.max(),7),"at",np.argmax(errors),flush=True)
        avg+=errors.mean()/len(frames)
        peak=max(peak,errors.max())
    print(f'GLB {file.stem} | {len(rest):,} points • {len(rig.data.bones)} bones • {len(frames)} poses • mean {avg:.8f} • max {peak:.8f}',flush=True)
    return avg,peak

paths=sorted(file for file in stage.glob("*.glb") if file.with_suffix(".motion").is_file())
assert paths
cases=[compare(path) for path in paths]
assert all(mean<.0001 and worst<.006 for mean,worst in cases)
print(len(cases),"animated imports passed.")

