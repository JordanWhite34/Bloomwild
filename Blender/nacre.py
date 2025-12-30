"""Intertidal choir. Run blender --background --factory-startup --python-exit-code 1 --python Blender/nacre.py -- --save
or python3 Blender/nacre.py to rebuild only the game asset. Inspect frames 1, 36 and 69 in Shell gardens.blend.
Coordinates are metres, Y up, +X along the hinge. Both valves contain a full
inner return with growth ribs, eroded lip and a sealed root. UV1 is growth
coordinate and radial position. UV2 separates nacre, periostracum, byssal
fibres, mantle and coralline accretion in shaders/nacre.gdshader.
"""
from math import pi, tau, cos, sin
from pathlib import Path
from random import Random
import struct
import sys
import numpy as np
base = Path(__file__).resolve().parent
sys.path.insert(0, str(base))
from streams import Mesh, grid_faces, normals, unit, ease, mix, bpy, object_with_mesh, surface_material
target = base.parent/'Godot'/'art'/'nacre.dat'
layers = ['Byssus', 'Near valve', 'Far valve', 'Mantle']
rng = Random(37429)
soil, anterior, posterior, organ = (Mesh() for _ in layers)


def rgb(values):
    return np.array(values[:3], float)/255.


def surface(grid, normal=None):
    n, m = grid.shape[:2]
    f = grid_faces(n, m)
    return f[:, ::-1] if normal is not None and normal < 0 else f


def closed_groove(g, material, tags, ink, uv, invert=False):
    """Return a strip around a closed profile, keeping the longitudinal UV seam."""
    n, m, _ = g.shape
    faces = surface(g, -1 if invert else 1)
    norm = normals(g.reshape(-1, 3), faces).reshape(n, m, 3)
    norm[:, 0] = norm[:, -1] = unit(norm[:, 0]+norm[:, -1])
    material.add(g, faces, uv.reshape(-1, 2), tags.reshape(-1, 2), ink.reshape(-1, 4), norm)


def valve(mesh, sign):
    # An inequivalve fan. Tangential ridges and a run of faster axial
    # growth give it a crooked rim. The stepped outer lips split light
    # underneath each rib. Each surface ends on an extremely fine umbo.
    n, m = 71, 145
    t, s = np.meshgrid(np.linspace(.008, 1., n), np.linspace(-1., 1., m), indexing='ij')
    u = s*1.123 + .057*np.sin(3.12*s)*t + .043*(t-.39)
    wave = (s+.021*t+.006*np.sin(13.*s+3.*t))*14.*pi
    r = .99-.214*s*s+.02*np.cos(8.*u+1.6) + .015*np.cos(wave)
    x = .834*t*r*np.sin(u) + .043*t**3
    y = 1.141*t*r*(.154+.846*np.cos(u))
    y += t**1.092*(.059*np.sin(3.*u)-.012*np.sin(11.5*s))
    y -= sign*.018*t**4
    cross = np.sin(15.*pi*t+.457*s+.17*np.sin(wave))
    ring = ease(.12,.89,cross)*(.5+.5*np.cos(44.*t+2.*s))
    ridge = .5+.5*np.cos(wave)
    blue = np.sin(t*82.+ridge+.678*np.cos(s*6.))
    along = np.sin(t*pi*.875+.041*np.sin(u*11.))
    # radial folds, exterior
    curve = .071*t + .236*along*(1.-.69*s*s) + .014*sign*t*np.sin(u*5.)
    lip = (.011+.046*ridge+.012*ridge**3+.0088*blue+.015*ring)*t**.664
    lip += .0054*t*np.sin(173.*s+4.*t + 3.*sign)
    z = sign*(.024+curve+lip)
    # reduce ribs inside while keeping the same wavy, sharp rim
    depth = .016+.045*(1.-t**3) + .44*lip
    inside = z-sign*depth
    outer = np.stack((x,y,z),-1)
    inner = np.stack((x,y,inside),-1)
    bed = np.clip(.163+.43*ridge+.129*ring+.21*blue+.18*t+.08*np.cos(21.*s),0.,1.)
    outer_c = mix(rgb([53,40,31]),rgb([169,128,83]),bed[...,None])
    outer_c = mix(outer_c,rgb([212,194,149]),ease(.925,1.,t[...,None])*.782)
    interior = np.clip(.494+.32*ridge+.057*np.cos(s*13.)+.24*np.sin(86.*t+sign*1.6),0.,1.)
    inner_c = mix(rgb([132,109,111]),rgb([251,227,197]),interior[...,None])
    uv = np.stack([.5*s+.5,t],-1).reshape(-1,2)
    # Propagate a separate band of polished tooth enamel along each free edge.
    for g, pigment, index, direction in [(outer,outer_c,0.,sign),(inner,inner_c,1.,-sign)]:
        mesh.add(g, surface(g,direction), uv, np.stack([np.full_like(t,index),ridge],-1).reshape(-1,2),
                 np.c_[pigment.reshape(-1,3),np.ones(n*m)])
    # Seal both return edges, hinge and lip with a genuine bevel.
    for edge in [(0,slice(None)),(slice(None),-1),(-1,slice(None)),(slice(None),0)]:
        a,b = outer[edge], inner[edge]
        along = unit(b-a)
        tangent = unit(np.gradient(a, axis=0))
        normal = unit(np.cross(tangent,along))
        direction = -1. if edge in [(0,slice(None)),(slice(None),-1)] else 1.
        mid=(a+b)*.5+normal*direction*sign*.007
        grid = np.stack([a,mid,b],0)
        band = np.stack([outer_c[edge],inner_c[edge]*.95,inner_c[edge]])
        mesh.add(grid,surface(grid,direction*sign),None,[1.,.87],
                 np.c_[band.reshape(-1,3),np.ones(len(a)*3)])


def tube(points, sizes, res, palette, layer, amount, mesh):
    centers = np.asarray(points)
    tangent = unit(np.gradient(centers,axis=0))
    axis = np.array([.0,.0,1.])
    if np.max(np.abs(tangent@axis))>.891:axis = np.array([1.,0.,0.])
    u = unit(np.cross(tangent,axis))
    v = np.cross(tangent,u)
    t,q = np.meshgrid(np.linspace(0.,1.,len(centers)),np.linspace(0.,tau,res+1),indexing='ij')
    rim = np.asarray(sizes)[:,None]*(.968+.032*np.cos(q*4.+t*4.937))
    p = centers[:,None,:]+rim[...,None]*(np.cos(q)[...,None]*u[:,None,:]+np.sin(q)[...,None]*v[:,None,:])
    ink = mix(rgb(palette[0]),rgb(palette[1]),t[...,None])
    pigment = np.concatenate([ink,np.ones_like(t)[...,None]],axis=2)
    tags = np.stack([t*0.+layer,t*amount],-1)
    uv = np.stack([q/tau,t],-1)
    closed_groove(p,mesh,tags,pigment,uv)


def root_fibres():
    # Split bootlaces wind beneath the hinge. Mineral branches and
    # clusters of intergrown barnacles keep the organ rooted in soil.
    for i in range(71):
        angle = rng.uniform(0.,tau)
        r = rng.uniform(.346,.813)
        arch = rng.uniform(.02,.141)
        length = rng.uniform(.14,.32)
        s = rng.uniform(.023,.057)
        pts = []
        radii = []
        for t in np.linspace(0.,1.,12):
            theta = angle+.189*sin(6.*t+i*3.)
            radial = .071+t*r
            pts.append((radial*sin(theta),.103+sin(t*pi)*arch-t*length,radial*cos(theta)))
            radii.append(s*(1.-t*.835+.069*sin(t*9.+i)))
        tube(pts,radii,6,([101,79,52],[34,22,14]),2.,0.,soil)
    for i in range(46):
        angle = rng.uniform(0.,tau)
        r = rng.uniform(.053,.473)
        h = rng.uniform(.082,.263)*(1.22-r)
        base = np.array([r*sin(angle),-.072,r*cos(angle)])
        points = base + np.linspace(0.,1.,9)[:,None]*np.array([sin(angle)*.062,h,cos(angle)*.062])
        t = rng.uniform(.042,.09)
        radii = np.array([1.,.943,.861,.745,.767,.553,.426,.371,.019])*t
        points[-2:,1]-=[.011,.037]
        tube(points,radii,8,([66,45,27],[179,164,119]),4.,.929,soil)


def feelers():
    for i in range(23):
        angle=(i-11)/11.
        u = angle+.061*sin(17.*angle)
        height=rng.uniform(.573,.863)*(1.-.34*angle**2)
        reach = rng.uniform(.71,.937)
        z = rng.uniform(-.061,.061)
        pts=[]
        for t in np.linspace(0.,1.,19):
            x = u*reach*t*(.91+.11*sin(t*5.))
            y = .057+t*height+.074*sin(3.12*t) - .221*ease(.64,1.,t)*abs(u)
            pts.append((x,y,z*t+.026*sin(5.7*t+u*6.)))
        s = rng.uniform(.018,.036)
        radii = [.98,.96,.87,.69,.53,.49,.37,.397,.43,.408,.31,.22,.318,.38,.641,.96,1.,.68,.08]
        tube(pts,np.array(radii)*s,8,([105,52,42],[235,166,88]),3.,1.,organ)
    # The pearl is a ring of interleaved, asymmetrical, rippled blades.
    for i in range(31):
        theta=tau*i/31.
        height=rng.uniform(.196,.317)
        size=rng.uniform(.081,.225)
        pts=[]
        for t in np.linspace(0.,1.,12):
            offset=theta+.63*t
            radial=.184*size+.66*size*sin(t*2.4)
            pts.append((radial*sin(offset),.014+height*t,radial*cos(offset)))
        a=np.linspace(0.,1.,len(pts))
        tube(pts,.002+.042*np.sin(a*2.94),7,([88,47,52],[236,194,142]),3.,.52,organ)


def studio(parts):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    scene.frame_end=90
    scene.render.fps=30
    scene.unit_settings.system='METRIC'
    group=bpy.data.collections.new('Tidal fan  ·  free-swimming stage')
    scene.collection.children.link(group)
    for k,(mesh,name) in enumerate(zip(parts,layers)):
        p,n,t,b,c,f=mesh.arrays()
        ink=c.copy()
        ink[:,:3]=ink[:,:3]**2.16
        mat=surface_material(name+'  ·  growth bands')
        bsdf=mat.node_tree.nodes.get('Principled BSDF')
        bsdf.inputs['Coat Weight'].default_value=.33 if k else .07
        bsdf.inputs['Roughness'].default_value=.394 if k else .664
        if k in (1,2) and bsdf.inputs.get('Thin Film Thickness'):
            bsdf.inputs['Thin Film Thickness'].default_value=471.
            bsdf.inputs['Thin Film IOR'].default_value=1.371
        item=object_with_mesh(group,name,p,f,mat,ink)
        data=item.data
        for key,a in [('Pulse',b[:,1]),('Tissue',b[:,0])]:
            attr=data.attributes.new(key,'FLOAT','POINT')
            attr.data.foreach_set('value',a.astype('f').ravel())
        mapping=data.uv_layers.new(name='Growth')
        mapping.data.foreach_set('uv',t[f.ravel()].astype('f').ravel())
        if k in (1,2):
            for frame,alpha in [(1,.158),(9,.158),(36,1.144),(42,1.144),(69,.158),(90,.158)]:
                item.rotation_euler.x=alpha*(1. if k==1 else -1.)
                item.keyframe_insert('rotation_euler',frame=frame)
        if k==3:
            for frame,scale in [(1,.68),(36,1.),(69,.68)]:
                item.scale.z=scale
                item.keyframe_insert('scale',frame=frame)
    scene.frame_set(35)
    scene.world=bpy.data.worlds.new('Salt pool')
    scene.world.color=(.16,.193,.23)
    bpy.ops.wm.save_as_mainfile(filepath=str(base/'Shell gardens.blend'),compress=True)


def run():
    valve(anterior,1.)
    valve(posterior,-1.)
    root_fibres()
    feelers()
    parts=[soil,anterior,posterior,organ]
    with target.open('wb') as fi:
        fi.write(struct.pack('<4sI',b'RUN2',len(parts)))
        for mesh in parts:
            data=mesh.arrays()
            Mesh.write_arrays(fi,data)
            print(len(data[0]),'vertices,',len(data[-1]),'triangles')
    if bpy and '--save' in sys.argv:studio(parts)


if __name__=='__main__':
    run()
