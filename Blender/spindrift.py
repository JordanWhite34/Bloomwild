"""Dunveil and Lorn, perched above the firth in Starfall.

Run after highlands.py.  python3 Blender/spindrift.py regenerates the game
meshes and water sound.  Add --blend to rebuild Spindrift.blend with Blender
on PATH.  Both steps replace previous results. The read-only terrain survey
is used to place the stone and solve flights between the ledges.
"""
from pathlib import Path
from random import Random
from math import sin, cos, pi, atan2
import json, struct, sys, tempfile, subprocess
import numpy as np

HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
import streams
from streams import Mesh, Reach, grid_faces, unit, cross2, length, v2, v3, point_at, mix, ease
ART=HERE.parent/'Godot'/'art'
OUT=ART/'spindrift'
# World X, Z and radius of active flow. Each interval describes one
# unsupported flight: metre of take-off, metre of impact, lateral shear.
COURSES={
    'dunveil':('Dunveil Falls',[
        (61.,304.,.58),(60.4,301.3,1.26),(60.,297.9,1.52),
        (58.5,291.3,1.82),(58.6,288.,1.22),(60.,283.3,1.53),
        (61.6,280.,1.12),(64.2,275.8,1.57),(65.9,272.,2.11),
        (66.5,268.1,1.68),(66.7,263.1,2.25),(67.2,260.,1.78),
        (68.6,255.,1.81),(69.7,251.2,2.13),(69.1,247.6,1.17),
        (69.7,244.7,1.63),(71.5,240.8,2.36),(74.4,238.4,1.95),
        (78.,236.4,2.52),(81.,235.,3.34)],
        [(1.4,13.94,.41),(18.8,22.61,-.19),(26.7,33.89,-.31),
         (37.3,44.44,.21),(46.8,54.3,-.17),(59.2,66.9,.38)]),
    'lorn':('Lorn Spout',[
        (-30.,349.,.56),(-28.6,346.,.89),(-27.9,343.6,1.33),
        (-27.85,340.4,1.47),(-27.4,337.2,1.21),(-27.3,334.3,.98),
        (-27.3,332.2,.74),(-25.6,329.7,.98),(-23.8,326.9,1.34),
        (-22.9,324.1,1.17),(-22.4,321.,1.2),(-22.4,315.3,1.27),
        (-22.15,312.,1.65),(-21.6,310.5,1.39),(-20.,309.,1.31),
        (-18.3,307.7,.87),(-17.6,306.9,.72)],
        [(2.33,13.77,-.18),(19.7,23.61,.21),(26.2,38.96,.26)])}


def terrain():
    import zstandard
    reader=zstandard.ZstdDecompressor()
    def unpack(name):
        return reader.decompress((ART/'highlands'/(name+'.dat')).read_bytes())
    global HEIGHT
    HEIGHT=np.frombuffer(unpack('relief'),'<f4').reshape((3201,3201))
    micro=np.frombuffer(unpack('micro'),'u1',2500).reshape(50,50)
    # These specific faces are on the one-metre chart. Catch later changes.
    for title,row,leaps in COURSES.values():
        for x,z,r in row:
            assert not micro[int((z+1792)//64),int((x+1600)//64)],title


def land(p,step=.5):
    """The half-metre triangles come from bilinearly sampled posts.
    Preserve their diagonal and the two-metre grid of the distant cut."""
    x,z=np.moveaxis(p,-1,0)
    i=np.floor(x/step)*step
    j=np.floor(z/step)*step
    u=(x-i)/step
    v=(z-j)/step
    def post(a,b):
        ix,iz=np.floor(a).astype(int),np.floor(b).astype(int)
        q=ix+1600
        r=iz+1792
        return mix(mix(HEIGHT[r,q],HEIGHT[r,q+1],a-ix),
                   mix(HEIGHT[r+1,q],HEIGHT[r+1,q+1],a-ix),b-iz)
    return (post(i,j)*np.maximum(0.,1.-u-v)
            +post(i+step,j+step)*np.maximum(0.,u+v-1.)
            +post(i+step,j)*np.minimum(u,1.-v)
            +post(i,j+step)*np.minimum(v,1.-u))


def paired(a,b):
    return np.stack(np.broadcast_arrays(a,b),-1).reshape(-1,2)


def colors(*fields):
    return np.clip(np.stack(np.broadcast_arrays(*fields),-1).reshape(-1,4),0.,1.)


def bell(x,width):
    return np.exp(-(x/width)**2)


class Fall:
    stone=Reach.stone

    def __init__(self,tag):
        self.tag=tag
        self.title,rows,self.leaps=COURSES[tag]
        self.rng=Random(58693 if tag=='dunveil' else 947)
        self.row=np.asarray(rows,float)
        self.d=length(np.diff(self.row[:,:2],axis=0)).sum()
        self.gully=tag=='lorn'
        self.shelf,self.sheet,self.shingle,self.strands,self.vista,self.spray=[Mesh() for i in range(6)]
        # Centreline velocity is integrated into the UVs so foam accelerates
        # down the face and slackens naturally as it spreads at a landing.
        self.axis=np.linspace(0.,self.d,int(self.d*20.)+1)
        pos,tangent,w=self.path(self.axis)
        s=self.axis
        altitude=land(pos)
        speed=np.minimum(4.7,np.sqrt(.7+9.81*np.maximum(.0,-np.gradient(altitude,s))))
        height=altitude+.257
        for a,b,shear in self.leaps:
            u=np.clip((s-a)/(b-a),.0,1.)
            h0,h1=np.interp([a,b],s,altitude)
            lift=h0-h1
            assert lift>1.3
            time=np.sqrt(2.*lift/9.81)
            gravity=h0+.38-lift*u*u
            supported=np.minimum(ease(a-1.1,a,s),ease(b+.51,b,s))
            height=mix(height,np.maximum(height,gravity),supported)
            jet=np.hypot((b-a)/time,9.81*time*u)
            speed=mix(speed,jet,supported)
        self.speed=speed
        self.level=height
        ds=np.hypot(np.diff(s),np.diff(height))
        self.travel=np.r_[0.,np.cumsum(ds/(.5*(speed[1:]+speed[:-1])))]
        print(self.title,'%.2f m length, %.2f m drop, %.2f s travel'%(self.d,altitude[0]-altitude[-1],self.travel[-1]))
        self.curtain(False)
        self.curtain(True)
        self.race()
        self.rocks()
        self.plume()
        for k,m in enumerate(self.models()):
            print('  ',streams.LAYER_NAMES[k],m.n,len(m.arrays()[-1]))

    def models(self):
        return self.shelf,self.sheet,self.shingle,self.strands,self.vista,self.spray

    def path(self,s):
        pos=point_at(self.row,s)
        tangent=unit(point_at(self.row,s+.38)[...,:2]-point_at(self.row,s-.38)[...,:2])
        return pos[...,:2],tangent,pos[...,2]

    def spill(self,s,t,vista=False):
        c,along,width=self.path(s)
        impact=np.zeros_like(s)
        launched=np.zeros_like(s)
        fracture=np.zeros_like(s)
        for start,end,shear in self.leaps:
            u=np.clip((s-start)/(end-start),.0,1.)
            lift=np.sin(pi*u)
            head=self.path(start)[0]
            toe=self.path(end)[0]
            c=mix(c,mix(head,toe,u[...,None]),(.82*lift)[...,None])
            impact=np.maximum(impact,bell(s-end,1.55))
            launched=np.maximum(launched,np.minimum(ease(start,start+.55,s),ease(end+.071,end-.79,s)))
            fracture+=lift*shear
            width*=1.+.173*bell(s-end,1.28)-.196*bell(s-start-.55,1.71)
        n=cross2(along)
        w=width*(1.+.084*np.sin(s*1.55)+.047*np.sin(s*2.35+t*3.7))
        side=t*w+fracture*(t*t-.2)+np.sin(1.32*s+.24*t)*.091
        pos=c+n*side[...,None]
        h=land(pos)
        h0=np.interp(s,self.axis,self.level)
        rim=np.abs(t)
        edge=ease(.54,1.02,rim)
        # The underside sinks into the rutted apron except where the sheet
        # is detached and can be seen from behind.
        rows=np.interp(s,self.axis,self.travel)
        flap=.073*np.sin(s*3.14+13.4*t)+.063*np.cos(s*.81-24.7*t)+.049*np.sin(7.1*t-1.6*s)
        comb=flap*(.56+.81*launched+1.13*impact)
        surface=h0-.15*rim**2+comb
        floor=h+.145+comb*.54
        surface=mix(surface,np.maximum(surface,floor),1.-.81*launched)
        surface=mix(surface,np.minimum(surface,h-.081),edge*(1.-launched))
        surface=mix(h-.14,surface,ease(.0,.81,s))
        tail=ease(self.d-2.8,self.d,s)
        if self.gully:
            surface=mix(surface,h-.061,tail)
        else:
            foam=ease(self.d-9.17,self.d-4.19,s)
            surface=mix(surface,.084+.39*comb,foam)
            surface=mix(surface,-.05,tail)
            impact=np.maximum(impact,.62*foam)
        if vista:
            surface=np.maximum(surface,land(pos,2.)+.272)
            surface+=.163
        return v3(pos,surface),side,rows,launched,impact

    def curtain(self,vista):
        count=int(self.d/(.59 if vista else .209))+1
        m=8 if vista else 20
        s,t=np.meshgrid(np.linspace(0.,self.d,count),np.linspace(-1.,1.,m),indexing='ij')
        p,v,tau,air,hit=self.spill(s,t,vista)
        turbulence=np.clip(.32+.367*np.sin(t*9.31+.51*s)+.22*np.cos(17.4*t-1.13*s),0.,1.)
        cap=ease(.0,1.63,s)*ease(self.d,self.d-2.53,s)
        # Increasing lateral coordinates cross the downstream tangent on
        # the upward side of the sheet.
        mesh=self.vista if vista else self.sheet
        mesh.add(p,grid_faces(count,m),paired(t,tau),paired(v,s),
                 colors(air,hit,turbulence,cap))

    def race(self):
        r=self.rng
        f=r.uniform
        # Fine detached braids and faster sheets overtaking the impact fans.
        # Individual jets move under gravity between separate anchor points.
        for start,end,shear in self.leaps:
            n=23 if end-start>7. else 13
            for k in range(n):
                a=start+f(-.31,.62)
                b=end+f(-.49,.61)
                s,t=np.meshgrid(np.linspace(a,b,21),np.linspace(-1.,1.,4),indexing='ij')
                u=(s-a)/(b-a)
                rise=np.sin(pi*u)
                side=f(-1.,1.)
                if k<5:side=(1. if k%2 else -1.)*f(.73,1.09)
                width=f(.008,.041) if k%4 else f(.05,.14)
                amp=f(.17,1.13)
                off=side+t*width+rise*f(-.21,.21)
                path,w,timing,air,hit=self.spill(s,off)
                path[...,1]+=rise*(amp+.09*np.sin(s*2.5+t)+.06*t)+f(-.04,.12)
                spread=f(.221,.941)
                self.strands.add(path,grid_faces(*s.shape),paired(t,timing),paired(w,s),
                                 colors(air,hit,spread,ease(.0,.29,u)*ease(1.,.77,u)))

    def rocks(self):
        r=self.rng
        f=r.uniform
        def bed(s,signed,span,deep,thick,crown,tilt,rough=.0,grit=False):
            p,along,w=self.path(s)
            side=cross2(along)
            q=p+side*(w*signed)
            angle=atan2(side[1],side[0])+f(-.27,.31)
            h=land(q)
            # Striping on adjacent joints has a shared dip. Embed the
            # upstream ends and stand the eroded shoulders clear.
            grade=(land(q+along*.62)-land(q-along*.62))/.124e1
            lean=along*np.clip(grade*tilt,-1.82,.27)+side*f(-.17,.17)
            damp=max(.173,min(1.2,1.72-abs(signed)*.67+rough))
            self.stone(v3(q,h+crown-thick),(span,thick,deep),angle,damp,
                       lid=not grit,flake=grit,lean=lean)
        # Wet exposed scar along the course. Use the same triplanar schist
        # as the cantilevered shelves. The toothed edges meet the bed.
        s,t=np.meshgrid(np.linspace(0.,self.d,int(self.d/.412)+1),np.linspace(-1.,1.,22),indexing='ij')
        c,along,w=self.path(s)
        cut=1.61+.292*np.sin(.714*s+t*2.6)+.241*np.cos(1.713*s+t*.781)
        pos=c+cross2(along)*(w*t*cut)[:,:,None]
        floor=land(pos)
        # Preserve the original rock faces between darker scoured ribs.
        # The sides feather out over a few metres. Only fractured planes
        # cross this boundary, never a continuous strip of dark geometry.
        ribs=.087*np.sin(s*2.784+8.431*t)+.134*np.sin(11.7*t-.824*s)+.114*np.cos(21.8*t+.84*s)
        flake=.093*np.cos(s*5.7+t*4.1)*np.sin(23.4*t-1.03*s)
        off=.108+ribs+.057*np.cos(3.64*t+1.17*s)+flake
        edge=ease(.38,.991,np.abs(t))
        off+=np.abs(t)*np.sin(s*1.634+4.57*t)*.282
        border=edge+ease(1.,0.,s)+ease(self.d-2.36,self.d,s)
        p=v3(pos,floor+off-.463*border)
        shade=.53+.16*np.sin(s*.231+3.47*t)+.11*np.cos(t*1.91-s*.724)
        self.shelf.add(p,grid_faces(*s.shape),paired(t,s),paired(.624,.66),
                       colors(1.21-.592*np.abs(t),shade,ease(.14,.91,np.abs(t)),.61))
        for a,b,shear in self.leaps:
            # Dipping sill, interrupted by little sloping fractures.
            for j in (-1,1):
                bed(a-.37,.55*j,f(.71,1.18),f(.99,1.83),.57,f(.16,.27),.417,.3)
                bed(a+.07,1.06*j,f(.57,1.21),f(.72,1.61),.84,f(.39,.75),.612)
                bed(b-.31,1.29*j,f(.38,.94),f(.63,1.23),.659,f(.174,.438),.673)
                for i in range(4):
                    k=f(a+.37,b)
                    bed(k,j*f(.93,1.51),f(.29,1.04),f(.51,1.23),f(.32,.77),
                        f(.13,.46),f(.19,.88))
            bed(b-.44,f(-.62,.62),f(.39,.61),.729,.381,f(.176,.37),.42,.37)
        # Eroded lateral ribs flank the detached spouts, climbing the
        # slope in uneven sets. Varying face width and truncation prevents
        # a pair of straight masonry walls at a distance.
        for a,b,shear in self.leaps:
            if b-a<4.2:continue
            for j in (-1.,1.):
                start=f(a+.91,a+2.3)
                width=f(.89,1.68)
                for q in range(3):
                    k=start+q*f(1.44,3.21)
                    if k>b:break
                    apron=j*f(.883,1.59)
                    bed(k,apron,width*f(.71,1.27),f(1.24,2.45),f(.968,1.43),
                        f(.32,.88),f(.61,.93),-.011)
                    if q==1:
                        bed(k+f(.31,1.12),apron*1.416,width*f(.79,1.16),
                            f(1.17,2.1),.7,.51,.846,-.18)
        for i in range(int(self.d*.69)):
            k=f(.0,self.d-3.)
            side=r.choice([-1.,1.])*f(.81,1.93)
            bed(k,side,f(.22,.71),f(.31,.84),.416,f(.083,.326),.617)
            for j in range(r.randint(2,5)):
                span=f(.07,.27)
                bed(k+f(-.84,.84),side+f(-.39,.39),span,span*f(.64,1.24),span*f(.38,.77),
                    span*f(.23,.61),f(.48,.83),.15,True)
        # Fissure at the head and small boulders around the plunge pool.
        for j in (-1.,1.):
            bed(.39,j*1.06,1.01,.87,1.37,.87,.09)
        bed(.17,.07,1.27,.73,1.16,.54,.24)
        for i in range(13):
            k=f(self.d-5.64,self.d-.41)
            bed(k,r.choice([-1.,1.])*f(.74,1.44),f(.29,.72),f(.47,.86),.458,
                f(.19,.49),.472)

    def plume(self):
        r=self.rng
        f=r.uniform
        def emitter(p,d,vapor,size,life,strength):
            uv=np.asarray([[-1.,-1.],[1.,-1.],[-1.,1.],[1.,1.]])
            face=np.asarray([[0,1,2],[2,1,3]])
            speed=length(d)
            # Repeating events use different periods and pre-aged seeds.
            self.spray.add(np.tile(p,(4,1)),face,uv,[size,life],
                         [r.random(),strength,vapor,np.clip(speed/8.,.0,1.)],
                         np.tile(unit(d),(4,1)))
        for start,end,shear in self.leaps:
            for k in range(242):
                s=end+f(-.68,.67)
                center,along,w=self.path(s)
                u=f(-1.,1.)
                p=center+w*cross2(along)*u
                root=v3(p,max(land(p)+.31,.05))
                if k<171:
                    eye=v3(along*f(.31,4.52)+cross2(along)*f(-3.17,3.17),f(.47,5.8))
                    emitter(root,eye,0.,f(.008,.036),f(.36,1.33),f(.21,1.))
                elif k<216:
                    eye=v3(along*f(.48,1.92)+cross2(along)*f(-1.18,1.18),f(.14,1.47))
                    emitter(root,eye,.59,f(.67,1.92),f(1.1,3.61),f(.28,.94))
                else:
                    eye=v3(along*f(.48,1.6)+cross2(along)*f(-.57,.98),f(.17,.84))
                    width=f(2.66,7.36)*np.clip((end-start)*.12,.474,1.37)
                    emitter(root,eye,1.,width,f(3.21,6.37),f(.32,.99))

    def write(self):
        with (OUT/(self.tag+'.dat')).open('wb') as f:
            f.write(struct.pack('<4sI',b'RUN2',6))
            for mesh in self.models():
                Mesh.write_arrays(f,mesh.arrays())


def generate():
    OUT.mkdir(exist_ok=True)
    return [Fall(key) for key in COURSES]


def routes(runs):
    entries=[]
    for fall in runs:
        s=np.linspace(0.,fall.d,int(fall.d/.251)+1)
        pos,tangent,r=fall.path(s)
        curve=np.interp(s,fall.axis,fall.level)
        # The coating beneath the airborne curtain is only ankle deep.
        floor=land(pos)
        water=np.maximum(.0,np.minimum(floor+.162,curve))
        actual=np.c_[pos,r*.873,np.maximum(.0,-np.gradient(floor,s)),water]
        reach={'id':fall.tag,'title':fall.title,'zone':'cataract',
               'course':np.round(actual,3).tolist(),
               'lookout':[-14.01,304.71] if fall.gully else [65.71,233.66]}
        entries.append(reach)
    streams.bank_atlas(entries,OUT/'ink.dat')
    (OUT/'course.json').write_text(json.dumps(entries,ensure_ascii=False,separators=(',',':'))+'\n')


def rush():
    """Original looping roar. Build periodic bands in frequency space to
    avoid a discontinuity when a long crossing reaches the loop point."""
    sr=24000
    n=16*sr
    rng=np.random.default_rng(131)
    freq=np.fft.rfftfreq(n,1./sr)
    def band(low,high):
        energy=ease(low*.36,low,freq)*ease(high*1.38,high,freq)
        bass=rng.normal(size=len(freq))+1j*rng.normal(size=len(freq))
        wave=np.fft.irfft(bass*energy)
        return wave/wave.std()
    # Subsonic rolls arrive across the plunge pool first. The midrange
    # chatter and hiss follow at slightly different offsets.
    roll=band(.23,1.61)
    hit=band(1.22,7.84)
    slap=band(5.2,33.)
    rumble=.31*band(34.,94.)+.57*band(71.,230.)
    roar=.49*band(108.,437.)+.36*band(211.,817.)+.26*band(251.,1531.)
    rush=.221*band(923.,3292.)+.116*band(2631.,6401.)+.061*band(6102.,8701.)
    wave=rumble*(1.+.094*roll+.047*hit)
    wave+=roar*(1.+.072*np.roll(roll,2431)+.081*hit+.042*slap)
    wave+=rush*(1.+.074*np.roll(roll,1738)+.076*np.roll(hit,319)+.082*slap)
    # Softly damp the individual resonances of bursting bubbles.
    for k in range(4472):
        span=rng.uniform(.016,.071)
        frames=np.arange(round(sr*span))
        a=frames/sr
        f=158.+5433.*rng.random()**2.46
        env=np.exp(-5.8*a/span)*ease(.0,.0014,a)
        pos=rng.integers(n)
        wave[(pos+frames)%n]+=rng.uniform(.097,.69)*env*np.sin(2.*pi*f*a*(1.+3.7*a))
    pcm=(np.tanh(wave*.187)*28154.).astype('<i2')
    (OUT/'rush.dat').write_bytes(pcm.tobytes())


NOTES="""Starfall  /  The high falls

Both cataracts are in world metres with Z up. Each 'Ridge' mesh is an
unexported reference to the actual terrain survey. The water ribbons
include the low-detail 'Vista' for the distant silhouette, hidden here.
Select a section and press decimal on the keypad to inspect the geology.
To adjust a single stone, enter Edit Mode and choose it with L.

CrossTime contains signed lateral fraction and transit time at each point.
DetailUV stores offset in metres and downstream distance. On rock it
stores cavity exposure and tone. Masks hold air, impact, roughness and
opacity on the water, dampness, tone, moss and hardness on the stone.
Launch on the otherwise hidden spray quads orients the spray in Godot.

To save just one fall, keep the project folders together. In Object Mode
select part of the channel, open Write selected fall.py in the Text Editor
and run it. The script replaces its local .dat. Keep a copy of your edits.
Blender/spindrift.py regenerates both falls and the audio from the survey,
and replaces this working file when passed --blend.
"""


def blender_view(runs):
    import bpy
    from mathutils import Vector
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    scene.name='Starfall   /   High cataracts'
    scene.render.engine='CYCLES'
    scene.cycles.samples=40
    scene.cycles.use_denoising=True
    scene.render.resolution_x=1392
    scene.render.resolution_y=1440
    scene.world=bpy.data.worlds.new('Cold ceiling')
    scene.world.use_nodes=True
    sky=scene.world.node_tree.nodes['Background']
    sky.inputs['Color'].default_value=(.381,.449,.531,1.)
    sky.inputs['Strength'].default_value=.827
    mats=[streams.surface_material('Wet schist',rock=True),
          streams.surface_material('Curtains',water=True),
          streams.surface_material('Shingle',rock=True),
          streams.surface_material('Jets',water=True,opaque=True),
          streams.surface_material('Distant whitewater',water=True,opaque=True),
          streams.surface_material('Wind',water=True,opaque=True)]
    ground=streams.surface_material('Relief')
    streams.LAYER_NAMES=('Sills','Curtain','Shingle','Lace','Vista','Vapour')
    for index,reach in enumerate(runs):
        group=bpy.data.collections.new('%02d   %s'%(index+1,reach.title))
        scene.collection.children.link(group)
        for k,mat in enumerate(mats):
            obj=streams.export_view(group,reach,k,mat)
            if k==4:obj.hide_viewport=True;obj.hide_render=True
            if index==0 and k==1:focus=obj
        right=reach.row[:,:2].max(axis=0)
        left=reach.row[:,:2].min(axis=0)
        x,z=np.meshgrid(np.arange(np.floor(left[0])-37,np.ceil(right[0])+37,.5),
                        np.arange(np.floor(left[1])-19,np.ceil(right[1])+27,.5))
        p=paired(x,z)
        h=land(p)
        v=v3(p,h)
        tri=grid_faces(*x.shape)[:,::-1]
        n=streams.normals(v,tri)
        moss=ease(.32,.914,n[:,1])*(.417+.232*np.cos(h*.427+p[:,0]*.218)+.293*np.sin(h*1.73))
        color=np.c_[mix(np.array([.093,.091,.087]),np.array([.151,.169,.071]),moss[:,None]),np.ones(len(h))]
        stream=streams.object_with_mesh(group,'Ridge  /  '+reach.title,v,tri,ground,color)
        stream.hide_select=True
    sun=bpy.data.lights.new('Cloudbreak','SUN')
    sun.energy=1.785
    sun.angle=.374
    sun.color=(1.,.924,.862)
    light=bpy.data.objects.new('North light',sun)
    scene.collection.objects.link(light)
    light.rotation_euler=(.651,-.64,.128)
    camera=bpy.data.cameras.new('Dunveil')
    camera.lens=42.
    camera.clip_start=.11
    obj=bpy.data.objects.new('The gorge',camera)
    obj.location=Vector((137.5,-201.2,63.8))
    target=Vector((64.,-268.,38.2))
    obj.rotation_euler=(target-obj.location).to_track_quat('-Z','Y').to_euler()
    scene.collection.objects.link(obj)
    scene.camera=obj
    bpy.context.view_layer.objects.active=focus
    focus.select_set(True)
    notes=bpy.data.texts.new('Read me')
    notes.write(NOTES)
    exporter=streams.EXPORT_SCRIPT.replace("'art'/'streams'","'art'/'spindrift'")
    bpy.data.texts.new('Write selected fall.py').write(exporter)
    for screen in bpy.data.screens:
        for area in screen.areas:
            for browser in area.spaces:
                if browser.type=='FILE_BROWSER' and browser.params:
                    browser.params.directory=b' '*(browser.params.bl_rna.properties['directory'].length_max-1)
                    browser.params.directory=b'//'
            editor=area.spaces.active
            if area.type=='TEXT_EDITOR':editor.text=notes
            if area.type!='VIEW_3D':continue
            editor.region_3d.view_distance=121.
            editor.region_3d.view_location=target
            editor.region_3d.view_rotation=obj.rotation_euler.to_quaternion()
            editor.region_3d.view_perspective='PERSP'
            editor.shading.type='SOLID'
            editor.shading.color_type='VERTEX'
            editor.shading.show_cavity=True
            editor.shading.cavity_type='BOTH'
            editor.overlay.show_overlays=False
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(HERE/'Spindrift.blend'),compress=True)


def main():
    if streams.bpy is not None:
        if not streams.bpy.app.background or '--factory-startup' not in sys.argv:
            raise RuntimeError('Run from a shell with --blend to prepare the relief first')
        global HEIGHT
        HEIGHT=np.load(sys.argv[sys.argv.index('--')+1])
        blender_view(generate())
        return
    terrain()
    runs=generate()
    for fall in runs:
        fall.write()
    routes(runs)
    rush()
    if '--blend' in sys.argv:
        # System Python owns the zstd decoder. Pass the survey through a
        # temporary .npy so stock Blender needs no extra Python packages.
        with tempfile.TemporaryDirectory() as scratch:
            path=Path(scratch)/'heights.npy'
            np.save(path,HEIGHT)
            subprocess.run(['blender','--background','--factory-startup',
                          '--python-exit-code','2','--python',__file__,'--',str(path)],check=True)


if __name__=='__main__':
    main()
