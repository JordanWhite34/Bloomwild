"""Build a rigged reference gallery for sculpting and posing in Blender."""
import bpy, json, numpy as np, sys, math, os
from pathlib import Path
from mathutils import Vector, Matrix
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here))
import build_library as bl
bl.cages=json.loads((bl.work/'gallery.json').read_text())
bl.sc,bl.mat=bl.setup('Bloomwild • Living anatomy')
sc=bl.sc
tree=bl.mat.node_tree
attr=tree.nodes.new('ShaderNodeAttribute')
attr.attribute_name='Roughness'
attr.location=(-239,401)
shader=next(n for n in tree.nodes if n.type=='BSDF_PRINCIPLED')
tree.links.new(attr.outputs['Fac'],shader.inputs['Roughness'])
frame=bl.collection('01 • Six ancestors')
plans=bl.collection('02 • Body plans')
fauna=bl.collection('03 • Wildlife')
epics=bl.collection('04 • Colossus')
studies=bl.collection('05 • Builder and sea studies')
def pt(v):return Vector(bl.xyz(v))
def make_skeleton(ob,root,name,r,collection,verts):
    am=bpy.data.armatures.new(name+' • skeleton')
    rig=bpy.data.objects.new(name+' • armature',am)
    collection.objects.link(rig)
    rig.location=root
    bpy.context.view_layer.objects.active=rig
    am.display_type='OCTAHEDRAL'
    bpy.ops.object.mode_set(mode='EDIT')
    desc={}
    def bone(n,tag,head,tail,parent=-1):
        b=am.edit_bones.new(tag)
        b.head=pt(head);b.tail=pt(tail)
        if (b.tail-b.head).length<.002:b.tail+=Vector((0,-.045,0))
        if parent>=0:b.parent=am.edit_bones[desc[parent]]
        b.use_connect=False
        # Planted legs use independently stretched segments. Reaching arms
        # are FK chains which inherit the expanding chest and wrist.
        if 6<=n<=23 or 32<=n<=37:
            limb=n-(6 if n<12 else 12 if n<18 else 18 if n<24 else 32)
            if not r['legs'][limb]['hand']:b.inherit_scale='NONE'
        desc[n]=tag
    g=r['g'];h=r['head'];c=r['core'];tail=r['tail']
    # The breath expands the ribcage in model X/Y/Z. Keeping the trunk
    # bone aligned with that basis preserves its three independent scales.
    bone(0,'Trunk',c,[c[0],c[1],c[2]+.46])
    bone(29,'Pelvis',[0,c[1],-.24],tail[0],0)
    bone(30,'Thorax',[0,c[1],.24],r['neck'],0)
    bone(31,'Atlas',r['neck'],h,30)
    bone(1,'Cranium',h,[0,h[1],h[2]+.51],31)
    j=r['jaw']; e=r['eyes']
    bone(2,'Eyes',e,[0,e[1]+.18,e[2]],1)
    for eye in r.get('orbits',[]):
        idx=eye['bone']
        origin=Vector(eye['center'])
        direction=Vector(eye['axis'])
        iris=Vector(eye['pupil'])
        tag=str((idx-46)//4+1)
        bone(idx,'Orbit.'+tag,origin,origin+.083*direction,1)
        bone(idx+1,'Pupil.'+tag,iris,iris+.035*direction,idx)
        for o,sign in [(2,1),(3,-1)]:
            at=origin+Vector((0,.042*sign,0))
            bone(idx+o,('Upper lid.' if sign>0 else 'Lower lid.')+tag,at,at+.045*direction,1)
    bone(3,'Mandible',j,[0,j[1]-.12,j[2]+.59],1)
    for i in [0,1]:
        s=['.L','.R'][i]
        a=r['ears'][i];w=r['wings'][i]
        bone(4+i,'Pinna'+s,a,[a[0]*1.51,a[1]+.226,a[2]-.228],1)
        bone(26+i,'Scapula'+s,w,[w[0],w[1],w[2]-.571],30)
        direction=1 if i else -1
        a=[w[0]+direction*.612,w[1]+.31,w[2]-.02]
        bone(38+i,'Flight fan'+s,a,[a[0],a[1],a[2]-.729],30)
        a=r['rostral_bones'][i]
        bone(40+i,'Maxilla'+s,a,[a[0]+direction*.211,a[1]-.117,a[2]+.326],1)
    for i in range(3):
        a=r['rostral_bones'][i+2]
        b=r['rostral_bones'][i+3] if i<2 else [a[0],a[1]-.239,a[2]+.153]
        bone(42+i,'Proboscis.'+str(i+1),a,b,1 if not i else 41+i)
    a=r['rostral_bones'][5]
    bone(45,'Tongue',a,[a[0],a[1]-.067,a[2]+.216],3)
    for i,k in enumerate([24,25,28]):
        bone(k,'Caudal.'+str(i+1),tail[i],tail[i+1],[0,24,25][i])
    for i,row in enumerate(r['legs']):
        if row.get('off'):continue
        side='.L' if row['side']<0 else '.R'
        part='Hind' if row['rear'] else 'Fore' if i>=len(r['legs'])-2 else 'Mid'
        parent=29 if row['rear'] else 30
        a,b,c,d=[row[k]for k in ['hip','knee','heel','foot']]
        bone(6+i,part+' upper'+side,a,b,parent)
        bone(12+i,part+' lower'+side,b,c,6+i)
        bone(32+i,part+' hock'+side,c,d,12+i)
        bone(18+i,part+' digits'+side,d,[d[0],d[1]-.075,d[2]+.204],32+i)
    # A fitted part can be the parent of another. Resolve those dependencies
    # after the trunk, toe pads, mandibles and native wing sockets exist.
    pending=r['joints'].copy()
    while pending:
        before=len(pending)
        for n,tag,a,z,parent in pending.copy():
            if parent not in desc and parent>=0:continue
            assert n not in desc,(name,tag,n)
            bone(n,tag,a,z,parent)
            pending.remove([n,tag,a,z,parent])
        assert len(pending)<before,(name,pending)
    bpy.ops.object.mode_set(mode='OBJECT')
    ob.parent=rig; ob.location=(0,0,0)
    for index,tag in desc.items():
        weights=np.where(verts[:,10]==index,1-verts[:,12],0)+np.where(verts[:,11]==index,verts[:,12],0)
        v=ob.vertex_groups.new(name=tag)
        # Quantise only the Blender paint groups. The source bindings
        # attribute on each vertex retains the unrounded Godot weights.
        selected=np.flatnonzero(weights>0)
        packed=(np.clip(weights[selected],0.,1.)*4095).round().astype(np.int32)
        sorted_ids=np.argsort(packed)
        bins,offsets=np.unique(packed[sorted_ids],return_index=True)
        for w,group in zip(bins,np.split(selected[sorted_ids],offsets[1:])):
            if w>0:v.add(group.tolist(),float(w)/4095,'REPLACE')
    mod=ob.modifiers.new('Anatomy • linear blend','ARMATURE')
    mod.object=rig
    rig.show_in_front=True
    ob['blueprint']=json.dumps(g)
    ob['provenance']='Bloomwild • live Godot model'
    used=set(int(n) for n in np.concatenate((verts[verts[:,12]<.999,10],verts[verts[:,12]>.001,11])))
    assert not used.difference(desc), (name,used.difference(desc))
    return rig,desc

# Godot stores world-space deformation matrices. Change the coordinate
# system once and solve for each Blender bone's local pose relative to rest.
def add_motion(rig,order,key):
    matrices=np.fromfile(bl.work/(key+'.pose'),'<f4').reshape(97,-1,4,3)
    assert matrices.shape[1]==bl.cages[key]['joints']
    change=Matrix(((1,0,0,0),(0,0,-1,0),(0,1,0,0),(0,0,0,1)))
    back=change.inverted()
    prev={}
    lookup={tag:i for i,tag in order.items()}
    rests={i:rig.data.bones[tag].matrix_local.copy() for i,tag in order.items()}
    invrest={i:m.inverted() for i,m in rests.items()}
    for i,tag in order.items():
        rig.pose.bones[tag].rotation_mode='QUATERNION'
    for t,frame in enumerate(matrices):
        # Every frame remains editable at twenty-four samples per second.
        deform={}
        for i,tag in order.items():
            bone=rig.pose.bones[tag]
            m=Matrix(frame[i,:3]).transposed().to_4x4()
            m.translation=Vector(frame[i][3])
            native=change@m@back
            deform[i]=native
            relative=deform[lookup[bone.parent.name]].inverted()@native if bone.parent else native
            local=invrest[i]@relative@rests[i]
            # Godot solves the four leg segments in world space with separate
            # longitudinal scale. A stretched femur never stretches the foot.
            if bone.parent and bone.bone.inherit_scale=='NONE':
                p=lookup[bone.parent.name]
                local=bone.bone.convert_local_to_pose(native@rests[i],rests[i],parent_matrix=deform[p]@rests[p],parent_matrix_local=rests[p],invert=True)
            pos,rot,scale=local.decompose()
            if i in prev and rot.dot(prev[i])<0:rot.negate()
            prev[i]=rot.copy()
            bone.location=pos
            bone.rotation_quaternion=rot
            bone.scale=scale
            for field in ('location','rotation_quaternion','scale'):
                bone.keyframe_insert(data_path=field,frame=t+1,group=tag)
    rig.animation_data.action.name=bl.cages[key]['name']+' | call, walk, run, bite'

groups={'Frame':(frame,0),'Blueprint':(plans,1),'Species':(fauna,2),'Epic':(epics,3),'Study':(studies,4)}
# Arrange complete rows so each collection can be isolated in the outliner.
base_row=0
for category,(group,sequence) in groups.items():
    rows=[key for key in bl.cages if key.startswith('Gallery_'+category+'_')]
    if category=='Frame':
        rows.sort(key=lambda k:['stalker','piper','veil','littoral','dust','flint'].index(k[14:]))
    for i,key in enumerate(rows):
        row,col=divmod(i,4)
        name=bl.cages[key]['name']
        if category=='Blueprint':name+=' • adult'
        section=bl.collection(name,group)
        root=Vector(((row+base_row)*6.43,col*8.181,0))
        v,ix=bl.read(key)
        # The field guide carries the actual smoothed studio normals.
        # Input columns 6:9 in the general library are pigment modifiers.
        normals=v[:,[6,8,7]].copy()
        normals[:,1]*=-1
        v[:,6:9]=0
        ob=bl.mesh_object(key,root,v,ix,section,do_export=False)
        ob.name=name+' • coat and features'
        ob['gallery_key']=key
        ob['body_kind']=category
        ob.data.normals_split_custom_set_from_vertices(normals)
        rig,order=make_skeleton(ob,root,name,bl.cages[key]['rig'],section,v)
        add_motion(rig,order,key)
        print('Rigged',name,len(order),'bones',len(v),'vertices',flush=True)
        if category=='Frame' and i==0:hero=rig
    base_row+=math.ceil(len(rows)/4)
bpy.context.view_layer.objects.active=hero
hero.select_set(True)
sc.frame_start=1;sc.frame_end=97;sc.render.fps=24
for label,at in [('Call',1),('Walk',24),('Run',55),('Bite',86)]:sc.timeline_markers.new(label,frame=at)
sc.frame_set(1)
note=bpy.data.texts.new('About the field guide')
note.write('Bloomwild / Field Guide\n\nSix ancestors, adult body plans, island wildlife, the Ridgeback Colossus and three studies from the builder and the sea. Select Copper mantle to study a single horn repeated from neck to tail. Each named collection contains a weighted mesh and an armature. Press Space for the four-second performance from Godot, or switch the armature to Rest Position to sculpt. The meshes store their editable blueprints as custom properties. The game computes markings and material response in shaders. Blender previews the dry coat as vertex color with a per-vertex Roughness attribute.\n')
bl.finish(Path(os.environ.get('BLOOM_GALLERY','Field Guide.blend')),(0,.16,1.13),(-7.67,-3.47,2.56),(0,.06,1.21),4.89)
