"""Suncup, a shelter for Opalfins.
Run blender -b --factory-startup --python-exit-code 1 -P Blender/heartreef.py -- --save
or python3 Blender/heartreef.py to regenerate just the two runtime meshes.
Separate ribbed column, oral disc, pharynx and staggered groups of tentacles.
Metres, y up. UV is circumference and growth. UV2 contains tissue and bend
phase. The same tentacle IDs are preserved in both levels of detail.
"""
from math import sin, cos, pi, tau
from random import Random
from pathlib import Path
import struct
import sys

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from streams import Mesh, grid_faces, normals, unit, length, ease, mix, bpy, object_with_mesh, surface_material, blender_points
DEST = HERE.parent / 'Godot' / 'art' / 'suncup.dat'
NAMES = ['Foot and column', 'Oral disc', 'Sixfold mouth', 'Outer rays', 'Middle rays', 'Guard tentacles']
PALETTE = [([51, 33, 30], [179, 81, 43]),
           ([112, 39, 31], [238, 154, 79]),
           ([136, 58, 45], [245, 186, 122]),
           ([108, 34, 19], [245, 125, 22]),
           ([178, 49, 25], [252, 161, 54]),
           ([205, 76, 48], [255, 218, 157])]


def pigment(index, value):
    lo, hi = (np.array(c)/255. for c in PALETTE[index])
    return mix(lo, hi, np.clip(value, 0., 1.)[..., None])


def patch(mesh, points, u, v, kind, phase, rgb, bend, reverse=False):
    n, m = u.shape
    faces = grid_faces(n, m)
    if reverse:
        faces = faces[:, ::-1]
    norm = normals(points.reshape(-1, 3), faces).reshape(n, m, 3)
    norm[:, 0] = norm[:, -1] = unit(norm[:, 0]+norm[:, -1])
    color = np.concatenate((rgb, bend[..., None]), -1)
    mesh.add(points, faces, np.stack((u, v), -1).reshape(-1, 2),
             (kind, phase), color.reshape(-1, 4), norm)


def main_body(parts, fine):
    # A rolled edge connects the longitudinal folds on the outer column
    # to the upper face of the annular disc. Extra folds continue inward.
    count = 193 if fine else 73
    t, s = np.meshgrid(np.linspace(0., 1., 18 if fine else 10),
                       np.linspace(0., 1., count), indexing='ij')
    a = s*tau
    ridge = .5+.5*np.cos(36.*a+.32*np.sin(4.*t)+.63*np.cos(5.*a))
    lobe = np.sin(6.*a+.46*np.cos(3.*a)+.2)
    broad = .063*np.sin(3.*a+1.45)+.049*lobe+.038*np.sin(9.*a+.47)
    r = .641-.147*np.sin(pi*t)+.133*np.cos(2.73*t)+t**5*.29
    r += broad+.063*ridge**2+.013*np.cos(16.*pi*t+a*6.)
    y = -.33+.832*t+(.112*lobe+.043*np.sin(4.*a))*t**3
    p = np.stack((r*np.sin(a), y, r*np.cos(a)), -1)
    rgb = pigment(0, (.321*ridge+.54*t**3+.17*np.cos(29.*t))*ease(.0, .47, t))
    patch(parts[0], p, s, t, 0, .0, rgb, t**4*.046)
    x, u = np.meshgrid(np.linspace(.0, 1., 28 if fine else 16),
                       np.linspace(0., 1., count), indexing='ij')
    # x increases towards the center of the animal.
    a = u*tau
    rim = r[-1:, :] + .021
    a += .123*np.sin(2.*x)*x
    r = mix(rim, .069+.021*np.cos(a*6.), x**1.15)
    ribs = .5+.5*np.cos(54.*a+.64*np.cos(8.*x)+.8*np.sin(6.*a))
    ridges = .5+.5*np.cos(36.*a+.68*np.cos(5.*a))
    radius = r+.048*np.sin(x*pi)**2*np.sin(6.*a+12.*x)
    y = mix(y[-1:, :]-.034, .526, x)
    y += .144*ease(0., .12, x)*(1.-ease(.3, .6, x))
    y += .088*ease(.58, .85, x)-.38*ease(.92, 1., x)
    y += .063*ribs**3*np.sin(pi*x)+.113*ridges*(1.-x)
    p = np.stack((radius*np.sin(a), y, radius*np.cos(a)), -1)
    rgb = pigment(1, (.274+.51*ribs+.37*ridges-.12*x)*(1.-.96*ease(.843, .986, x)))
    patch(parts[1], p, u, x, 1, .0, rgb, .036+.014*ribs)


def ray(mesh, fine, group, i, count, start, run, high, thick, rng):
    sides = 12 if fine else 6
    samples = 23 if fine else 10
    if group==2:
        sides = 10 if fine else 5
        samples = 17 if fine else 8
    step, s = np.meshgrid(np.linspace(0., 1., samples), np.linspace(0., 1., sides+1), indexing='ij')
    # Preserve a rounded nematocyst bulb even in a macro photograph.
    # Use more loops near the tip, with a sinusoidal final cap.
    m = 7 if fine else 3
    approach = np.linspace(.0, .909, samples-m)
    cap = .909+.091*np.sin(np.linspace(.0,pi*.5-.012,m+1)[1:])
    step = np.broadcast_to(np.r_[approach,cap][:,None], step.shape)
    t = step[:, :1]
    angle = tau*(i+.5*(group%2)+rng.uniform(-.251, .251))/count
    phase = angle+rng.random()*.968+group*2.137
    size = rng.uniform(.733, 1.173)
    tilt = rng.uniform(-.4,.34)
    base = start*rng.uniform(.927, 1.094)
    r = base+run*size*(t**1.37+.04*np.sin(7.8*t)+.13*t*np.sin(6.*t+phase))
    a = angle+tilt*t**1.5+.09*np.cos(phase+7.1*t)*t
    r += .077*size*np.sin(phase+5.76*t)*t**1.34
    h = .409 if group>2 else .463
    y = h+high*size*(.017*np.sin(2.*pi*t)+t*(1.+.091*np.sin(5.08*t)))
    if group==3:
        y -= .146*t**2.8
    y += .074*np.sin(phase+6.345*t)*t
    offset = np.column_stack((r*np.sin(a), y, r*np.cos(a)))
    tangent = unit(np.gradient(offset, axis=0))
    # Project a side direction through the current tangent to avoid
    # winding jumps as the longer tentacles turn outwards.
    sideways = np.broadcast_to((cos(angle), 0., -sin(angle)), offset.shape)
    outer = unit(np.cross(sideways, tangent))
    perp = unit(np.cross(tangent, outer))
    phi = tau*s
    knob = np.exp(-((step-.914)*12.67)**2)
    band = np.cos(41.*step+phase+phi)
    breadth = thick*rng.uniform(.789, 1.142)
    tendril = (.467 if group==2 else .521 if group==3 else .584)
    stem = 1.-.717*step-.088*ease(.36,.837,step)+tendril*knob
    ro = breadth*stem*(1.+.041*band+.051*np.cos(5.*phi+3.*step))
    ro *= np.sqrt(1.-np.maximum(.0,(step-.938)/.062)**2)
    cross = perp[:,None,:]*np.sin(phi[...,None]) + outer[:,None,:]*np.cos(phi[...,None])*(.796+.178*t[:,None,:])
    p = offset[:,None,:]+cross*ro[...,None]
    rgb = pigment(group, .681*step+.169*np.cos(3.*phi+phase)+.136*band+.038+.127*sin(phase*6.41))
    collar = ease(.0, .38, step)
    streak = .278*ease(.867, .962, step)+.39*np.exp(-((step-.692)*42.)**2)
    milk = np.array([1., .955, .646]) if group in (2,4) else np.array([1., .845, .506])
    rgb = mix(rgb, milk, streak[...,None])
    rgb *= (.65+.35*collar)[...,None]
    patch(mesh, p, s, step, group, phase, rgb, (.43 if group==2 else 1.)*step**1.731)


def geometry(fine):
    mesh = [Mesh() for _ in NAMES]
    rng = Random(4784)
    main_body(mesh, fine)
    for g, numbers in enumerate([(18, .208, -.062, .396, .051),
                                 (43, .674, .798, .84, .066),
                                 (31, .539, .528, .951, .071),
                                 (25, .389, .21, .795, .061)], start=2):
        count, start, run, high, thick = numbers
        for i in range(count):
            ray(mesh[g], fine, g, i, count, start, run, high, thick, rng)
    return mesh


def studio(parts):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    scene.render.fps=30
    scene.frame_start=1
    scene.frame_end=164
    scene.unit_settings.system='METRIC'
    group=bpy.data.collections.new('Suncup  ·  Opalfin nursery')
    scene.collection.children.link(group)
    for i,(section,name) in enumerate(zip(parts,NAMES)):
        p,n,t,b,c,f=section.arrays()
        ink=np.c_[c[:,:3]**2.16, np.ones(len(p))]
        mat=surface_material(name+'  ·  mesoglea')
        bsdf=mat.node_tree.nodes.get('Principled BSDF')
        bsdf.inputs['Coat Weight'].default_value=.352 if i else .116
        bsdf.inputs['Roughness'].default_value=.426 if i else .701
        bsdf.inputs['Subsurface Weight'].default_value=.126 if i else .051
        obj=object_with_mesh(group,name,p,f,mat,ink)
        data=obj.data
        for key,a in [('Tissue',b[:,0]),('Phase',b[:,1]),('Bend',c[:,3])]:
            attr=data.attributes.new(key,'FLOAT','POINT')
            attr.data.foreach_set('value',a.astype('f').ravel())
        mapping=data.uv_layers.new(name='Growth')
        mapping.data.foreach_set('uv',t[f.ravel()].astype('f').ravel())
        if i>=2:
            obj.shape_key_add(name="Feeding")
            retracted=obj.shape_key_add(name='Withdraw')
            folded=p.copy()
            folded[:,(0,2)]*=(1.-.52*c[:,3:4])
            folded[:,1]-=c[:,3]*(.19+.029*i)
            retracted.data.foreach_set('co',blender_points(folded).ravel())
            for frame,value in [(1,.133),(36,.012),(48,.935),(66,.916),(109,.009),(164,.133)]:
                retracted.value=value
                retracted.keyframe_insert(data_path='value',frame=frame)
            flow=obj.shape_key_add(name='Surge')
            moved=p.copy()
            moved[:,0]+=.175*np.sin(b[:,1]*.651)*c[:,3]
            moved[:,2]+=.133*np.cos(b[:,1])*c[:,3]
            flow.data.foreach_set('co',blender_points(moved).ravel())
            for frame,value in [(1,.75),(38,-.0),(74,.63),(105,.143),(139,.998),(164,.75)]:
                flow.value=value
                flow.keyframe_insert(data_path='value',frame=frame)
    scene.frame_set(31)
    scene.world=bpy.data.worlds.new('Tide')
    scene.world.color=(.164,.187,.217)
    bpy.ops.wm.save_as_mainfile(filepath=str(HERE/'Suncup.blend'),compress=True)


def run():
    with DEST.open('wb') as stream:
        stream.write(struct.pack('<4sI', b'RUN2',2))
        for fine in (True, False):
            parts=geometry(fine)
            mesh=Mesh()
            for segment in parts:
                a,b,c,d,e,f=segment.arrays()
                mesh.add(a,f,c,d,e,b)
            data=mesh.arrays()
            radius=length(data[0][:,(0,2)]).max()
            assert radius<2.2
            print(len(data[0]), 'vertices', len(data[-1]), 'faces, radius', round(radius,3))
            Mesh.write_arrays(stream,data)
            if fine and bpy and '--save' in sys.argv:studio(parts)


if __name__=='__main__':
    run()

