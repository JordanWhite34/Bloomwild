"""Longwater burn, flood shelves and shingle.

python3 Blender/ford.py reads the current micro-relief survey and prepares
the two extra batched meshes. Add --blend to prepare the Blender scene too.
Keep the existing channels in place. Only ford.dat and Ford.blend change.
"""
from pathlib import Path
from random import Random
from math import cos, sin, atan2
import sys, json, struct, subprocess, tempfile
import numpy as np
HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
import streams
from streams import v3, unit, length, mix, ease, Mesh, grid_faces, normals
ART=HERE.parent/'Godot'/'art'
SITE=np.array([-15.2,8.4])
ESTUARY=ART/'streams'
SURVEY=np.array(next(r['course'] for r in json.loads(
    (ESTUARY/'catchments.json').read_text()) if r['id']=='longwater'))[::-1]


def load_tables():
    import zstandard
    raw=zstandard.ZstdDecompressor().decompress((ART/'highlands'/'micro.dat').read_bytes())
    return np.frombuffer(raw,'u1',2500).reshape(50,50),np.frombuffer(raw,'<f4',offset=2500).reshape(1032,1032)


def land(xz):
    """Sample the same half-metre triangles that will be drawn in game."""
    px,pz=np.moveaxis(xz,-1,0)
    x,z=px+1600.,pz+1792.
    index=CELLS[(z//64).astype(int),(x//64).astype(int)].astype(int)-1
    assert (index>=0).all()
    s=np.clip(x%64*2.,.0,127.9999)
    t=np.clip(z%64*2.,.0,127.9999)
    i=(index%8)*129+s.astype(int)
    j=(index//8)*129+t.astype(int)
    u,v=s%1.,t%1.
    return (MICRO[j,i]*np.maximum(0.,1.-u-v)
            +MICRO[j+1,i+1]*np.maximum(0.,u+v-1.)
            +MICRO[j,i+1]*np.minimum(u,1.-v)
            +MICRO[j+1,i]*np.minimum(v,1.-u))


def flow(z):
    return (np.interp(z,SURVEY[:,1],SURVEY[:,i]) for i in (0,2,4))


def bank(z,side):
    x,width,level=flow(z)
    p=np.array([x,z])
    # Search out from the restored thalweg. The deposits follow the
    # shoreline rather than the simple radius of the original section.
    trace=np.linspace(.36*width,1.31*width+.86,73)
    chart=p+np.c_[trace*side,trace*.0]
    levels=land(chart)
    edge=np.argmin(np.abs(levels-level))
    return chart[edge]


class Fold:
    tag='ford'
    title='Longwater'
    stone=streams.Reach.stone

    def __init__(self):
        self.shelf=Mesh()
        self.shingle=Mesh()
        self.empty=Mesh()
        self.rng=Random(5871917)
        self.ledges()
        self.bars()

    def models(self):
        return [self.shelf,self.empty,self.shingle]

    def bed(self,q,yaw,radius,width,rise,dip=.0,green=.5,chip=False,tilt=None):
        if length(q-SITE)<2.55+max(radius,width):return
        if q[0]>-8.9 or q[0]<-47.:return
        h=land(q)
        _,_,level=flow(q[1])
        wet=float(.886-.427*ease(.071,.83,h-level))
        # Weathered tips slope into the bank. Long-axis layers split
        # against the plane instead of hovering clear of the channel.
        k=max(.23,min(.693,.68*radius))
        axis=np.eye(2)*k
        gradient=(land(q+axis)-land(q-axis))/(2.*k)
        lean=np.clip(gradient,-.517,.517)*.841
        if tilt is not None:lean+=tilt
        self.stone(v3(q,h-dip*rise),[radius,rise,width],yaw,wet,
                   not chip,chip,green,lean)
        mesh=self.shingle if chip else self.shelf
        pts,norm,t,b,c,indices=mesh.blocks[-1]
        b,c=b.copy(),c.copy()
        amount=land(pts[:,[0,2]])
        # Lower the uphill face into the parent slab. Retain the long
        # joint planes and blend out the biggest local height changes.
        top=.491 if chip else .642
        gap=np.max(pts[:,1]-amount)
        if gap>top:
            pts[:,1]-=gap-top
        dry=1.-ease(.0,.303,pts[:,1]-level)
        c[:,0]=np.maximum(c[:,0],dry*.962)
        c[:,1]*=.841
        b[:,0]*=.86+.14*ease(.01,.136,pts[:,1]-amount)
        mesh.blocks[-1]=(pts,norm,t,b,c,indices)

    def ledges(self):
        r=self.rng
        # Metres X/Z along the exposure, strike, width perpendicular
        # to strike and maximum exposed thickness. Low around the ford.
        layers=[
          (-24.39,2.1,1.16,.86,.39,.26),(-25.8,5.32,1.23,.78,.4,.224),
          (-25.04,7.54,1.37,1.07,.48,.271),(-26.46,11.63,1.53,1.23,.51,.316),
          (-26.36,14.718,1.25,.968,.614,.324),
          (-26.49,16.38,1.03,1.143,.812,.427),(-25.941,17.23,.969,1.376,.74,.436),
          (-25.406,18.71,1.07,1.741,.693,.496),(-24.56,20.08,1.094,1.36,.876,.491),
          (-23.23,21.447,1.282,1.341,.75,.578),(-22.46,23.9,1.778,.788,.516,.354),
          (-23.411,26.7,1.94,1.32,.731,.451),(-24.43,29.38,1.714,1.26,.71,.376),
          (-23.72,32.84,1.97,1.13,.617,.366),(-25.309,36.51,1.71,1.18,.485,.274),
          (-28.714,15.47,.672,.773,.462,.273),(-29.89,18.96,.682,1.47,.42,.319),
          (-32.86,20.45,.867,.881,.73,.317),(-33.397,17.63,.922,1.148,.411,.257),
          (-37.23,16.747,.789,.98,.42,.163),(-40.71,15.33,1.08,.86,.33,.159),
          (-42.89,20.51,1.3,1.15,.492,.26),(-35.64,22.34,.898,1.16,.57,.421),
          (-14.71,.724,1.621,.531,.277,.17),(-14.716,3.69,1.847,.617,.26,.194),
          (-16.17,8.06,1.776,.615,.396,.194),(-15.72,13.37,1.797,.968,.483,.267),
          (-14.162,17.71,1.112,.981,.61,.317),(-13.946,20.67,1.46,1.161,.74,.384),
          (-12.08,25.22,1.378,1.22,.731,.454),(-12.684,29.542,1.241,1.178,.634,.329),
          (-13.473,32.751,1.847,.913,.373,.256)]
        for i,(x,z,angle,long,wide,thick) in enumerate(layers):
            center=np.array([x,z])
            along=np.array([cos(angle),sin(angle)])
            cross=np.array([-along[1],along[0]])
            green=r.uniform(.31,.897)
            tilt=cross*r.uniform(-.25,.22)+along*r.uniform(-.128,.137)
            # Dominant exposed sill with adjacent splinters, then
            # the apron of stones weathered from it.
            for k in range(7):
                delta=(along*r.uniform(-1.2,1.22)*long+cross*r.uniform(-1.473,1.047)*wide)
                q=center+delta*min(1,k)
                a,b,h=([1.,1.,1.] if k==0 else
                       [r.uniform(.346,.866),r.uniform(.173,.674),r.uniform(.381,.834)])
                self.bed(q,angle+r.uniform(-.163,.161),a*long,b*wide,h*thick,
                         r.uniform(.079,.451),green,False,tilt)
            for k in range(13):
                q=center+along*r.uniform(-1.81,1.76)*long+cross*r.uniform(-2.231,2.18)*wide
                factor=r.uniform(.054,.378)
                self.bed(q,angle+r.uniform(-.39,.41),factor*long,factor*wide,
                    thick*factor*r.uniform(.717,1.364),r.uniform(.0,.096),green,True)

    def bars(self):
        r=self.rng
        # Unequal fingers of shingle fill the lee of each exposed turn.
        for side,stops in [(-1.,[-.761,2.41,4.21,8.57,10.23,12.4,14.8,16.51,17.4,18.76,19.87,
                                  21.7,23.45,25.43,26.7,29.67,33.45,38.87]),
                           (1.,[-1.4,1.54,3.37,5.82,7.67,9.51,11.11,14.89,16.67,18.23,19.88,
                                21.44,23.56,24.71,27.31,29.08,31.12,35.18,36.43])]:
            for z in stops:
                edge=bank(z,side)
                flow_dir=unit(bank(z+.66,side)-bank(z-.66,side))
                outer=np.array([flow_dir[1],-flow_dir[0]])*side
                yaw=atan2(flow_dir[1],flow_dir[0])
                wide=r.uniform(.381,1.191)
                scale=r.uniform(.071,.163)
                for n in range(r.randint(17,36)):
                    dist=r.triangular(-.847,1.256,.123)
                    q=edge+outer*dist*wide+flow_dir*r.uniform(-1.,1.)*(1.-.337*dist)
                    radius=scale*(.231+r.random()**2.376*1.518)
                    self.bed(q,yaw+r.uniform(-.618,.43),radius,radius*r.uniform(.44,.861),
                             radius*r.uniform(.266,.779),.066,r.uniform(.029,.521),True)

    def trim(self):
        # Retain enough of the buried faces to allow for minor changes
        # in terrain LOD, and keep full normals along the water line.
        for m in [self.shelf,self.shingle]:
            points,n,t,b,c,tri=m.arrays()
            position=points[tri].mean(axis=1)
            visible=points[:,1]-land(points[:,[0,2]])
            cover=position[:,1]-land(position[:,[0,2]])
            keep=(visible[tri].max(axis=1)>-.031)|(cover>-.063)
            faces=tri[keep]
            used,remap=np.unique(faces,return_inverse=True)
            m.n=len(used)
            m.blocks=[(points[used],n[used],t[used],b[used],c[used],remap.reshape(-1,3))]

    def save(self):
        with (ESTUARY/'ford.dat').open('wb') as f:
            f.write(struct.pack('<4sI',b'RUN2',2))
            for m in [self.shelf,self.shingle]:
                data=m.arrays()
                print('Triangles',len(data[-1]),'vertices',m.n)
                print('Clear of landmark by',np.min(length(data[0][:,[0,2]]-SITE)))
                Mesh.write_arrays(f,data)


def blender_view(model):
    import bpy
    from mathutils import Vector
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    scene.name="Longwater    /    The outer banks"
    scene.render.engine='CYCLES'
    scene.cycles.samples=40
    scene.cycles.use_denoising=True
    scene.render.resolution_x=1424
    scene.render.resolution_y=914
    scene.world=bpy.data.worlds.new('North light')
    scene.world.use_nodes=True
    ceiling=scene.world.node_tree.nodes['Background']
    ceiling.inputs['Color'].default_value=(.464,.523,.617,1.)
    ceiling.inputs['Strength'].default_value=.732
    group=bpy.data.collections.new('Flood terrace')
    scene.collection.children.link(group)
    streams.LAYER_NAMES=('Jointed ledges','Run','Bar gravel')
    active=streams.export_view(group,model,0,streams.surface_material('Wet shale',rock=True))
    streams.export_view(group,model,2,streams.surface_material('Grit',rock=True))
    # The guide surfaces use the existing terrain and water. They are kept
    # separate in the file so editing work on the benches stays reversible.
    local=bpy.data.collections.new('Channel reference')
    scene.collection.children.link(local)
    x,z=np.meshgrid(np.arange(-52.,-.5,.5),np.arange(-10.,48.,.5))
    p=np.stack([x.ravel(),z.ravel()],axis=1)
    h=land(p)
    pos=v3(p,h)
    faces=grid_faces(*x.shape)[:,::-1]
    up=normals(pos,faces)
    green=ease(.713,.924,up[:,1])*(.473+.173*np.cos(h*.831+p[:,0]*.218)+.225*np.sin(h*1.73))
    color=mix(np.array([.068,.062,.057]),np.array([.156,.148,.071]),green[:,None])
    soil=streams.object_with_mesh(local,'Survey',pos,faces,streams.surface_material('Peat'),
                                  np.c_[color,np.ones(len(p))])
    soil.hide_select=True
    with (ESTUARY/'longwater.dat').open('rb') as f:
        assert f.read(4)==b'RUN2'
        f.read(4)
        n,m=struct.unpack('<II',f.read(8))
        f.seek(n*56+m*4,1)
        n,m=struct.unpack('<II',f.read(8))
        v=np.fromfile(f,'<f4',n*3).reshape(n,3)
        f.seek(n*28,1)
        c=np.fromfile(f,'<f4',n*4).reshape(n,4)
        tri=np.fromfile(f,'<i4',m).reshape(-1,3)[:,::-1]
        preview=streams.coat(v,normals(v,tri),c,None,1)
        water=streams.object_with_mesh(local,'Longwater',v,tri,streams.surface_material('River',water=True),preview)
        water.hide_select=True
    star=bpy.data.lights.new('Pale sun','SUN')
    star.energy=1.973
    star.angle=.441
    star.color=(1.,.921,.834)
    lamp=bpy.data.objects.new('Morning light',star)
    scene.collection.objects.link(lamp)
    lamp.rotation_euler=(.73,-.511,.665)
    cam=bpy.data.cameras.new('Shoreline')
    cam.lens=38.
    cam.clip_start=.046
    lens=bpy.data.objects.new('Crossing',cam)
    lens.location=Vector((-18.451,-11.637,4.117))
    target=Vector((-24.63,-20.36,1.84))
    lens.rotation_euler=(target-lens.location).to_track_quat('-Z','Y').to_euler()
    scene.collection.objects.link(lens)
    scene.camera=lens
    bpy.context.view_layer.objects.active=active
    active.select_set(True)
    notes=bpy.data.texts.new('Read me')
    notes.write("""Longwater
The raised banks of the southern ford.

The editable stone fields are Jointed ledges and Bar gravel.
Each rock can be selected individually with Select Linked in Edit Mode.
Buried polygons are omitted from the scene to match the game meshes.
Survey and Longwater are reference meshes, locked against selection.

Select an editable field in Object Mode. Run the embedded
Write flood terrace.py to replace Godot/art/streams/ford.dat in
a local project copy. The terrain and existing stream remain unchanged.
Preserve CrossTime, DetailUV and Masks. Godot uses these together with
world coordinates to shade the wet stone and lichen.
""")
    exporter=streams.EXPORT_SCRIPT.replace("struct.pack('<I',6)","struct.pack('<I',2)").replace('for k in range(6):','for k in [0,2]:')
    bpy.data.texts.new('Write flood terrace.py').write(exporter)
    for screen in bpy.data.screens:
        for area in screen.areas:
            for browser in area.spaces:
                if browser.type=='FILE_BROWSER' and browser.params:
                    browser.params.directory=b' '*(browser.params.bl_rna.properties['directory'].length_max-1)
                    browser.params.directory=b'//'
            pane=area.spaces.active
            if area.type=='TEXT_EDITOR':pane.text=notes
            if area.type!='VIEW_3D':continue
            pane.region_3d.view_distance=15.
            pane.region_3d.view_location=target
            pane.region_3d.view_rotation=lens.rotation_euler.to_quaternion()
            pane.region_3d.view_perspective='PERSP'
            pane.shading.type='SOLID'
            pane.shading.color_type='VERTEX'
            pane.shading.show_cavity=True
            pane.shading.cavity_type='BOTH'
            pane.overlay.show_overlays=False
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(HERE/'Ford.blend'),compress=True)


def main():
    global CELLS,MICRO
    if streams.bpy is not None:
        if not streams.bpy.app.background or '--factory-startup' not in sys.argv:
            raise RuntimeError('Run from a shell with --blend to prepare the relief first')
        temp=np.load(sys.argv[sys.argv.index('--')+1])
        CELLS,MICRO=temp['cells'],temp['values']
        beds=Fold()
        beds.trim()
        blender_view(beds)
        return
    CELLS,MICRO=load_tables()
    beds=Fold()
    beds.trim()
    beds.save()
    if '--blend' in sys.argv:
        with tempfile.TemporaryDirectory() as folder:
            path=Path(folder)/'banks.npz'
            np.savez(path,cells=CELLS,values=MICRO)
            subprocess.run(['blender','--background','--factory-startup','--python-exit-code','1',
                            '--python',__file__,'--',str(path)],check=True)


if __name__=='__main__':
    main()
