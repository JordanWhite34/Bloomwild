"""Bake the evaluated, deformed Blender mesh library for the native builder.

The .bio mesh interchange format keeps custom vertex data through Blender's
modifiers. Runtime palettes and joint assignments still follow the sculpt.
Run from Blender with --python, or run the text block inside a saved library.
"""
import bpy, numpy as np, struct, os
from pathlib import Path
BASE=Path(bpy.data.filepath).parent.parent if bpy.data.filepath else Path(__file__).resolve().parent.parent

def vertices(me):
    a=np.empty((len(me.vertices),3),np.float32)
    me.vertices.foreach_get("co",a.ravel())
    return a

def godot_coords(co):
    a=co[:,[0,2,1]]
    a[:,2]*=-1
    return np.ascontiguousarray(a,dtype=np.float32)

def export_component(ob,folder):
    dg=bpy.context.evaluated_depsgraph_get()
    dg.update()
    source=ob.evaluated_get(dg)
    mesh=source.to_mesh(preserve_all_data_layers=True,depsgraph=dg)
    count=len(mesh.vertices)
    pos=vertices(mesh)
    normals=np.empty_like(pos)
    mesh.vertices.foreach_get("normal",normals.ravel())
    mesh.calc_loop_triangles()
    indices=np.empty((len(mesh.loop_triangles),3),np.int32)
    mesh.loop_triangles.foreach_get("vertices",indices.ravel())
    # Godot's front faces have clockwise winding.
    indices=np.ascontiguousarray(indices[:,[0,2,1]],dtype='<i4')
    extra=[]
    for name in ['fixed','pigments','bindings']:
        vector=np.zeros_like(pos)
        mesh.attributes[name].data.foreach_get("vector",vector.ravel())
        extra.append(vector)
    shine=np.empty((count,1),dtype='<f4')
    mesh.attributes['surface'].data.foreach_get("value",shine.ravel())
    data=[godot_coords(pos),godot_coords(normals),extra[0],extra[1],np.concatenate((extra[2],shine),axis=1)]
    assert all(np.isfinite(x).all() for x in data),ob.name
    dest=folder/(ob.get('export_key',ob.name)+'.bio')
    with open(dest,'wb')as f:
        f.write(struct.pack('<4sII',b'BIO3',count,indices.size))
        for a in data:
            f.write(a.astype('<f4',copy=False).tobytes())
        f.write(indices.tobytes())
    # A number of trees deliberately use the complete secondary crown as
    # their shadow mesh. Bake its twin here too when refreshing a library
    # directly from a saved .blend, preserving every UV and wind binding.
    if ob.get('export_shadow') and dest.stem.endswith('_far'):
        target=folder/(dest.stem.removesuffix('_far')+'_shade.bio')
        target.write_bytes(dest.read_bytes())
    source.to_mesh_clear()
    return count

def export_all():
    total=0
    for ob in bpy.context.scene.objects:
        if ob.type=='MESH' and ob.get('export_key'):
            folder=BASE/'Godot'/'art'/ob['section']
            folder.mkdir(parents=True,exist_ok=True)
            total+=export_component(ob,folder)
            if ob.get('export_exact'):continue
            if ob['section']=='botany':
                # Retain all botanist-authored growth at close range. Generate
                # cheaper copies for the rest of the meadow and distant forest.
                key=ob['export_key']
                if key.endswith('_far'):
                    out=key.removesuffix('_far')+'_vista'
                    ratio=.375 if len(ob.data.vertices)>2700 else .555
                elif key.startswith('flora_') or key in ('berry','fossil','meat','sunfruit'):
                    out=key+'_field'
                    ratio=ob.get('field_ratio',.294 if len(ob.data.vertices)>1800 else .367 if len(ob.data.vertices)>560 else .52)
                elif key not in ('horizon',) and not key.startswith(('nest','bloom','bud')):
                    # Use the original silhouette to keep leaves and the cast
                    # shadows moving together across a change in distance.
                    out=key+'_shade'
                    ratio=ob.get('shade_ratio',.244 if len(ob.data.vertices)>5500 else .443)
                else:continue
                dec=ob.modifiers.new('Reduce • field silhouette','DECIMATE')
                try:
                    dec.ratio=ratio
                    dec.use_collapse_triangulate=True
                    ob['export_key']=out
                    total+=export_component(ob,folder)
                finally:
                    ob['export_key']=key
                    ob.modifiers.remove(dec)
                continue
            if ob['section']!='fauna':continue
            mods=[m for m in ob.modifiers if m.type=='SUBSURF']
            for mod in mods:mod.show_viewport=False
            key=ob['export_key']
            if len(ob.data.vertices)>94:
                dec=ob.modifiers.new('Reduce • distance cage','DECIMATE')
                dec.ratio=.224 if len(ob.data.vertices)>300 else .431
                if key.startswith(('ear','pupil','jaw','nose')):dec.ratio=.538
                dec.use_collapse_triangulate=True
            ob['export_key']=key+'_game'
            total+=export_component(ob,folder)
            ob['export_key']=key+'_light'
            if len(ob.data.vertices)>94:
                dec.ratio=.060 if len(ob.data.vertices)>600 else .138 if len(ob.data.vertices)>280 else .254
                if key.startswith(('ear','jaw','paw','nose')):dec.ratio=.149 if len(ob.data.vertices)>580 else .23
            total+=export_component(ob,folder)
            ob['export_key']=key
            if len(ob.data.vertices)>94:ob.modifiers.remove(dec)
            for mod in mods:mod.show_viewport=True
    print("Exported",total,"evaluated vertices")
if __name__=='__main__':export_all()

