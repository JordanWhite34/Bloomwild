"""Pollinators of Starfall
Blender 4.3.2. From the Bloomwild folder run
blender -b --factory-startup --python-exit-code 1 --python Blender/pollinators.py

The copper swift is a diurnal, broad-banded hawkmoth. The jewel comet
folds long hindwings under its shoulders and flies in the blue hour.
The editable meshes use the same vertex order, scale colours and tissue
coordinates as the game. Play frames 1–96 for a slowed flight study or
mute the three shape-key curves to examine the venation in the rest pose.
"""
import sys
import struct
from math import sin, cos, pi, tau, sqrt, exp
from pathlib import Path
from random import Random

import bpy
from mathutils import Vector
import numpy as np

SOURCE = Path(__file__).resolve().parent
OUT = SOURCE.parent / 'Godot' / 'art' / 'pollinators'
# Millimetres. The game is Y up, with the head towards positive Z.
UP, RIGHT, FORWARD = np.eye(3)[[1, 0, 2]]
FUR, FACE, TAIL, EYE, PEARL, FEELER, LEG, TONGUE, FORE, HIND, FORE_VEIN, HIND_VEIN, PLUME = range(13)
SLOTS = ['Mantle', 'Palps', 'Abdomen', 'Compound eye', 'Glints', 'Antennae',
         'Legs', 'Proboscis', 'Forewing', 'Hindwing', 'Radial veins', 'Hind veins', 'Hair scales']
INK = '271829'


def unit(v):
    return v / max(1e-12, np.linalg.norm(v))


def rgb(value):
    return np.array(tuple(bytes.fromhex(value))) / 255. if isinstance(value, str) else np.asarray(value)


def ease(a, b, x):
    s = min(1., max(0., (x - a) / (b - a)))
    return s * s * (3. - 2. * s)


def mix(a, b, t):
    return a + (b - a) * t


def cubic(a, b, c, d, t):
    q = 1. - t
    return a*q**3 + 3.*b*t*q*q + 3.*c*q*t*t + d*t**3


def curve(points, n):
    return [cubic(*np.array(points), i / n) for i in range(n + 1)]


def tongue(t, opened):
    # A long tubular galea coils inwards beneath the palps. Its arc length
    # stays nearly constant as curvature relaxes on the approach to nectar.
    turn = mix(-10.81, -1.36, opened)
    a = -.148
    b = a + turn * t
    r = 143. / turn * (1. - .281 * t * (1. - opened))
    return np.array((2.4*t*(1.-opened), -9. + r*(cos(a)-cos(b)), 62. + r*(sin(b)-sin(a))))


def pigment(u, v, hind, jewel):
    # Scales in bands of alternating direction. Vertex colour also paints
    # the Blender model, independent of the runtime micro-scale shader.
    wave = u + .064 * sin(4.1*v + .4*u) + .022 * sin(14.*v + .6)
    field = 1. - ease(.731, .932, wave)
    if jewel:
        base = mix(rgb('312549'), rgb('237276' if not hind else '29827a'), field)
        silk = ease(.152, .49, wave) * (1. - ease(.56, .764, wave))
        base = mix(base, rgb('87f3d1' if hind else '5ecace'), silk)
    elif hind:
        base = mix(rgb('332033'), rgb('f98927'), field)
    else:
        base = mix(rgb('432939'), rgb('ad5226'), field)
        base = mix(base, rgb('f3ae4c'), ease(.31, .52, wave)*(1. - ease(.537, .69, wave)))
    base = mix(base, rgb('f7dfae' if not jewel else '96fbdd'), .84*exp(-((wave-.669)/.042)**2))
    return mix(base, rgb('261d2a'), .85*max(ease(.905, 1., v), 1.-ease(.0, .126, v)))


class Moth:
    def __init__(self, jewel, far):
        self.jewel, self.far = jewel, far
        self.key = ('comet' if jewel else 'copper') + ('_field' if far else '')
        self.p, self.faces, self.n, self.channels, self.dye = [], [], [], [], []
        self.rng = Random(653 + int(jewel))
        self.hair = '204756' if jewel else '673c32'
        self.sun = '61dbc7' if jewel else 'dc8739'
        self.cream = 'c1fce6' if jewel else 'ffe0aa'

    def pt(self, p, normal, color, tissue, u=0., v=0., weight=0.):
        self.p.append(p)
        self.n.append(normal)
        self.channels.append((u, v, tissue, weight))
        self.dye.append(rgb(color))
        return len(self.p)-1

    def join(self, row, after, n, loop=True):
        for j in range(n if loop else n-1):
            k = (j+1) % n
            self.faces.extend([(row+j, row+k, after+j), (row+k, after+k, after+j)])

    def oval(self, center, radii, tissue, col, sides=12, rings=7, direction=FORWARD, weight=0.):
        center = np.array(center)
        axis = unit(np.array(direction, float))
        x = unit(np.cross(UP if abs(axis[1]) < .93 else FORWARD, axis))
        y = np.cross(axis, x)
        for i in range(rings+1):
            u = i / rings
            rho = sin(pi*u)
            b = len(self.p)
            for j in range(1 if i in (0, rings) else sides):
                v = j / sides
                outward = rho*(x*cos(tau*v) + y*sin(tau*v)) - axis*cos(pi*u)
                p = center + radii*outward
                color = col(u, v, p) if callable(col) else col
                self.pt(p, outward/np.array(radii), color, tissue, u, v, weight)
            if i in (1, rings):
                for j in range(sides):
                    start = b if i == 1 else last
                    pole = last if i == 1 else b
                    self.faces.append((pole, start+j, start+(j+1)%sides))
            elif i: self.join(last, b, sides)
            last = b

    def tube(self, path, radii, tissue, col, sides=5, extent=(0.,1.)):
        path = np.array(path)
        frame = RIGHT
        for i, p in enumerate(path):
            t = i/(len(path)-1)
            d = unit(path[min(len(path)-1, i+1)] - path[max(0, i-1)])
            if abs(frame.dot(d))>.96: frame = UP if abs(d[1])<.93 else FORWARD
            y = unit(np.cross(d, frame))
            frame = np.cross(y, d)
            radius = radii[i] if isinstance(radii, list) else mix(radii[0], radii[1], t)
            s = len(self.p)
            for j in range(sides):
                v = j / sides
                n = frame*cos(tau*v) + y*sin(tau*v)
                c = col(t, v, p) if callable(col) else col
                self.pt(p+radius*n, n, c, tissue, t, v, mix(*extent, t))
            if i: self.join(s-sides, s, sides)

    def tuft(self, p, delta, width, color, key=PLUME):
        p, delta = np.array(p), np.array(delta)
        d = unit(delta)
        side = unit(np.cross(d, UP)) * width
        a = self.pt(p, UP, self.hair, key)
        self.pt(p+delta*.426+side, UP+.618*unit(side), color, key, .4, 1.)
        self.pt(p+delta*.478+UP*width*.782, UP, rgb(color)*1.07, key, .5, .5)
        self.pt(p+delta*.426-side, UP-.618*unit(side), color, key, .4, 0.)
        self.pt(p+delta, UP, color, key, 1., .5)
        self.faces.extend([(a, a+1, a+2), (a, a+2, a+3), (a+1, a+2, a+4), (a+2, a+3, a+4)])

    def body(self):
        lite = self.far
        jewel = self.jewel
        def hairs(u,v,p):
            side = abs(p[0]) / 19.
            stripe = ease(.26, .44, side)*(1.-ease(.53, .69, side))
            fur = mix(rgb(self.hair), rgb(self.cream), stripe*.84)
            return fur * (.85+.21*sin(17.*u+3.*v))

        self.oval((0, 0, 16), (19, 18, 28), FUR, hairs, 7 if lite else 19, 5 if lite else 13)
        self.oval((0, .6, 46), (15.6, 14.7, 15.7), FACE, self.hair, 6 if lite else 16, 4 if lite else 10)
        # A continuous abdomen under the overlap of the segment rims.
        widths = [4., 8., 11., 13., 14., 15., 14., 9.]
        n = 6 if lite else 14
        for i, width in enumerate(widths):
            z = -76. + i*10.46
            radius = width*(.86 if jewel else 1.)
            b = len(self.p)
            c = self.sun if i in (2,4,6) else self.hair
            for j in range(n):
                normal = np.array((cos(tau*j/n), sin(tau*j/n), .0))
                p = np.array((0, -3.6+.058*(z+74.), z)) + radius*normal
                self.pt(p, normal, c, TAIL, i/7, j/n)
            if i: self.join(previous, b, n)
            previous = b
            if not lite and 0<i<7:
                center = (0, -3.6+.058*(z+74.), z)
                bands = self.sun if i in (1,3,5) else self.hair
                def segment(u,v,p):
                    rim = ease(.736, .93, u)
                    block = ease(.624, .814, abs(cos(v*tau)))
                    return mix(rgb(bands),rgb(self.cream),max(.72*rim,.96*block if i%2 else .0))
                self.oval(center,(radius*1.075,radius*1.063,8.27),TAIL,segment,13,6)
        for j in range(-2,3):
            self.tuft((j*2., -3., -64.),(j*(5.1 if jewel else 7.4),2-abs(j),-24.+abs(j)*2.4),
                      5.18,self.sun if abs(j)==2 else INK)
        if not lite:
            # Tufts run back from the collar. They are coloured and sculpted
            # individually so the silhouette holds up in close-up.
            for j in range(106):
                v = self.rng.uniform(.03, pi-.03)
                u = self.rng.uniform(-.81,.92)
                k = sqrt(max(.0,1.-u*u))
                p = np.array((18.72*k*cos(v),17.8*k*sin(v),16.+27.*u))
                d = (1.36*cos(v),1.83*sin(v),-self.rng.uniform(3.6,9.))
                c = self.cream if .27 < abs(cos(v)) < .467 else self.sun if u>.63 else self.hair
                self.tuft(p,d,self.rng.uniform(.491,1.51),rgb(c)*self.rng.uniform(.716,1.124))
            self.oval((0.,5.4,34.8),(17.1,11.9,5.8),FUR,self.cream,14,5)
        for s in [-1., 1.]:
            # Compound eye, aureole and tiny corneal glints.
            if not lite:
                self.oval((s*12.4,2.,48.6),(7.86,10.,9.15),FACE,self.sun,14,8)
            self.oval((s*13.3,2.3,49.4),(7.21,9.39,8.68),EYE,'16111f',5 if lite else 15,4 if lite else 11)
            if not lite:
                self.oval((s*18.32,6.13,54.1),(1.23,1.48,1.22),PEARL,'eefdfb',7,4)
                self.oval((s*7.44,-4.9,56.7),(4.26,6.,10.1),FACE,self.cream,9,6)
            antenna = curve([(s*6.,8.,53.),(s*10.,15.,69.),(s*32.,22.,83.),(s*34.,17.,96.)],4 if lite else 14)
            width = [1.1 + 1.08*sin(pi*i/(len(antenna)-1)) for i in range(len(antenna))]
            width[-1]=.41
            self.tube(antenna,width,FEELER,lambda t,*_: self.cream if t>.81 else INK,3 if lite else 6)
            if not lite and jewel:
                for j in range(3,13):
                    a=antenna[j]
                    self.tube([a,a+(s*6.1,1.,-3.41)],(.447,.086),FEELER,self.sun,3)
            for k in range(3):
                z = [34.,16.,3.][k]
                femur = (s*7.,-5.,z)
                knee = (s*(16.+3.*k),-11.,z+7.-7.*k)
                ankle = (s*(18.+3.*k),-29.,z+18.-22.*k)
                foot = (s*(19.+2.*k),-34.,z+24.-25.*k)
                claw = (s*(19.+2.*k),-34.33,z+28.-28.*k)
                path = [femur,knee,ankle,foot,claw] if not lite else [femur,knee,foot]
                width = [1.97,1.41,.962,.667,.24] if not lite else [1.96,1.61,.58]
                self.tube(path,width,LEG,lambda t,*_: INK if t>.42 else self.sun,3 if lite else 5)
                if not lite:self.oval(knee,(1.78,1.78,1.78),LEG,self.cream,6,4,weight=.25)
        n=9 if lite else 36
        self.tube([tongue(i/n,1.) for i in range(n+1)],(1.46,.731),TONGUE,
                  lambda t,*_: self.sun if t>.925 else '342633',3 if lite else 6)

    def wing(self, side, hind):
        # The angular forewing overlies a pleated fan. Chord varies along
        # the radius, with a narrow outer lobe on the nocturnal hindwing.
        jewel = self.jewel
        far = self.far
        def point(u,v):
            if hind:
                x = 10. + u*(101. if jewel else 86.)
                front = 15. - 52.*u + 7.*sin(pi*u)
                rear = -12. - 38.*u - (64. if jewel else 43.)*sin(pi*u)**.79
                if jewel:
                    # A blunt-ended streamer, twisting up at the free edge.
                    flame = exp(-((u-.603)/.091)**4)
                    rear -= 52.*flame+24.*exp(-((u-.59)/.151)**2)
                    x -= 2.83*flame*v*v
                else:
                    rear -= 2.77*sin(tau*5*u)**2
                y = 1.1 + 1.17*sin(pi*v)
                if jewel:y+=flame*v**3*(10.+96.*(u-.6))
                sweep = 7.
            else:
                x = 11. + u*(155. if jewel else 142.)
                front = 38. + (15. if jewel else 7.)*u + 11.*sin(pi*u)
                rear = -3. + 41.*u - (83. if jewel else 64.)*sin(pi*u)**.782
                rear -= 3.74*sin(tau*3.5*u)**2
                y = 8.4 + 4.6*sin(pi*v)
                sweep = 14.
            z = mix(front,rear,v)
            x -= v*(sweep*sin(pi*u)**.83 + (4 if hind else 9)*u*u)
            y += sin(pi*u)*(.86*cos(6.*pi*v + u*4.)+2.83) - (6.5 if hind else 3.41)*u*u
            return np.array((side*x,y,z))
        # Span and chord UV coordinates stay with their tissue as it folds.
        columns = 4 if far else 10
        rows = (9 if jewel and hind else 7) if far else (31 if jewel and hind else 20)
        start = len(self.p)
        for i in range(rows+1):
            u = i/rows
            b = len(self.p)
            for j in range(columns+1):
                v = j/columns
                self.pt(point(u,v), UP, pigment(u,v,hind,jewel), HIND if hind else FORE,u,v,side)
            if i:self.join(b-columns-1,b,columns+1,False)
        if far:return
        # Follow the triangles actually sent to the GPU. Sampling the smooth
        # parametric sheet here would bury the finest veins in the pleats.
        grid = np.array(self.p[start:]).reshape(rows+1,columns+1,3)
        def surface(u,v):
            a,b=u*rows,v*columns
            i,j=min(rows-1,int(a)),min(columns-1,int(b))
            a,b=a-i,b-j
            if a+b<1.:
                return grid[i,j]*(1.-a-b)+grid[i+1,j]*a+grid[i,j+1]*b
            return grid[i+1,j+1]*(a+b-1.)+grid[i+1,j]*(1.-b)+grid[i,j+1]*(1.-a)
        # Curved raised ridges on both surfaces. The discal cell closes
        # between the radial and cubital trunks. Branches reach the fringe.
        ribs=[
            ((.0,.036),(.28,.019),(.68,.023),(.981,.046),1.06),
            ((.0,.157),(.25,.204),(.39,.216),(.581,.302),.774),
            ((.581,.302),(.77,.273),(.89,.187),(.988,.171),.622),
            ((.581,.302),(.796,.327),(.886,.359),(.995,.427),.522),
            ((.581,.302),(.73,.364),(.862,.463),(.972,.778),.486),
            ((.32,.221),(.5,.184),(.626,.096),(.83,.02),.486),
            ((.581,.302),(.594,.381),(.581,.543),(.476,.593),.651),
            ((.0,.409),(.21,.479),(.371,.502),(.476,.593),.736),
            ((.29,.513),(.411,.631),(.45,.824),(.391,.97),.51),
            ((.476,.593),(.59,.741),(.623,.821),(.609,.986),.544),
            ((.555,.518),(.691,.659),(.827,.89),(.814,.974),.542),
            ((.01,.666),(.131,.736),(.233,.878),(.217,.979),.559)]
        for j,(p,q,r,s,width) in enumerate(ribs):
            path = curve([p,q,r,s],13 if j==0 or jewel and hind else 8)
            for underside in [False,True] if j<2 else [False]:
                factor=-1. if underside else 1.
                for i,(u,v) in enumerate(path):
                    pos = surface(u,v)
                    prev = point(*path[max(0,i-1)])
                    fut = point(*path[min(len(path)-1,i+1)])
                    edge = unit(np.cross(UP,fut-prev))
                    span = width*(1.-.383*i/len(path))
                    b=len(self.p)
                    for sign in [-1,0,1]:
                        col = self.sun if (j==0 and sign==0) or (j in (1,7) and sign<0) else INK
                        at = pos + edge*span*sign + UP*factor*(.431 if sign else .866)
                        self.pt(at, UP*factor+edge*sign*.87, col, HIND_VEIN if hind else FORE_VEIN,u,v,side)
                    if i:self.join(b-3,b,3,False)
        # Short marginal scales break a hard geometric silhouette.
        for j in range(34):
            u = .084+.864*j/34
            a=surface(u,1.)
            b=surface(u+.015,.999)
            end=a+(a-surface(u,.91))*.289+(b-a)*.227
            i=len(self.p)
            for p,t in [(a,u),(b,u+.015),(end,u+.004)]:
                self.pt(p,UP, self.cream if j%7 in (1,2,3) else INK,HIND_VEIN if hind else FORE_VEIN,t,1.,side)
            self.faces.append((i,i+1,i+2))

    def export(self):
        p=np.asarray(self.p)/1000.
        f=np.asarray(self.faces)
        expected=np.asarray(self.n)
        normal=np.cross(p[f[:,1]]-p[f[:,0]],p[f[:,2]]-p[f[:,0]])
        flip=(expected[f].sum(axis=1)*normal).sum(axis=1)<0.
        f[flip]=f[flip][:,[0,2,1]]
        normal[flip]*=-1.
        n=np.zeros_like(p)
        for j in range(3):np.add.at(n,f[:,j],normal)
        n/=np.maximum(1e-14,np.linalg.norm(n,axis=1,keepdims=True))
        assert np.linalg.norm(normal,axis=1).min()>1e-14, self.key
        assert np.linalg.norm(n,axis=1).min()>.999, self.key
        rgb=np.clip(self.dye,0.,1.)
        channels=np.array(self.channels)
        assert all(np.isfinite(a).all() for a in (p,n,rgb,channels))
        with (OUT/(self.key+'.bio')).open('wb') as out:
            out.write(struct.pack('<4sII',b'BIO3',len(p),f.size))
            for arr in [p,n,rgb,np.zeros_like(p),channels]:
                out.write(arr.astype('<f4').tobytes())
            out.write(f[:,[0,2,1]].astype('<i4').tobytes())
        print(self.key,len(p),'vertices,',len(f),'triangles')
        return p,f,channels,rgb


def preview_pose(points,channels,angle=0.,folded=False):
    result=points.copy()
    category=channels[:,2].astype(np.int32)
    wing=np.isin(category,(FORE,HIND,FORE_VEIN,HIND_VEIN))
    x,y,z=result[wing].T.copy()
    side=np.sign(x)
    span=channels[wing,0]
    hind=np.isin(category[wing],(HIND,HIND_VEIN))
    pivot=np.where(hind,.006,.023)
    radius=np.abs(x)-.01
    if folded:
        sweep=np.minimum(np.where(hind,1.183,1.417),np.arctan2(np.maximum(.0001,radius),pivot-z)*.729)
        sweep*=np.clip((np.hypot(radius,z-pivot)-.004)/.022,0.,1.)
        radius,z=radius*np.cos(sweep)+(z-pivot)*np.sin(sweep), pivot+(z-pivot)*np.cos(sweep)-radius*np.sin(sweep)
        angle=-.346
    theta=angle*(.974+.026*span)
    result[wing,0]=side*(.01+radius*np.cos(theta)-(y-.004)*np.sin(theta))
    result[wing,1]=.004+radius*np.sin(theta)+(y-.004)*np.cos(theta)
    result[wing,2]=z
    if folded:
        for i in np.flatnonzero(category==TONGUE):
            u=channels[i,0]
            x,y,z=1000.*points[i]-tongue(u,1.)
            c,s=cos(9.45*u),sin(9.45*u)
            result[i]=(tongue(u,0.)+(x,y*c-z*s,y*s+z*c))/1000.
    return result[:,[0,2,1]]*(1.,-1.,1.)


def editable(model,group,materials):
    points,faces,channels,dye=model.export()
    label=('Jewel comet' if model.jewel else 'Copper swift') + (' • field' if model.far else '')
    mesh=bpy.data.meshes.new(label)
    mesh.from_pydata(points[:,[0,2,1]]*(1.,-1.,1.),[],faces)
    mesh.update()
    for mat in materials:mesh.materials.append(mat)
    mesh.polygons.foreach_set('material_index',np.ascontiguousarray(channels[faces[:,0],2],dtype=np.int32))
    mesh.polygons.foreach_set('use_smooth',np.ones(len(faces),dtype=bool))
    for j,name in enumerate(['Scales','Tissue and control']):
        uv=mesh.uv_layers.new(name=name)
        data=channels[faces.ravel(),j*2:j*2+2]
        uv.data.foreach_set('uv',np.ascontiguousarray(data,dtype='f').ravel())
    paint=mesh.color_attributes.new(name='Velvet',type='FLOAT_COLOR',domain='POINT')
    rgba=np.c_[dye**2.2,np.ones(len(dye))]
    paint.data.foreach_set('color',np.ascontiguousarray(rgba,dtype='f').ravel())
    obj=bpy.data.objects.new(label,mesh)
    obj['export_key']=model.key
    group.objects.link(obj)
    obj.location=(.184 if model.jewel else -.176,.0,.0)
    if model.far:return
    obj.shape_key_add(name='Basis')
    for name,theta,folded,offset in [('Upstroke',1.073,False,2),('Downstroke',-.899,False,6),('Shelter',0.,True,0)]:
        key=obj.shape_key_add(name=name)
        shape=preview_pose(points,channels,theta,folded)
        key.data.foreach_set('co',np.ascontiguousarray(shape,dtype='f').ravel())
        if folded:
            key.value=0.
            for frame,value in [(1,0.),(40,0.),(53,1.),(74,1.),(88,0.),(97,0.)]:
                key.value=value
                key.keyframe_insert(data_path='value',frame=frame)
        else:
            for frame in range(1,98,2):
                key.value=1. if (frame-1)%8==offset and (frame<40 or frame>=89) else 0.
                key.keyframe_insert(data_path='value',frame=frame)


def wing_material(material,jewel,hind):
    # A UV-space enamel eye, editable as a colour ramp. The runtime
    # shader adds its own scale texture, iridescence and crescent glint.
    mat=material.copy()
    mat.name=('Comet ' if jewel else 'Copper ')+material.name
    tree=mat.node_tree
    def node(kind,x,y=0):
        block=tree.nodes.new('ShaderNode'+kind)
        block.location=(x,y)
        return block
    tint=next(n for n in tree.nodes if n.type=='VERTEX_COLOR')
    tint.location=(-746,249)
    eye=node('UVMap',-1680)
    eye.uv_map='Scales'
    source=eye.outputs[0]
    for op,x,values in [('SUBTRACT',-1470,(.585,.588,0.) if hind else (.748,.405,0.)),
                        ('MULTIPLY',-1260,(6.14,7.31,0.) if hind else (8.04,4.98,0.)),
                        ('LENGTH',-1050,None)]:
        calc=node('VectorMath',x)
        calc.operation=op
        tree.links.new(source,calc.inputs[0])
        if values:calc.inputs[1].default_value=values
        source=calc.outputs['Value' if op=='LENGTH' else 'Vector']
    ramp=node('ValToRGB',-858)
    ramp.label='Ocellus'
    tree.links.new(source,ramp.inputs['Fac'])
    stops=ramp.color_ramp.elements
    silk='c6fbed' if jewel else 'ffe2a6'
    foils='59def1' if jewel else 'ffc553'
    palette=[(.0,INK),(.14,INK),(.246,'80deff'),(.34,'eeffff'),(.374,INK),
             (.428,INK),(.481,foils),(.59,foils),(.68,INK),(.78,silk),(.84,silk),(.884,INK),(.949,INK),(1.,INK)]
    for i,(u,hexcode) in enumerate(palette):
        entry=stops[0] if i==0 else stops[-1] if u==1. else stops.new(u)
        entry.color=(*rgb(hexcode)**2.2,0. if u==1. else 1.)
    blend=node('MixRGB',-478,119)
    tree.links.new(ramp.outputs['Alpha'],blend.inputs[0])
    tree.links.new(tint.outputs['Color'],blend.inputs[1])
    tree.links.new(ramp.outputs['Color'],blend.inputs[2])
    tree.links.new(blend.outputs[0],tree.nodes['Principled BSDF'].inputs['Base Color'])
    return mat


def studio():
    scene=bpy.context.scene
    scene.name='Bloomwild • Pollinators of Starfall'
    scene.frame_end=96
    scene.frame_set(1)
    scene.render.fps=24
    scene.render.resolution_x=1600
    scene.render.resolution_y=880
    scene.render.resolution_percentage=100
    scene.world=bpy.data.worlds.new('Silver daylight')
    scene.world.color=(.074,.096,.115)
    for label,at,energy in [('Dawn',(-.19,-.28,.496),4.8),('Rim',(.26,.44,.273),3.6)]:
        light=bpy.data.lights.new(label,'AREA')
        light.energy=energy
        light.shape='DISK'
        light.size=.49
        obj=bpy.data.objects.new(label,light)
        scene.collection.objects.link(obj)
        obj.location=at
        obj.rotation_euler=(-obj.location).to_track_quat('-Z','Y').to_euler()
    camera=bpy.data.cameras.new('Study')
    camera.type='ORTHO'
    camera.ortho_scale=.804
    ob=bpy.data.objects.new('Moths',camera)
    scene.collection.objects.link(ob)
    ob.location=(0.,-.245,.917)
    ob.rotation_euler=(-ob.location).to_track_quat('-Z','Y').to_euler()
    scene.camera=ob
    for screen in bpy.data.screens:
        for area in screen.areas:
            for browser in area.spaces:
                if browser.type=='FILE_BROWSER' and browser.params:
                    browser.params.directory=b' '*(browser.params.bl_rna.properties['directory'].length_max-1)
                    browser.params.directory=b'//'
            if area.type!='VIEW_3D':continue
            view=area.spaces.active
            view.region_3d.view_distance=.78
            view.region_3d.view_rotation=ob.rotation_euler.to_quaternion()
            view.region_3d.view_perspective='ORTHO'
            view.shading.type='SOLID'
            view.shading.color_type='VERTEX'
            view.overlay.show_overlays=False
            view.clip_start=.001
    bpy.data.texts.new('Field notes').write(__doc__)
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE/'Pollinators.blend'),compress=True)


def main():
    if not bpy.app.background or '--factory-startup' not in sys.argv:
        raise RuntimeError('Run as a background Blender script with --factory-startup.')
    bpy.ops.wm.read_factory_settings(use_empty=True)
    OUT.mkdir(parents=True,exist_ok=True)
    materials=[]
    for id,name in enumerate(SLOTS):
        mat=bpy.data.materials.new(name)
        mat.use_nodes=True
        tree=mat.node_tree
        color=tree.nodes.new('ShaderNodeVertexColor')
        color.layer_name='Velvet'
        bsdf=tree.nodes.get('Principled BSDF')
        tree.links.new(color.outputs['Color'],bsdf.inputs['Base Color'])
        bsdf.inputs['Roughness'].default_value=.18 if id==EYE else .529
        materials.append(mat)
    palettes={}
    for jewel in [False,True]:
        palette=materials.copy()
        for layer in (FORE,HIND):
            palette[layer]=wing_material(materials[layer],jewel,layer==HIND)
        palettes[jewel]=palette
    for far in [False,True]:
        group=bpy.data.collections.new('02 • Field models' if far else '01 • Flight study')
        bpy.context.scene.collection.children.link(group)
        group.hide_render=group.hide_viewport=far
        for jewel in [False,True]:
            model=Moth(jewel,far)
            model.body()
            for side in [-1.,1.]:
                model.wing(side,False)
                model.wing(side,True)
            editable(model,group,palettes[jewel])
    studio()


if __name__=='__main__':
    main()
