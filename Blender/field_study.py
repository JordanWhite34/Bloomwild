"""Rebuild the editable island study from tests/island_layout.tscn.
Use Blender 4.3+ with factory settings. Needs no add-ons or network."""
from pathlib import Path
import bpy, json, numpy as np, os, struct, math, sys
from mathutils import Vector, Quaternion
root=Path(__file__).resolve().parent
sys.path.insert(0,str(root))
import build_library as bl
import leaf_atlas, crown_atlas

work=bl.work
data=json.loads((work/'landscape.json').read_text())
art=root.parent/'Godot/art'
sc,_=bl.setup('Starfall • Island survey')
sc.unit_settings.system='METRIC'
sc.unit_settings.scale_length=1.
sc.unit_settings.length_unit='METERS'
sc.render.resolution_x=1920
sc.render.resolution_y=1080
sc.render.resolution_percentage=100
sc.cycles.samples=20
sc.cycles.use_denoising=False
sc.world.color=(.29,.32,.38)
sc['Survey']=json.dumps({k:v for k,v in data.items() if k not in ['groves','creature']})
sc['Coordinates']='Blender (x,y,z) = game (east, north, elevation) = (x,-z,y), metres'
H=np.fromfile(work/'height.flat','<f4').reshape(3201,3201)
C=np.fromfile(work/'moisture.flat','u1').reshape(3201,3201,4)
B=np.fromfile(work/'habitat.flat','u1').reshape(3201,3201)
M=np.fromfile(work/'detail.flat','<f4').reshape(1032,1032)
P=np.fromfile(work/'patches.flat','u1').reshape(50,50)
assert P.max()==17 and P[P>0].size==17 and len(data['dens'])==44
assert len(data['landmarks'])==9 and len(data['runs'])==12

def paint(name,hexcolor=None,rough=.7,texture=False):
    ma=bpy.data.materials.new(name)
    ma.use_nodes=True
    tree=ma.node_tree
    surface=tree.nodes.get('Principled BSDF')
    surface.inputs['Roughness'].default_value=rough
    if hexcolor:
        rgb=tuple(bl.linear(bl.rgb(hexcolor)))+(1.,)
        surface.inputs[0].default_value=rgb
        ma.diffuse_color=rgb
    else:
        color=tree.nodes.new('ShaderNodeVertexColor')
        color.location=(-440,247)
        color.layer_name='Field'
        tree.links.new(color.outputs[0],surface.inputs[0])
    if texture:
        tex=tree.nodes.new('ShaderNodeTexNoise')
        tex.location=(-651,-44)
        tex.inputs['Scale'].default_value=texture
        tex.inputs['Detail'].default_value=6.5
        coord=tree.nodes.new('ShaderNodeTexCoord')
        coord.location=(-861,-51)
        tree.links.new(coord.outputs['Object'],tex.inputs['Vector'])
        bump=tree.nodes.new('ShaderNodeBump')
        bump.location=(-222,-90)
        bump.inputs['Strength'].default_value=.31
        bump.inputs['Distance'].default_value=.073
        tree.links.new(tex.outputs[0],bump.inputs['Height'])
        tree.links.new(bump.outputs[0],surface.inputs['Normal'])
    return ma

ground=paint('Survey • grass, rock, sediment',texture=1.2)
wood=paint('Botanical pigments',texture=7.1)
leaf_atlas.preview_material(wood)
crown_atlas.preview_material(wood)
water=paint('Water • cold sea','#325157',.27,.146)
stream=paint('Water • rapids','#5f7675',.225,2.751)
stone=paint('Water • washed basalt','#524c42',.572,4.627)
froth=paint('Water • foam','#b8c6c3',.398,7.916)
land=bl.collection('01 • Relief')
rivers=bl.collection('02 • Rivers and falls')
giants=bl.collection('03 • Nine ancient crowns')
homes=bl.collection('04 • Nesting grounds')
flora=bl.collection('05 • Woods and outcrops')
models=bl.collection('06 • Botanical sources')
models.hide_render=True
models.hide_viewport=True
cameras=bl.collection('07 • Camera stations')

def xyz(v):return Vector((v[0],-v[2],v[1]))
def convert(v):
    a=v[:,[0,2,1]].copy()
    a[:,1]*=-1
    return a
def flat(a,dt='<f4'):return np.ascontiguousarray(a,dtype=dt).ravel()
def color(me,values):
    ve=me.color_attributes.new('Field','FLOAT_COLOR','POINT')
    raw=np.column_stack((np.clip(bl.linear(values),.0001,1.),np.ones(len(values))))
    ve.data.foreach_set('color',flat(raw))
    me.color_attributes.active_color=ve
def scalar(me,name,values):
    attr=me.attributes.new(name,'FLOAT','POINT')
    attr.data.foreach_set('value',flat(values))
def mesh(name,col,verts,faces=None,material=None,tint=None):
    me=bpy.data.meshes.new(name)
    me.vertices.add(len(verts))
    me.vertices.foreach_set('co',flat(verts))
    if faces is not None and len(faces):
        assert faces.min()>=0 and faces.max()<len(verts),name
        me.loops.add(faces.size)
        me.loops.foreach_set('vertex_index',flat(faces,'<i4'))
        me.polygons.add(len(faces))
        me.polygons.foreach_set('loop_start',np.arange(len(faces),dtype='<i4')*faces.shape[1])
        me.polygons.foreach_set('use_smooth',np.full(len(faces),True,'?'))
    me.update(calc_edges=True)
    ob=bpy.data.objects.new(name,me)
    col.objects.link(ob)
    if tint is not None:color(me,tint)
    if material:me.materials.append(material)
    return ob

def triangles(indices):
    a=indices[:-1,:-1].ravel()
    b=indices[:-1,1:].ravel()
    c=indices[1:,:-1].ravel()
    d=indices[1:,1:].ravel()
    return np.concatenate((np.column_stack((a,c,b)),np.column_stack((c,d,b))))

def relief():
    # All indices are first encoded on a half-metre lattice. The final
    # remap welds adjoining panels. Along a resolution change each coarse
    # cell gets one centre and a fan to all high-resolution edge samples.
    side=6401
    main=np.arange(0,6401,8,dtype='i4')
    indices=main[:,None]*side+main[None,:]
    fine=np.repeat(np.repeat(P!=0,16,axis=0),16,axis=1)
    nearby=np.pad(fine,1)
    seam=~fine&(nearby[:-2,1:-1]|nearby[1:-1,:-2]|nearby[2:,1:-1]|nearby[1:-1,2:])
    mask=(~fine&~seam).ravel()
    facets=[triangles(indices)[np.concatenate((mask,mask))]]
    joins=[]
    for z,x in np.argwhere(seam):
        a=indices[z,x]
        center=a+4*side+4
        loop=[]
        # Counterclockwise after reflecting game Z.
        for base,dz,dx,edge in ((a,1,0,nearby[z+1,x]),(a+8*side,0,1,nearby[z+2,x+1]),
                 (a+8*side+8,-1,0,nearby[z+1,x+2]),(a+8,0,-1,nearby[z,x+1])):
            loop.extend(base+k*(side*dz+dx) for k in range(0,8,1 if edge else 8))
        joins.extend((center,a,b) for a,b in zip(loop,loop[1:]+loop[:1]))
    facets.append(np.asarray(joins,dtype='i4'))
    for z,x in np.argwhere(P):
        steps=np.arange(129,dtype='i4')
        facets.append(triangles((z*128+steps[:,None])*side+x*128+steps[None,:]))
    faces=np.concatenate(facets)
    keys,reverse=np.unique(faces.ravel(),return_inverse=True)
    i,j=keys%side,keys//side
    vi=i//2
    vj=j//2
    h=H[vj,vi].copy()
    for z,x in np.argwhere(P):
        k=int(P[z,x])-1
        f=(i>=x*128)&(i<=x*128+128)&(j>=z*128)&(j<=z*128+128)
        h[f]=M[(k//8)*129+j[f]-128*z,(k%8)*129+i[f]-128*x]
    vertices=np.column_stack((i*.5-1600,1792-j*.5,h))
    rgb=C[vj,vi,:3].astype('f4')/255
    grass=C[vj,vi,3].astype('f4')/255
    slope=np.hypot(*np.gradient(H))[vj,vi]
    rock=np.clip((slope-.24)*2.4,0,1)
    tint=rgb*np.array((.899,.822,.794))
    tint*=.82+.12*np.cos(.117*vertices[:,0:1]+.18*vertices[:,1:2])+.24*grass[:,None]
    tint=tint*(1.-rock[:,None]*.64)+rock[:,None]*np.array((.224,.205,.198))
    wet=1.-np.clip(h/.72,0,1)
    tint*=1.-.401*wet[:,None]
    o=mesh('Starfall • 3.2 km relief',land,vertices,reverse.reshape(-1,3),ground,tint)
    o['detail_tiles']=int((P!=0).sum())
    o['elevation_min']=float(h.min())
    o['elevation_max']=float(h.max())
    o['resolution_m']='4 m overview with 0.5 m river terraces'
    scalar(o.data,'Grass cover',grass)
    scalar(o.data,'Habitat',B[vj,vi].astype('f4'))
    scalar(o.data,'Elevation',h)
    scalar(o.data,'Talus',rock)
    scalar(o.data,'Ground dampness',wet)
    print('Island',len(vertices),'samples',len(faces),'faces',len(joins),'transition triangles',flush=True)
    return o

terrain=relief()
sea=np.array([(-5790,-5598,0),(5790,-5598,0),(5790,5982,0),(-5790,5982,0)],np.float32)
mesh('Sea level',land,sea,np.asarray([[0,1,2,3]],'i4'),water)

# Keep the visible meshes of each watercourse separate. The last two
# buffers are distance proxies and billboard particle emitters in the game.
layers=['Ledges','Flow','Gravel','Foam']
for row in data['runs']:
    col=bl.collection(row['title'],rivers)
    dx,dz=row['delta']
    path=art/('spindrift' if row['falls'] else 'streams')/(row['id']+'.dat')
    with path.open('rb') as f:
        assert struct.unpack('<4sI',f.read(8))==(b'RUN2',6)
        for level in range(6):
            n,idx=struct.unpack('<II',f.read(8))
            if not n:continue
            v=np.fromfile(f,'<f4',3*n).reshape(n,3)
            v[:,0]+=dx
            v[:,2]+=dz
            f.seek(n*44,1)
            faces=np.fromfile(f,'<i4',idx).reshape(-1,3)[:,[0,2,1]]
            if level<4:
                o=mesh(row['title']+' • '+layers[level],col,convert(v),faces,(stone,stream,stone,froth)[level])
                o['Watercourse']=row['id']
        assert f.read(1)==b''

def make_source(key,col):
    import leaf_buffers
    v, _, tint, joints, source = leaf_buffers.arrays((art/'botany'/(key+'.bio')).read_bytes())
    offsets = joints[:,1:3]
    faces = source[:,[0,2,1]]
    ob=mesh(key,col,convert(v),faces,wood,tint)
    crown_atlas.bind_charts(ob.data,offsets)
    return ob

def linked(key,cache,col):
    if key not in cache:
        ob=make_source(key,col)
        cache[key]=ob.data
    else:
        ob=bpy.data.objects.new(key,cache[key])
        col.objects.link(ob)
    ob['Catalogue']=key
    return ob

cache={}
for row in data['landmarks']:
    ob=linked(row['type'],cache,giants)
    ob.name=row['name']
    ob.location=xyz(row['root'])
    ob.rotation_euler.z=row['yaw']
    ob.scale=(row['scale'],)*3
    ob['Crown height']=row['height']
for row in data['dens']:
    ob=linked(row['mesh'],cache,homes)
    ob.name=row['label']
    ob.location=xyz(row['center'])
    ob.rotation_mode='QUATERNION'
    ob.rotation_quaternion=Vector((0,0,1)).rotation_difference(xyz(row['axis'])) @ Quaternion((0,0,1),row['yaw'])
    ob.scale=(row['size'],)*3

def specimen(key):
    # Use the distant meshes as editable instancing sources by default.
    # A source can be swapped out in the modifier without rerolling a grove.
    for suffix in ('_sky','_vista',''):
        if (art/'botany'/(key+suffix+'.bio')).is_file():return key+suffix
    raise ValueError(key)
def instancer(key,rows,source,col):
    points=mesh(key,col,convert(rows[:,:3]))
    scalar(points.data,'growth',rows[:,4])
    scalar(points.data,'heading',rows[:,3])
    points['Catalogue']=key
    points['Source']=source.name
    points['Instances']=len(rows)
    mod=points.modifiers.new('Plant each specimen','NODES')
    tree=bpy.data.node_groups.new('Growth • '+key,'GeometryNodeTree')
    mod.node_group=tree
    tree.interface.new_socket(name='Geometry',in_out='INPUT',socket_type='NodeSocketGeometry')
    s=tree.interface.new_socket(name='Botanical model',in_out='INPUT',socket_type='NodeSocketObject')
    mod[s.identifier]=source
    tree.interface.new_socket(name='Geometry',in_out='OUTPUT',socket_type='NodeSocketGeometry')
    def node(kind,x,y):
        a=tree.nodes.new(kind)
        a.location=(x,y)
        return a
    def pipe(a,i,b,j):tree.links.new(a.outputs[i],b.inputs[j])
    ins=node('NodeGroupInput',-750,304)
    out=node('NodeGroupOutput',320,307)
    plants=node('GeometryNodeInstanceOnPoints',50,307)
    target=node('GeometryNodeObjectInfo',-369,246)
    target.transform_space='ORIGINAL'
    pipe(ins,'Geometry',plants,'Points')
    pipe(ins,'Botanical model',target,'Object')
    pipe(target,'Geometry',plants,'Instance')
    pipe(plants,'Instances',out,'Geometry')
    def read(name,y):
        nd=node('GeometryNodeInputNamedAttribute',-688,y)
        nd.data_type='FLOAT'
        nd.inputs['Name'].default_value=name
        return nd
    angle=node('ShaderNodeCombineXYZ',-260,-108)
    pipe(read('heading',-46),'Attribute',angle,'Z')
    pipe(angle,'Vector',plants,'Rotation')
    pipe(read('growth',-219),'Attribute',plants,'Scale')

focus=bl.collection('Near Rushbank • full detail',flora)
back=bl.collection('Across the island • distant detail',flora)
bigtrees={r['type'] for r in data['landmarks']}
total=len(data['landmarks'])
for key,values in data['groves'].items():
    if key in bigtrees:
        assert len(values)==len([r for r in data['landmarks'] if r['type']==key])
        continue
    rows=np.asarray(values,'f4')
    zone=np.linalg.norm(rows[:,[0,2]]-np.asarray(data['entry'])[None,[0,2]],axis=1)<57.
    for detail,mask,col in ((True,zone,focus),(False,~zone,back)):
        if not mask.any():continue
        resource=key if detail else specimen(key)
        source=make_source(resource,models)
        instancer(key,rows[mask],source,col)
        total+=int(mask.sum())
assert total==data['count'],total
print('Placed',total,'specimens',flush=True)

# A few reproducible perspectives, anchored to the demo at one metre per unit.
def camera(name,eye,aim,width=0,lens=28):
    ob=bpy.data.objects.new(name,bpy.data.cameras.new(name))
    cameras.objects.link(ob)
    ob.location=eye
    ob.rotation_euler=(Vector(aim)-ob.location).to_track_quat('-Z','Y').to_euler()
    ob.data.clip_start=.05 if not width else 5.
    ob.data.clip_end=16000.
    if width:
        ob.data.type='ORTHO'
        ob.data.ortho_scale=width
    else:ob.data.lens=lens
    ob['Focus']=aim
    return ob

center=(0,192,21)
overview=camera('01  Island relief',(580,-2650,3340),center,4250)
camera('02  Entire coast • north up',(0,192,3300),center,5830)
camera('03  Rushbank',(-15.55,-5.71,3.11),(-12.61,7.,1.81),lens=28)
choir=xyz(data['landmarks'][0]['root'])
camera('04  The Choir',choir+Vector((103,-209,76)),choir+Vector((0,0,100)),lens=18)
for i,row in enumerate(data['regions']):
    aim=xyz(row['center'])
    camera('%02d  %s'%(5+i,row['title']),aim+Vector((105,-251,223)),aim,lens=31)
lamp=bpy.data.lights.new('Veiled sun','SUN')
lamp.energy=4.1
lamp.color=(1,.907,.822)
lamp.angle=.115
ob=bpy.data.objects.new(lamp.name,lamp)
cameras.objects.link(ob)
ob.rotation_euler=(.556,-.728,-.462)
sc.camera=overview
sc.world.use_nodes=True
sky=sc.world.node_tree.nodes.get('Background')
sky.inputs[0].default_value=(.43,.511,.594,1)
sky.inputs[1].default_value=.872
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type!='VIEW_3D':continue
        space=area.spaces.active
        space.clip_start=.1
        space.clip_end=16000.
        r=space.region_3d
        r.view_perspective='ORTHO'
        r.view_rotation=overview.rotation_euler.to_quaternion()
        r.view_distance=2840.
        r.view_location=center
        space.shading.show_cavity=False
        space.shading.show_shadows=True
        space.shading.light='STUDIO'
        space.shading.background_type='WORLD'
notes=bpy.data.texts.new('Exploring Starfall')
notes.write("""Use the cameras in collection 07 for an overview, an overhead survey or a
closer look at any of seven regions. Switch from Solid to Material Preview
to see the water, dry stone and leaf textures. Both botanical atlases are
packed in this file. The Lamina attribute selects the chart on each leaf.
All units are metres. East is +X, north is +Y, and Z=0 is sea level. The
highest resolution relief follows the river corridor. Use the vertex attributes
on the main mesh to isolate habitat, elevation, talus or vegetation cover.

The nine ancient crowns and all 44 nests are individual objects. Smaller
plants and rocks are instances on vertices grouped by species. Select a
group under collection 05, enter Edit Mode and move vertices to arrange a
stand. Edit growth or heading on those vertices to adjust size and rotation.
In the modifier, choose a different model to change the species or level of
detail. The models in collection 06 can be unhidden for direct editing.
Exporters and shaders are separate in the source tree. This scene describes
the authored layout. It doesn't run the game's weather, wind or wildlife.
""")
# No library export commands belong in this study.
bpy.data.texts.remove(bpy.data.texts['export_assets.py'])
bpy.context.view_layer.objects.active=terrain
bpy.context.view_layer.update()
bpy.ops.wm.save_as_mainfile(filepath=os.environ.get('BLOOM_LAND',str(root/'Highlands.blend')),compress=True)
