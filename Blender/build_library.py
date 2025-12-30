"""Construct editable Blender libraries from the authoring cages and new anatomies."""
import bpy, math, json, sys, os, time, numpy as np, random, bmesh
from pathlib import Path
from mathutils import Matrix,Vector,Euler,Quaternion
from math import sin,cos,sqrt,pi,tau,atan2,exp
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here))
import export_assets as bake
base=here.parent
work=Path(os.environ.get('BLOOM_STAGE',base/'work'))
cages=json.loads((work/'cages.json').read_text()) if (work/'cages.json').is_file() else {}
catalog=json.loads((base/'Godot/assets/catalog/wilds.json').read_text())
species=catalog['bestiary']
rng=random.Random(46106)
start=time.time()

def xyz(v):
    return (v[0],-v[2],v[1])
def go(v):
    return (v[0],v[2],-v[1])
def rgb(code):
    n=int(code.strip('#'),16)
    return np.array([n>>16,(n>>8)&255,n&255],np.float32)/255
def linear(c):
    return np.where(c<=.04045,c/12.92,((np.maximum(0,c)+.055)/1.055)**2.4)
def vec_attr(mesh,name,values):
    data=mesh.attributes.new(name,"FLOAT_VECTOR","POINT").data
    data.foreach_set("vector",np.ascontiguousarray(values,dtype=np.float32).ravel())

def material():
    mat=bpy.data.materials.new('Starfall • pigment glaze')
    mat.use_nodes=True
    nodes=mat.node_tree.nodes
    nodes.clear()
    o=nodes.new('ShaderNodeOutputMaterial')
    o.location=(430,0)
    shader=nodes.new('ShaderNodeBsdfPrincipled')
    shader.location=(126,15)
    shader.inputs['Roughness'].default_value=.614
    shader.inputs['Specular IOR Level'].default_value=.281
    tex=nodes.new('ShaderNodeVertexColor')
    tex.layer_name='Preview'
    tex.location=(-213,118)
    noise=nodes.new('ShaderNodeTexNoise')
    noise.location=(-533,-135)
    noise.inputs["Scale"].default_value=67.9
    noise.inputs["Detail"].default_value=4.8
    noise.inputs["Roughness"].default_value=.74
    bump=nodes.new('ShaderNodeBump')
    bump.location=(-182,-133)
    bump.inputs["Strength"].default_value=.17
    bump.inputs["Distance"].default_value=.026
    link=mat.node_tree.links.new
    link(tex.outputs[0],shader.inputs[0])
    link(noise.outputs['Fac'],bump.inputs["Height"])
    link(bump.outputs[0],shader.inputs["Normal"])
    link(shader.outputs[0],o.inputs[0])
    return mat
def setup(name):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    sc=bpy.context.scene
    sc.name=name
    sc.render.engine='CYCLES'
    sc.cycles.samples=48
    sc.cycles.use_denoising=False
    sc.world=bpy.data.worlds.new('Mist')
    sc.world.color=(.09,.114,.127)
    sc.render.resolution_x=1800
    sc.render.resolution_y=1170
    sc.render.resolution_percentage=100
    sc.render.filepath='//renders/'
    sc.view_settings.view_transform='AgX'
    sc.view_settings.look='AgX - Medium High Contrast'
    bpy.data.texts.load(str(here/'export_assets.py'))
    for screen in bpy.data.screens:
        for ar in screen.areas:
            for space in ar.spaces:
                if space.type=='FILE_BROWSER' and space.params:
                    # Blender saves the whole buffer, including the previous home directory.
                    limit=space.params.bl_rna.properties['directory'].length_max
                    space.params.directory=b' '*(limit-1)
                    space.params.directory=b'//'
            if ar.type!='VIEW_3D':continue
            s=ar.spaces.active
            s.overlay.show_overlays=False
            s.shading.type='SOLID'
            s.shading.light='STUDIO'
            s.shading.color_type='VERTEX'
            s.shading.show_cavity=True
            s.shading.cavity_type='WORLD'
            s.shading.curvature_ridge_factor=1.15
            s.shading.curvature_valley_factor=1.13
            s.shading.show_shadows=True
    return sc,material()
def collection(title,parent=None):
    c=bpy.data.collections.new(title)
    if parent is None:parent=bpy.context.scene.collection
    parent.children.link(c)
    return c
def mesh_object(key,loc,verts,ids,col,section='fauna',shaded=True,do_export=True):
    me=bpy.data.meshes.new(key+' • control surface')
    pos=verts[:,[0,2,1]].copy()
    pos[:,1]*=-1
    me.vertices.add(len(pos))
    me.vertices.foreach_set('co',np.ascontiguousarray(pos,dtype='<f4').ravel())
    me.loops.add(ids.size)
    me.loops.foreach_set('vertex_index',np.ascontiguousarray(ids,dtype='<i4').ravel())
    me.polygons.add(ids.size//3)
    me.polygons.foreach_set('loop_start',np.arange(0,ids.size,3,dtype='<i4'))
    me.polygons.foreach_set('use_smooth',np.full(len(me.polygons),shaded,dtype=bool))
    me.update(calc_edges=True)
    ob=bpy.data.objects.new(key,me)
    col.objects.link(ob)
    ob.location=loc
    if do_export:
        ob['export_key']=key
        ob['section']=section
    vec_attr(me,'bindings',verts[:,10:13])
    if do_export:
        vec_attr(me,'fixed',verts[:,3:6])
        vec_attr(me,'pigments',verts[:,6:9])
        surf=me.attributes.new('surface',"FLOAT","POINT")
        surf.data.foreach_set('value',np.ascontiguousarray(verts[:,9],dtype=np.float32))
        # Pigment coefficients are kept separate so swatches can be changed live.
        palette=np.stack([rgb('#426d70'),rgb('#c9b58c'),rgb('#c87038')])
        if key.startswith(('iris','pupil')):palette[2]=rgb('#dfa341')
        swatches=linear(verts[:,3:6]+verts[:,6:9]@palette)
    else:
        # The game bakes the same dry coat used in its portable GLBs,
        # including the exact shape, markings and pigment placement.
        assert cages[key].get('pigments')=='linear', 'Refresh the gallery cages from Godot'
        swatches=verts[:,3:6]
        surf=me.attributes.new('Roughness',"FLOAT","POINT")
        surf.data.foreach_set('value',np.ascontiguousarray(verts[:,9],dtype=np.float32))
    color=me.color_attributes.new(name='Preview',type='FLOAT_COLOR',domain='POINT')
    rgba=np.column_stack([swatches,np.ones(len(pos))])
    color.data.foreach_set('color',np.ascontiguousarray(rgba,dtype='<f4').ravel())
    me.color_attributes.active_color=me.color_attributes['Preview']
    me.materials.append(mat)
    return ob
def read(key):
    rows=cages[key]['n']
    with open(work/(key+'.cage'),'rb') as fp:
        verts=np.fromfile(fp,'<f4',rows*13).reshape(rows,13)
        indices=np.fromfile(fp,'<i4')
    return verts,indices

def smooth(ob,name,k,steps):
    m=ob.modifiers.new(name,'SMOOTH')
    m.factor=k
    m.iterations=steps
def subdiv(ob,name,iterations=1):
    # Faces are triangles in the input. The sculpt remains editable.
    m=ob.modifiers.new(name,'SUBSURF')
    m.levels=iterations
    m.render_levels=iterations
    m.quality=3
def distort(ob,name,strength,scale):
    texture=bpy.data.textures.new(name,type='CLOUDS')
    texture.noise_scale=scale
    texture.noise_depth=2
    m=ob.modifiers.new(name,'DISPLACE')
    m.strength=strength
    m.texture=texture
    m.texture_coords='LOCAL'
def finish(path,center,eye,look,span,angle=None):
    scene=bpy.context.scene
    coord=Vector(center)
    for screen in bpy.data.screens:
        for ar in screen.areas:
            if ar.type!='VIEW_3D':continue
            reg=ar.spaces.active.region_3d
            reg.view_location=Vector(look)
            reg.view_rotation=(Vector(look)-Vector(eye)).to_track_quat('-Z','Y')
            reg.view_distance=span
            reg.view_perspective='ORTHO'
    C=collection("Studio • lights and camera")
    cam=bpy.data.cameras.new('Plate camera')
    cam.lens=56
    ob=bpy.data.objects.new('Plate camera',cam)
    ob.location=eye
    ob.rotation_euler=(coord-Vector(eye)).to_track_quat('-Z','Y').to_euler()
    C.objects.link(ob);scene.camera=ob
    for name,pos,power,size,color in [('Key',(-4,-4,6),728,4.63,(1,.792,.62)),('Rim',(2.1,2.3,4.3),909,3.6,(.562,.761,1)),('Fill',(5,-5,2.4),368,3.94,(.9,.96,1))]:
        l=bpy.data.lights.new(name,'AREA')
        l.energy=power;l.size=size;l.color=color
        obj=bpy.data.objects.new(name,l);C.objects.link(obj)
        obj.location=coord+Vector(pos)
        obj.rotation_euler=(coord-obj.location).to_track_quat('-Z','Y').to_euler()
    bpy.ops.wm.save_as_mainfile(filepath=str(here/path),compress=True)
    print('Saved',path,'after',round(time.time()-start,1),'seconds.',flush=True)


# Additional pieces are built with transported cross-sections in Blender.
# All spines are resampled with a Catmull-Rom curve to preserve bony ridges.
class Brush:
    def __init__(self):
        self.verts=[]
        self.faces=[]
    def add(self,p,pig,shine=0,base=(0,0,0),bone=0):
        self.verts.append((*p,*base,*pig,shine,bone,0,0))
        return len(self.verts)-1
    def loft(self,profile,col1,col2,n=14,step=4,flutes=0,bone=0,base=(0,0,0),shine=0):
        rails=[]
        for i in range(len(profile)-1):
            a,b,c,d=[np.array(profile[j],np.float64) for j in [max(0,i-1),i,i+1,min(len(profile)-1,i+2)]]
            for k in range(step):
                t=k/step
                rails.append(b+.5*t*(c-a+t*(2*a-5*b+4*c-d+t*(3*b-a-3*c+d))))
        rails.append(np.array(profile[-1]))
        prev=None
        ref=Vector((1,0,0))
        for i,p in enumerate(rails):
            t=i/(len(rails)-1)
            origin=Vector(p[:3])
            normal=(Vector(rails[min(i+1,len(rails)-1)][:3])-Vector(rails[max(0,i-1)][:3])).normalized()
            if abs(normal.dot(ref))>.982:ref=Vector((0,0,1))
            side=normal.cross(ref).normalized()
            ref=side.cross(normal).normalized()
            row=[]
            for j in range(n):
                a=tau*j/n
                grain=1+flutes*(.61*sin(a*6+t*1.4)+.389*sin(8.6*pi*t+.43*sin(a*3)))
                width=max(.00016,p[3])
                depth=max(.00016,p[4]) if len(p)>4 else width
                point=origin+(ref*(cos(a)*width)+side*(sin(a)*depth))*grain
                k=min(1,max(0,t+.033*sin(13*t+j*.42)))
                color=(np.array(col1)*(1-k)+np.array(col2)*k)*grain
                row.append(self.add(point,color,shine,base,bone))
            if prev:
                for j in range(n):
                    a,b=prev[j],prev[(j+1)%n]
                    c,d=row[j],row[(j+1)%n]
                    self.faces.extend([(a,b,c),(c,b,d)])
            prev=row
    def data(self):
        return np.array(self.verts,np.float32),np.array(self.faces,np.int32)
def pieces():
    # Orient out from the mount at Y=0. These parts can be attached anywhere.
    colors=(.55,.08,.09),(.06,.58,.39)
    b=Brush()
    b.loft([(0,-.147,0,.103),(0,.014,.009,.116),(.067,.22,-.017,.078),(.13,.408,-.073,.057),(.253,.704,-.17,.052),(.29,.863,-.42,.046),(.195,.998,-.66,.031),(.037,1.06,-.813,0)],*colors,18,5,.127)
    for i in range(4):
        x=[.074,.136,.236,.282][i]
        y=[.24,.384,.673,.85][i]
        z=[-.035,-.078,-.17,-.413][i]
        s=.72+.24*sin(i*2.61)
        b.loft([(x,y,z,.056*s),(x+.048,y+.115,z+.058,.044*s),(x+.031,y+.21*s,z+.16,.029*s),(x-.024,y+.38*s,z+.197,.012*s),(x-.033,y+.491*s,z+.161,0)],*colors,13,3,.134)
    yield 'detail_branch',b.data()
    b=Brush()
    curve=[]
    for j in range(20):
        t=j/19
        a=-1.151+5.5*t
        r=.478-.218*t
        curve.append((.062+.32*sin(t*2.116),.377+sin(a)*r,-.222-cos(a)*r,.151*(1-t**1.197)))
    b.loft(curve,(.47,.137,.13),(.011,.826,.178),18,3,.132)
    for i in range(9):
        p=curve[1+i]
        q=Vector(curve[i+2][:3])
        axis=(q-Vector(curve[i][:3])).normalized()
        ridges=[(*list(Vector(p[:3])+axis*d),p[3]*k)for d,k in [(-.026,1),(-.014,1.117),(.006,1.098),(.021,.972)]]
        b.loft(ridges,(.422,.111,.126),(.268,.333,.212),18,2,.069)
    yield 'detail_ram',b.data()
    b=Brush()
    for i in range(13):
        a=i*2.4
        x=.246*sin(a)*sqrt(i/13)
        z=.199*cos(a)*sqrt(i/13)
        y=.16*(1-i/14)
        b.loft([(x,-.08,z,.063,.082),(x,y*.68,z-.023,.081,.121),(x*1.13,y+.059,z-.071,.066,.096),(1.31*x,y+.106,z-.145,.035,.056),(x*1.37,y+.133,z-.232,0,0)],(.397,.061,.04),(.06,.24,.775),13,2,.061)
    yield 'detail_scales',b.data()
    b=Brush()
    for i in range(27):
        x=rng.uniform(-.17,.17)
        z=rng.uniform(-.177,.17)
        l=rng.uniform(.229,.521)
        w=rng.uniform(.013,.027)
        b.loft([(x,-.047,z,w),(x,.031,z,w*1.052),(1.063*x,l*.476,z-l*.241,w*.811),(1.261*x,l*.811,z-l*.48,w*.436),(x*1.54,l,z-l*.74,.0002)],(.52,.018,.11),(.12,.121,.786),8,2,.054)
    yield 'detail_bristles',b.data()
    b=Brush()
    for i in range(3):
        z=.11-i*.102;h=.1+sin(i*1.66)*.053
        b.loft([(0,-.064,z,.158,.044),(0,.046,z,.173,.047),(0,h,z-.052,.127,.036),(0,h+.012,z-.086,.063,.014),(0,h-.025,z-.131,0,0)],(.35,.121,.14),(.191,.101,.824),18,4,.03)
    yield 'detail_gills',b.data()
    b=Brush()
    b.loft([(0,-.113,0,.041),(0,.021,-.006,.06),(.157,.141,-.066,.042),(.267,.257,-.161,.034),(.361,.367,-.147,.023),(.443,.518,.001,.012),(.412,.614,.118,.001)],(.171,.061,.178),(.06,.518,.62),12,5,.076)
    b.loft([(.419,.559,.062,.008),(.419,.583,.091,.059),(.417,.606,.118,.074),(.412,.644,.158,.048),(.409,.671,.207,0)],(.1,.05,.764),(0,.791,.283),16,4,.016,shine=-.78)
    yield 'detail_lure',b.data()
    b=Brush()
    for i in range(3):
        side=i-1
        b.loft([(.087*side,-.101,.112,.057,.042),(.113*side,.039,.077,.066,.081),(.187*side,.341,-.078,.047,.069),(.21*side,.474,-.238,.022,.052),(.154*side,.526,-.437,0,0)],(.41,.015,.24),(.041,.689,.32),12,4,.1)
    yield 'detail_barbs',b.data()
    # Folded, keeled scutes, in four overlapping layers.
    b=Brush()
    for i in range(4):
        wi=.21-i*.025
        z=.226-i*.151
        a=.037+i*.02
        b.loft([(0,-.083,z+.071,.082,.041),(0,a,z+.051,wi,.094),(0,a+.076,z-.03,wi*.922,.083),(0,a+.066,z-.136,wi*.63,.061),(0,a+.053,z-.227,0,0)],(.446,.044,.146),(.071,.168,.706),18,4,.086)
    yield 'detail_armor',b.data()
    # A continuous dark ridge across the top of a joint.
    b=Brush()
    b.loft([(0,-.071,.086,.071,.056),(0,.021,.077,.094,.084),(.016,.054,.006,.083,.097),(0,.089,-.098,.053,.072),(-.004,.147,-.256,0,0)],(.62,.041,.116),(.18,.138,.552),12,3,.102)
    yield 'ridge',b.data()
    b=Brush()
    # Long feather with a raised quill and uneven barbs.
    b.loft([(0,-.056,.011,.009,.011),(0,.073,-.011,.011,.013),(.012,.223,-.061,.009,.011),(.022,.454,-.127,.005,.006),(.016,.66,-.278,0,0)],(.31,.154,.165),(.025,.79,.196),7,3,.03)
    for i in range(22):
        t=i/22
        w=(.073+.021*sin(t*4.21))*(1-t**3)
        y=.071+t*.51;z=-.006-t*.149-.067*t*t
        for side in [-1,1]:
            d=rng.uniform(.85,1.121)
            b.loft([(.016*t,y,z,.019,.008),(.016*t+w*side*d*.733,y+.071,z-.041,.024,.011),(w*side*d,y+.12,z-.079,.001,.001)],(.346,.061,.29),(.079,.23,.727),6,1,.07)
    yield 'detail_feather',b.data()

def anatomy():
    from additions import inventory
    from facial_organs import forms
    global sc,mat
    sc,mat=setup('Bloomwild • Anatomical studio')
    groups={x:collection(x)for x in ['01 • Sensory','02 • Dentition','03 • Feet','04 • Display','05 • Mount library','06 • Feeding and respiration']}
    for i,(key,value) in enumerate([(k,read(k))for k,v in cages.items()if v['group']=='anatomy']+list(pieces())+list(inventory(Brush))+list(forms(Brush))):
        num=5 if key.startswith(('rostrum_','nose_')) else 4 if key.startswith('detail_') else 3 if key.startswith(('wing','tail','crest')) else 2 if key.startswith(('paw','claw')) else 1 if key.startswith(('jaw','lip','teeth','nose','tusks','beak')) else 0
        verts,ix=value
        op=mesh_object(key,(0,0,0),verts,ix,list(groups.values())[num])
        if key.startswith(('jaw','beak','nose','lips','brow','cheek','crest_frills','tusks','ears_short_point','ears_tall_point','teeth_fangs','paw_','claw_','tail_sting','socket')):
            subdiv(op,'Tissue • contour',1)
        if key.startswith(('ears','nose','crest','jaw','cheeks','tail','detail_plates','detail_horns','paw')):
            distort(op,'Hide • natural variation',.0063,.0481)
        if key.startswith(('wing','nape','whiskers')):
            smooth(op,'Membrane • relax',.058,2)
        p=Vector([(lo+hi)/2 for lo,hi in zip(np.min(verts[:,:3],axis=0),np.max(verts[:,:3],axis=0))])
        row,col=divmod(i,10)
        factor=1.136/max(.2,max(op.dimensions))
        op.scale=(factor,)*3
        op.location=Vector(((col-4.5)*1.61,0,(4-row)*1.51))-Vector(xyz(p))*factor
    bake.BASE=base
    bake.export_all()
    finish('Anatomy.blend',(0,0,0),(-2,-26,6),(0,0,0),10.45)

def habitat():
    import botany, guilds, brood, leaf_atlas, finds, landflowers
    global sc,mat
    sc,mat=setup('Bloomwild • Starfall botanical archive')
    if not leaf_atlas.OUTPUT.is_file() or '--leaves' in sys.argv:leaf_atlas.bake()
    leaf_atlas.preview_material(mat)
    for source in ('botany.py','guilds.py','leaf_atlas.py','underwood.py'):
        bpy.data.texts.load(str(here/source))
    plants=collection('01 • Trees and monuments')
    ground=collection('02 • Undergrowth')
    icons=collection('03 • Food, fossils and ruins')
    low=collection('04 • Distance models')
    fields_to_grow=[k for k,v in cages.items() if v['group']=='botany']
    fields_to_grow.extend(brood.EXTRA)
    fields_to_grow.extend(finds.EXTRA)
    fields_to_grow.extend(k for k in guilds.MODELS if k not in cages)
    ridgeline=[name+'_vista' for name in (*botany.TREE,*guilds.TREES,*botany.MONUMENTS)]
    # Every herb has a smaller companion model. Folded blades carry
    # cutout UVs, which must stay on one chart down to the last leaf.
    field_models=[key+'_field' for key in fields_to_grow
                  if key.startswith('flora_') and key not in ('flora_rock','flora_scatter')]
    fields_to_grow.extend(ridgeline+field_models)
    for i,key in enumerate(fields_to_grow):
        cl=low if key in field_models or key.endswith('far') or key in ridgeline else ground if key.startswith('flora') else icons if key in brood.EXTRA or key in finds.EXTRA or key.startswith(('sunfruit','berry','meat','nest','bloom','bud','fossil')) else plants
        row,col=divmod(i,9)
        fields=landflowers.produce(key) or finds.produce(key) or brood.produce(key) or guilds.produce(key) or botany.produce(key) or read(key)
        op=mesh_object(key,((col-4)*4.17,row*4.15,0),*fields,cl,section='botany')
        leaf_atlas.preview_charts(op.data,fields[0])
        if key in field_models or key+'_field' in field_models:
            op['export_exact']=True
        elif key in ridgeline or (key.endswith('_far') and key[:-4]+'_vista' in ridgeline):
            # Keep the connected fork and crown charts on each authored tier.
            op['export_exact']=True
            if key.endswith('_far'):
                op['export_shadow']=True
        elif key in botany.TREE or key in guilds.TREES or key in botany.MONUMENTS:
            # A shadow caster must carry complete masks across the folds
            # of each leaf. Reuse the intact mid-range branch geometry.
            op['export_exact']=True
        elif key in guilds.BOULDERS or key in guilds.PILLARS:
            # The planes of a jointed rock need fewer polygons in shadow.
            op['shade_ratio']=min(.308,(2550 if key in guilds.PILLARS else 1090)*3/len(fields[1]))
        elif key in finds.EXTRA or key=='fossil':
            op['export_exact']=True
        elif key=='meat':
            op['field_ratio']=.23
        print(key,len(fields[0]),"verts",len(fields[1])//3,"triangles",flush=True)
        if key=='horizon':
            distort(op,'Geology • weathering',.134 if key!='horizon' else 1.96,.381 if key!='horizon' else 4.6)
        op.scale=(min(4.4,3.576/max(.14,max(op.dimensions))),)*3
    broods=collection('05 • Family nests')
    for i,key in enumerate(botany.NESTS):
        fields=brood.nest(key)
        op=mesh_object('nest_'+key,((i-3)*4.177,-4.91,0),*fields,broods,section='botany')
        leaf_atlas.preview_charts(op.data,fields[0])
        op.scale=(.80,)*3
    bake.BASE=base
    bake.export_all()
    finish('Starfall.blend',(0,11,1),(0,-38,39),(0,11,1),26.66)

if __name__=='__main__':
    # Check every requested library before touching an editable file.
    for group,skip in [('anatomy','--botany'),('botany','--anatomy')]:
        if skip in sys.argv:continue
        selected=[k for k,v in cages.items() if v['group']==group]
        if not selected or any(not (work/(k+'.cage')).is_file() for k in selected):
            raise RuntimeError(f'Missing {group} cages in {work}. Run npm ci and npm run generate in tools first.')
    if '--botany' not in sys.argv:anatomy()
    if '--anatomy' not in sys.argv:habitat()

