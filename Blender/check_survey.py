"""QA for Blender/Highlands.blend. Read only. No .flat inputs needed."""
import bpy,json,numpy as np
from mathutils import Vector
sc=bpy.context.scene
data=json.loads(sc['Survey'])
def ax(s):return Vector((s[0],-s[2],s[1]))
def read(raw,key,dtype,count=1):
    arr=np.empty(len(raw)*count,dtype)
    raw.foreach_get(key,arr)
    return arr.reshape(-1,count) if count!=1 else arr

ob=bpy.data.objects['Starfall • 3.2 km relief']
me=ob.data
assert me.color_attributes.active_color.name=='Field'
co=read(me.vertices,'co','f4',3)
fac=read(me.loops,'vertex_index','i4').reshape(-1,3)
assert np.isfinite(co).all() and co.shape==(919233,3)
assert co[:,0].min()==-1600 and co[:,0].max()==1600
assert co[:,1].min()==-1408 and co[:,1].max()==1792
assert np.unique((co[:,0]+1600.)*2+12802.*(co[:,1].astype('f8')+1408)).size==len(co)
assert fac.min()==0 and fac.max()==len(co)-1
assert np.min(read(me.polygons,'normal','f4',3)[:,2])>0.
edges=read(me.loops,'edge_index','i4')
usage=np.bincount(edges,minlength=len(me.edges))
assert usage.min()==1 and usage.max()==2
assert len(me.vertices)-len(usage)+len(fac)==1
border=read(me.edges,'vertices','i4',2)[usage==1]
assert len(border)==3200
outer=co[border.ravel(),:2]
assert np.all((abs(outer[:,0])==1600)|(abs(outer[:,1]-192)==1600))
for key in ['Elevation','Ground dampness','Habitat','Talus','Grass cover']:
    v=read(me.attributes[key].data,'value','f4')
    assert len(v)==len(co) and np.isfinite(v).all()
    if key=='Elevation': assert np.all(v==co[:,2])
    if key=='Habitat':assert len(np.unique(v))>=7
print('Continuous surface,',len(fac),'triangles, elevations',co[:,2].min(),co[:,2].max(),flush=True)

for row in data['landmarks']:
    ob=bpy.data.objects[row['name']]
    assert (ax(row['root'])-ob.location).length<.001
    assert abs(row['scale']-ob.scale.x)<.0001
    assert abs(row['yaw']-ob.rotation_euler.z)<.0001
    assert ob.data.color_attributes.active_color.name=='Field'
    assert len(ob.data.vertices)>20000
for row in data['dens']:
    ob=bpy.data.objects[row['label']]
    assert (ax(row['center'])-ob.location).length<.001
    assert ax(row['axis']).dot(ob.rotation_quaternion@Vector((0,0,1)))>.999
    assert ob['Catalogue']==row['mesh']
for row in data['runs']:
    flow=bpy.data.objects[row['title']+' • Flow']
    assert flow.get('Watercourse')==row['id']
    assert len(flow.data.polygons)>2000
assert sum(1 for x in sc.objects if x.type=='CAMERA')==11
assert sc.camera and sc.camera.data.clip_end>6000
sc.frame_set(1)
dg=bpy.context.evaluated_depsgraph_get()
scatter=[x for x in sc.objects if 'Instances' in x]
species={x['Catalogue'] for x in scatter}
assert len(data["dens"])==44 and len(data["runs"])==12
assert len(species)==30 and {"rainfir","cragpine"}<=species
from pathlib import Path
for texture in ("crowns.png","lamina.png"):
    leaf=next(image for image in bpy.data.images if image.filepath.endswith("/"+texture))
    atlas=Path(__file__).resolve().parents[1]/"Godot/assets/materials"/texture
    assert leaf.packed_file and leaf.packed_file.data==atlas.read_bytes()
    assert leaf.filepath=="//../Godot/assets/materials/"+texture
print('Packed leaf surfaces,',len(species),'resident plant and rock types',flush=True)
expected=sum(x['Instances'] for x in scatter)
assert expected==data['count']-9
for x in scatter:
    assert len(x.data.vertices)==x['Instances'] and len(x.modifiers)==1
    assert np.min(read(x.data.attributes['growth'].data,'value','f4'))>0.
    head=read(x.data.attributes['heading'].data,'value','f4')
    assert np.isfinite(head).all()
    assert x.modifiers[0].type=='NODES'
actual=0
for instance in dg.object_instances:
    if instance.is_instance:
        assert instance.matrix_world.median_scale>0
        actual+=1
print('Active instance count',actual,'of',expected,flush=True)
assert expected==actual
print('Starfall survey passed including nests, ancient trees, 12 watercourses, 11 views and every instance.')

