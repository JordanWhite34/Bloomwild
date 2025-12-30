"""Bloomwild limb library. Run from the Bloomwild directory.

    blender --background --factory-startup --python-exit-code 1 --python Blender/paws.py -- --save-paws

Running python3 Blender/paws.py with NumPy builds only the native meshes.
Each sole and its matching keratin layer share a coordinate system. +Z is
forward, +X medial, and Y=0 is ground contact. The opposite limb is mirrored
at runtime. High detail, field and distant meshes are sampled from the same
surfaces, so small digits and membranes survive a distance transition.
"""
from pathlib import Path
from math import sin, cos, pi, tau, sqrt, ceil, exp
import struct
import sys

import numpy as np

try:
    import bpy
except ModuleNotFoundError:
    bpy = None

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / 'Godot' / 'art' / 'fauna'
SHAPES = {
    'paw': ('Padded paw', (3, 4, 5)),
    'rake': ('Raking claws', (3, 4, 5)),
    'spring': ('Spring foot', (2, 3, 4)),
    'web': ('Swimming web', (3, 4, 5)),
    'hoof': ('Hoof', (1, 2, 3)),
    'bird': ('Bird foot', (2, 3, 4)),
    'grip': ('Grasping hand', (3, 4, 5)),
    'gecko': ('Climbing pads', (3, 4, 5)),
}
# sRGB pigment coefficients. Three fixed components followed by the weight
# of the animal's coat, underside and markings respectively.
HIDE = np.array((.047, .044, .064, .434, .0, .0))
RIDGE = np.array((.065, .057, .078, .488, .041, .023))
CREASE = np.array((.047, .031, .048, .253, .022, .013))
SUEDE = np.array((.098, .061, .054, .109, .073, .007))
SCUTE = np.array((.161, .102, .069, .214, .124, .147))
KERATIN = np.array((.092, .063, .059, .069, .06, .012))
HORN = np.array((.318, .256, .187, .068, .154, .038))
TIP = np.array((.622, .535, .43, .0, .111, .016))
WEB = np.array((.071, .121, .147, .302, .247, .104))
VELVET = np.array((.083, .078, .091, .201, .134, .098))


def smooth(a, b, t):
    x = min(1., max(0., (t - a) / (b - a)))
    return x * x * (3. - 2. * x)


def mix(a, b, t):
    return a + t * (b - a)


def unit(p):
    return p / max(1e-8, np.linalg.norm(p))


def spline(points, t):
    """Cubic sections for continuous tendon and pad silhouettes."""
    x = min(1., max(0., t)) * (len(points) - 1)
    j = min(int(x), len(points) - 2)
    a = points[max(0, j - 1)]
    b, c = points[j], points[j + 1]
    d = points[min(len(points) - 1, j + 2)]
    x -= j
    return b + .5 * x * (c - a + x * (2*a - 5*b + 4*c - d + x * (3*(b-c) + d-a)))


def mound(x):
    return exp(-x*x)


def power(x, k):
    return abs(x) ** k * (-1 if x < 0 else 1)


UP = np.array((0., 1., 0.))
RIGHT = np.array((1., 0., 0.))
FRONT = np.array((0., 0., 1.))


class Surface:
    """An indexed sculpt with independent contact, dye and motion channels."""
    def __init__(self, name, level):
        self.name = name
        self.level = level
        self.points = []
        self.hints = []
        self.uv = []
        self.pigments = []
        self.motion = []
        self.faces = []
        self.islands = []

    def lod(self, near, medium, far):
        return (near, medium, far)[self.level]

    def grid(self, rows, sides, sample, wrap=True, caps=True):
        start = len(self.points)
        width = sides if wrap else sides + 1
        self.islands.append(len(self.faces))
        island = len(self.islands)-1
        for i in range(rows + 1):
            t = i / rows
            for j in range(width):
                u = j / sides
                p, n, dye, motion, shine = sample(t, u)
                if motion is None:
                    # Blend the top of the wrist into the animated ankle,
                    # leaving the sole and all distal phalanges on the toe.
                    link = .694 * smooth(.108, .213, p[1]) * (1. - smooth(-.034, .146, p[2]))
                    motion = (32., 18., 1. - link)
                self.points.append(p)
                self.hints.append(n)
                self.uv.append((t, u, island))
                self.pigments.append(dye)
                self.motion.append((*motion, shine))
        for i in range(rows):
            for j in range(sides):
                a = start + i * width + j
                b = start + i * width + ((j + 1) % width)
                self.faces.extend(((a, b, b+width), (a, b+width, a+width)))
        if wrap and caps:
            for q, ring in enumerate((start, start + rows * width)):
                end = len(self.points)
                inward = ring + (width if not q else -width)
                p = np.mean(self.points[ring:ring+width], axis=0)
                normal = unit(p - np.mean(self.points[inward:inward+width], axis=0))
                self.points.append(p)
                self.hints.append(normal * 4.)
                self.uv.append((1.064 if q else -.064, .5, island))
                self.pigments.append(self.pigments[ring])
                self.motion.append(self.motion[ring])
                for j in range(sides):
                    left, right = ring + j, ring + (j+1) % width
                    self.faces.append((end, left, right) if q else (end, right, left))

    def sweep(self, profile, tint, rows, sides, shape=1., base=.004, detail=None, shine=.021,
              lateral=None):
        # Horizontal tangent and a raised top keep the plantar surface
        # level while the sides roll gently into the toe bed.
        samples = []
        for i in range(rows + 1):
            t = i / rows
            c, w, h = profile(t)
            if lateral is not None:
                side = lateral(t)
            else:
                forward = profile(t+.0001)[0] - profile(t-.0001)[0]
                side = unit(np.cross(UP, forward))
            samples.append((c, w, h, side))

        def skin(t, u):
            center, w, h, side = samples[round(t * rows)]
            x, y = cos(tau * u), sin(tau * u)
            scale = 1. if detail is None else detail(t, x, y)
            p = center + scale * (w * power(x, shape) * side + h * power(y, shape) * UP)
            p[1] = max(base, p[1])
            pigment = tint(t, x, y) if callable(tint) else tint
            return p, x * side + y * UP, pigment, None, shine
        self.grid(rows, sides, skin)

    def pad(self, center, radii, color=SUEDE, axis=FRONT, sides=12, rows=7,
            floor=.002, shape=.817, groove=.0, shine=.017):
        center = np.asarray(center)
        a = unit(np.array((axis[0], 0., axis[2])))
        b = unit(np.cross(UP, a))
        width, height, length = radii

        def skin(t, u):
            polar = pi * (.012 + .976 * t)
            x = cos(tau * u)
            z = sin(tau * u)
            s = sin(polar)
            top = power(cos(polar), shape)
            q = power(s, shape)
            lobes = 1. + groove * (.6 * cos(tau * u * 3.) + .189 * cos(tau * u * 5.))
            p = center + (b * width * power(x, shape) + a * length * power(z, shape)) * q * lobes
            p[1] = max(floor, center[1] + height * top)
            n = (b * x + a * z) * s + UP * top
            tint = color(t, x, z) if callable(color) else color
            return p, n, tint * (.829 + .19 * abs(top) + .039 * sin(7.*tau*u)), None, shine
        self.grid(rows, sides, skin)

    def write(self):
        p = np.asarray(self.points, dtype=np.float64)
        f = np.asarray(self.faces)
        hints = np.asarray(self.hints)
        pigments = np.asarray(self.pigments)
        motion = np.asarray(self.motion)
        normals = np.cross(p[f[:, 1]]-p[f[:, 0]], p[f[:, 2]]-p[f[:, 0]])
        # Keep consistent winding across each island, including the small
        # return under the hoof rim and the caps on the base of each nail.
        areas = np.linalg.norm(normals, axis=1)
        assert np.min(areas) > 1e-12, self.name
        dots = (normals * hints[f].sum(axis=1)).sum(axis=1)
        for a, b in zip(self.islands, self.islands[1:]+[len(f)]):
            if dots[a:b].sum() < 0.:
                f[a:b] = f[a:b][:, [0, 2, 1]]
                normals[a:b] *= -1.
        normals /= areas[:, None]
        n = np.zeros_like(p)
        # Blender uses each face's corner angle when summing smooth
        # normals. Match it here: a long diagonal down the nail should
        # not pull the highlights away from the front of the knuckle.
        tri = p[f]
        for j in range(3):
            left = tri[:, j-1] - tri[:, j]
            right = tri[:, (j+1) % 3] - tri[:, j]
            cos_angle = (left * right).sum(axis=1)
            angle = np.arctan2(areas, cos_angle)
            np.add.at(n, f[:, j], normals * angle[:, None])
        length = np.linalg.norm(n, axis=1)
        assert np.min(length) > 1e-12, self.name
        n /= length[:, None]
        assert p[:, 1].min() >= -.0001, self.name
        key = self.name + ('', '_game', '_light')[self.level]
        arrays = (p, n, pigments[:, :3], pigments[:, 3:], motion)
        assert all(np.isfinite(batch).all() for batch in arrays)
        with (OUT / (key + '.bio')).open('wb') as out:
            out.write(struct.pack('<4sII', b'BIO3', len(p), f.size))
            for batch in arrays:
                out.write(batch.astype('<f4').tobytes())
            out.write(f[:, [0, 2, 1]].astype('<i4').tobytes())
        return key, p, f, np.asarray(self.uv), pigments, motion


class Digit:
    """A single curved finger, with an independent bed for the nail."""
    def __init__(self, shape, count, index):
        self.shape = shape
        self.index = index
        self.phase = 2.836*index + .794*count
        self.thumb = shape == 'grip' and index == count-1
        self.hallux = shape == 'bird' and count == 4 and index == 3
        forward = count - int(shape=='grip' or (shape=='bird' and count==4))
        u = 2.*index / max(1, forward-1) - 1.
        q = abs(u)
        self.position = u
        self.nail_y = .011
        self.plate = False
        self.ridge = .0
        self.swelling = .0
        self.bulb = False
        n = forward
        if shape in ('paw', 'rake'):
            bold = shape == 'rake'
            spread = (.131 + .017 * (n-3)) * (1.18 if bold else 1.)
            x = spread * u
            z = (.348 if bold else .311) - (.041 if bold else .05)*q*q + .011*u
            self.width = (.066 if n==3 else .058 if n==4 else .05) * (1. + .112*(1.-q))
            self.height = .067 + .008*(1.-q)
            self.nail = (.16 if bold else .102) * (1.09-.125*q)
            self.arc = .023 if bold else .009
            self.ridge = .91 if bold else .036
            self.plate = bold
            # The dorsal metacarpal continues to the high proximal
            # joint. Its outer toes slope more steeply toward the pad.
            self.path = [(x*.258,.151,.018),(x*.604,.136,.104),
                         (x*.881,.119-.009*q,z*.633),(x*.991,.088,z*.83),
                         (x*1.037,.057,z)]
        elif shape == 'spring':
            x = u*(.109 + .016*(n-2))
            bias = (.0 if index==1 else .163) if n==2 else .114*q*q
            z = .468 - bias + .012*u
            self.width = (.079 if n==2 else .061 if n==3 else .053) * (1.-.74*bias)
            self.height = .052 + .012*(1.-q)
            self.nail, self.arc = .118-.346*bias, .014
            self.swelling = .12
            self.path = [(x*.272,.124,-.039),(x*.526,.113,z*.263),
                         (x*.841,.084,z*.551),(x*.957,.067,z*.785),(x,.054,z)]
        elif shape == 'web':
            x = (.29+.012*(n-3))*u
            z = .413-.081*q*q+.012*u
            self.width = .038 if n==3 else .032 if n==4 else .027
            self.height = .036
            self.nail, self.arc = .077, .009
            self.ridge = .473
            self.path = [(x*.134,.115,-.011),(x*.389,.097,z*.294),
                         (x*.613,.067,z*.542),(x*.825,.049,z*.77),(x,.041,z)]
        elif shape == 'bird':
            self.plate = True
            self.ridge = .867
            if self.hallux:
                x, z = .099, -.261
                self.width, self.height = .038, .044
                self.nail, self.arc = .111, .029
                self.path = [(.022,.151,.005),(.028,.126,-.048),(.053,.097,-.109),
                             (.087,.066,-.192),(x,.046,z)]
            else:
                x, z = .248*u, .424-.129*q+.021*u
                if n==2:
                    x, z = ((-.133,.311),(.051,.441))[index]
                self.width = (.056 if index==1 else .037) if n==2 else .045-.009*q
                self.height = .049-.011*q
                self.nail = .116+.032*(1.-q)
                self.arc = .024
                self.path = [(x*.146,.114,-.008), (x*.314,.091,.077),
                             (x*.563,.063,z*.443), (x*.824,.056,z*.758), (x,.043,z)]
        elif shape == 'grip':
            # The ulnar rays flare first. Distal pads curl towards the
            # opposing thumb, which grows out of the thenar eminence.
            self.ridge = .44
            self.nail_y = .026
            self.arc = .014
            if self.thumb:
                self.width, self.height = .057, .053
                self.nail = .098
                self.path = [(.014,.103,-.025),(.089,.099,.001),(.151,.09,.039),
                             (.197,.071,.085),(.219,.059,.131),(.222,.054,.186),
                             (.206,.055,.237)]
            else:
                x = -.021 + (.083+.039*(n-2))*u
                z = .446 - .059*q*q + .029*u
                self.width = (.059 if n==2 else .049 if n==3 else .042) * (1.-.101*q+.062*u)
                self.height = .047 + .006*(1.-q)
                self.nail = .095+.009*u
                arch = .011*(1.-q*q)
                reach=(z-.428)*.29
                self.path = [(x*.214,.108,-.003),(x*.539,.121,.071),
                             (x*.751,.119+arch,.133+.47*reach),(x*.909,.091+arch,.191+reach),
                             (x*.975,.094+.43*arch,.244+1.9*reach),(x,.073,z*.724),
                             (x*1.014,.063,z*.852),(x,.054,z)]
        elif shape == 'gecko':
            a = u * 1.18
            radius = .34-.068*q+.018*u
            x, z = sin(a)*radius, .069+cos(a)*radius
            self.width, self.height = (.037 if n<5 else .032),.034
            self.bulb = True
            self.nail, self.arc = .076,.011
            self.nail_y = .019
            self.ridge = .286
            self.path = [(x*.119,.103,.004),(x*.394,.089,.023+z*.305),
                         (x*.641,.057,z*.612),(x*.867,.041,z*.832),(x,.031,z)]
        self.path = np.asarray(self.path)
        self.direction = unit((self.path[-1] - self.path[-2]) * (1., 0., 1.))

    def across(self,t):
        # Rotate the section along the ray. A longer chord through the
        # basal joints avoids a folded inner arc at a splayed knuckle.
        d = .179 if self.thumb else .123
        tangent=spline(self.path,t+d)-spline(self.path,t-d)
        side=unit(np.cross(UP,tangent))
        return unit(mix(side,np.cross(UP,self.direction),.174 if self.thumb else .367))

    def profile(self, t):
        c = spline(self.path, t)
        q = min(1., max(0., t))
        crease = cos((q-.388)*tau*3.393)
        base = .873 + .131*sin(pi*q) + .072*crease
        end = 1. - .654*smooth(.839, 1., q)
        if self.shape in ("paw","rake","spring","web","gecko"):
            # The extensor flattens between each pair of pulley joints.
            # A separate oblique crease traces the compressed last joint
            # above the fat terminal pad. Preserve a broad nail socket.
            spring = self.shape == "spring"
            broad = self.shape in ("paw","rake")
            medial = sin(self.phase)*.011
            joint = mound((q-.418-medial)*9.2)
            distal = mound((q-.738+medial)*11.4)
            tendon = mound((q-.548)*12.7)
            fold = mound((q-.627-medial)*19.2)
            radius = .854+.167*joint+.176*distal-.061*tendon-.039*fold
            height = .806+.163*joint+.149*distal-.035*tendon-.067*fold
            if broad:
                # Thick load-bearing toes run out of the carpal fan.
                # A flatter inner wall leaves narrow gaps between toes.
                collar=mound((q-.856+medial)*18.31)
                radius = .914+.148*joint+.178*distal-.054*fold+.087*collar
                height = .898+.129*joint+.151*distal-.061*fold+.074*collar
                root=1.-smooth(.138,.663,q)
                radius+=.174*root
                height+=.102*root
                c[1]+=.0023*joint-.0017*fold+.0019*collar
            elif spring:
                cowl=mound((q-.842+medial)*21.71)
                narrow=mound((q-.792+medial)*28.74)
                radius+=.047+.118*smooth(.563,.772,q)+.093*cowl
                height+=.061+.124*(1.-smooth(.142,.691,q))+.133*cowl-.092*narrow
                c[1]+=.0054*joint+.004*distal-.0034*tendon
            elif self.bulb:
                # Climbing toes flatten and spread into a spatulate tip.
                breadth=smooth(.563,.791,q)
                root=1.-smooth(.167,.457,q)
                radius+=.564*root+.983*breadth+.136*mound((q-.848)*13.77)
                height+=.613*root-.132*breadth
                c[1]+=.0039*joint
            else:
                root=1.-smooth(.127,.492,q)
                radius+=.171+.564*root
                height+=.161+.627*root
                c[1]+=.0056*joint+.0021*distal-.0039*tendon
            bed=smooth(.829,1.,q)
            return c, self.width*radius*(1.-.422*bed), self.height*height*(1.-.457*bed)
        if self.shape == "bird":
            # The toe lies low between flattened pads, climbing over each
            # joint. Taper the flexor side and preserve the seated nail.
            fold = exp(-((q-.366)*16.37)**2)+exp(-((q-.641)*17.31)**2)
            cuff = exp(-((q-.243)*12.44)**2)+exp(-((q-.538)*14.196)**2)+exp(-((q-.781)*18.022)**2)
            extensor = 1.-smooth(.792,.882,q)
            root = 1.-smooth(.132,.386,q)
            c[1] += extensor*(.0039*cuff-.0035*fold-.0074)
            width = (.942+.048*crease)*(1.+extensor*(.102*cuff-.121*fold-.083+.288*root))
            height = (.927+.041*crease)*(1.+extensor*(.117*cuff-.153*fold-.195+.341*root))
            collar = 1.-extensor
            width = mix(width,base,collar)
            height = mix(height,.927+.078*crease,collar)
            return c,self.width*width*end,self.height*height*end
        if self.shape == "grip":
            # Knuckle prominence, annular ligaments and the terminal
            # pad are one continuous cross-section, including the thumb.
            saddle = .018*sin(self.phase)
            collar = mound((q-.286-saddle)*10.81)
            middle = mound((q-.551+saddle)*13.74)
            tip = mound((q-.861)*11.3)
            root = 1.-smooth(.051,.492,q)
            bed = 1.-.355*smooth(.883,1.,q)
            width = .814+.243*collar+.224*middle+.109*tip+.369*root
            height = .717+.251*collar+.231*middle+.129*tip+.316*root
            if self.thumb:
                # Leave room for the thenar fold on the inside of the
                # opposable metacarpal when the hand closes to a fist.
                width*=.86+.144*root
                height*=.916+.177*root
            return c,self.width*width*bed,self.height*height*bed
        raise ValueError(self.shape)

    def paint(self, t, x, y):
        joint = .5 + .5*cos((t-.393)*tau*3.37+.691*x+.261*sin(self.phase))
        c = mix(HIDE, RIDGE, .236 + .677*joint)
        c = mix(c, CREASE, .521 * (1.-joint)**3)
        if self.shape == 'bird':
            c = mix(c, SCUTE, .371+.14*joint)
        if self.shape == 'grip':
            joint = (exp(-((t-.317)*13.71)**2)+exp(-((t-.571)*13.12)**2)
                     +.694*exp(-((t-.864)*21.591)**2))
            valley = exp(-((t-.688)*24.76)**2)+exp(-((t-.427)*36.14)**2)
            c = mix(HIDE,RIDGE,.176+.629*joint)
            c = mix(c,CREASE,.593*valley)
            c = mix(c,SCUTE,.216*smooth(.624,.941,t)*max(.0,y))
            c *= .922+.081*cos(21.137*x+3.093*t)+.038*sin(41.427*t+5.324*x)
        if self.shape == 'gecko':
            c = mix(c, VELVET, .223+.316*sin(9.*t)**2)
        if self.shape in ("paw","spring","rake","web","gecko"):
            z=t+.013*x+.014*sin(self.phase)
            cuff=mound((z-.726)*15.172)
            crease=mound((z-.624)*21.11)+.641*mound((z-.808)*22.88)
            channel=mound((abs(x)-.581-.094*sin(7.313*t))*6.827)
            grain=.058*cos(61.913*t+3.617*x)+.046*sin(38.819*t-7.882*y+self.phase)
            c=mix(c,SCUTE,(.119+.137*cuff)*max(.0,y))
            c=mix(c,CREASE,(.51*crease+.288*channel)*(.648+.351*y))
            c*=.991+.148*cuff-.183*crease+grain
            if self.shape in ("paw","spring"):
                bed=mound((z-.871)*19.817)
                hood=mound((z-.807)*22.745)
                c=mix(c,SCUTE,.297*bed*max(.0,y))
                c*=1.+.161*bed-.213*hood
        return mix(c, SUEDE, .482*smooth(.216,.93,-y))

    def build(self, sole, claws):
        w = self.width
        start = len(sole.motion), len(claws.motion)

        def groove(t,x,y):
            if self.shape=='grip':
                cords = .073*exp(-(x*5.39)**2)-.044*exp(-((abs(x)-.399)*9.42)**2)
                bead = .041*cos(58.614*t+3.171*x*x)*sin(pi*t)
                return 1.+(cords+bead)*max(.0,y)+.054*sin(24.638*t+3.873*x)*max(.0,-y)
            if self.shape=='bird':
                return 1.+(.051*self.ridge*cos(tau*t*7.5)+.019*sin(19.*t+2.1*x))*max(.0,y)
            z=t+.024*x+.012*cos(self.phase)
            channel=mound((abs(x)-.413-.079*sin(7.313*t))*9.627)
            crease=mound((z-.624)*26.11)+.663*mound((z-.804)*31.38)
            cable=mound((x-.063*sin(8.247*t+self.phase))*4.19)
            ligament=(.714+.143*sin(35.61*z))*(1.-smooth(.714,.854,z))
            grain=.021*sin(21.66*x+51.9*z)+.018*cos(31.91*t+3.682*x)
            surface=(.146*cable-.094*channel)*ligament-.073*crease+grain
            if self.shape in ("paw","spring"):
                # End of the extensor at the nail bed. The skin crease
                # turns down either side and rolls under the cuticle.
                turn=z+.061*x*x+.021*sin(3.413*x+self.phase)
                surface+=.137*mound((turn-.892)*17.1)-.113*mound((turn-.83)*18.7)
                surface-=.068*mound((turn-.664)*23.3)
            if self.bulb:
                surface+=.173*mound((x-.081*cos(5.711*t))*5.413)*smooth(.43,.838,t)
            return 1.+surface*max(.0,y)+.037*max(.0,-y)
        sole.sweep(self.profile, self.paint, sole.lod(17, 5, 3), sole.lod(12, 6, 4),
                   shape=.871 if self.shape!="bird" else .884, base=.006 if not sole.level else .002,
                   detail=groove,lateral=None if self.shape=="bird" else self.across)
        if not sole.level:
            # Contact cushion and the dorsal knuckles are separate forms.
            # The little ridges follow each changing phalanx tangent.
            p, _, h = self.profile(.775)
            length = .072 if self.bulb else .08 if self.shape in ('spring','rake') else .065
            tint = VELVET if self.bulb else SUEDE
            base_width = w*(1.44 if self.bulb else .873)
            if self.shape in ("paw","rake"):
                base_width *= 1.077
                length *= 1.103
            height = max(.014,(p[1]-.697*h)*.545)
            if self.shape=='bird':
                length=.073
                base_width=.843*w
                height=max(.017,(p[1]-.544*h)*.732)
            if self.shape=='grip':
                p,w2,h = self.profile(.846)
                height=.019
                length=.051 if self.thumb else .049+.011*smooth(.362,.431,self.path[-1,2])
                base_width=.949*w2
                tint=mix(RIDGE,SUEDE,.501)
            # Press a broad pad inside the flexor, with a rolled edge
            # and a thin harder contact face. The heel of the cushion
            # extends far enough to fill the rising arch of the toe.
            if self.shape=="gecko":
                height=.0151
                base_width=1.623*w
                length=.074
            else:
                height=max(height,.509*(p[1]-.446*h))
                base_width*=.918
            def suede(t,x,z):
                heel=.213*mound((z+.493+.31*x)*7.83)
                line=.171*mound((z-.416+.231*x)*9.373)
                pressure=.714+.204*sin(pi*t)+.067*cos(16.45*x+3.13*z)+.062*sin(21.717*z+4.715*x)
                stain=mix(tint,RIDGE,.397+.344*(1.-smooth(.389,.626,t)))
                return stain*(pressure+heel-line)
            if self.shape=="grip":
                # The last cushion belongs on the terminal phalanx.
                # Keep its proximal edge clear of the finger hinge.
                height*=.873
                p+=self.direction*.009
            center=.011+height if self.shape=="grip" else .002+height
            sole.pad((p[0],center,p[2]), (base_width,height,length), suede,
                     self.direction, sides=12, rows=6, shape=.803, groove=.065,
                     shine=.033 if self.shape=="grip" else .017)
            if self.bulb:
                for j in range(6):
                    x = j/5.
                    side=np.cross(UP,self.direction)
                    tilt=.193*(x-.62)+.032*sin(self.phase+2.94*x)
                    mid=np.array((p[0],.0097,p[2])) + (x-.441)*.112*self.direction
                    # Lamellae reach below the central disk, everting
                    # towards the tip like the ridges of a thumb print.
                    sole.pad(mid,(base_width*(.639+.352*sin(pi*x)),.0094,.0117),
                             RIDGE*(.781+.411*x),self.direction+tilt*side,8,4,floor=.0011,shape=.721)
            elif self.shape not in ('paw','spring'):
                p, _, h = self.profile(.46)
                p[1] -= (.642 if self.shape=='bird' else .793)*h
                pad_tint=SUEDE*.896 if self.shape!='grip' else mix(SUEDE,RIDGE,.433)
                sole.pad(p,(.801*w,.431*h,length*.793),pad_tint,self.direction,8,5,shine=.033 if self.shape=="grip" else .017)
            count = 7 if self.shape == 'bird' else 4 if self.plate else 0
            for j in range(count):
                t = .282 + .533*j/max(1,count-1)
                self.scute(sole,t,.091 if count==7 else .171)
        self.unguis(claws)
        if self.shape in ("rake", "bird"):
            # Each toe's skin, pads and scutes share its identifier.
            # This lets a giant claw follow the bank or a flying bird
            # gather its talons without pulling a neighbouring toe.
            for k in range(start[0],len(sole.motion)):
                a,b,c,shine=sole.motion[k]
                sole.motion[k]=(-1.-self.index,b,c,shine)
        if self.thumb:
            # The sign of the second channel selects the opposing joint.
            # The same flag covers the nail, both cushions and the tendon.
            for surface, first in zip((sole, claws), start):
                for k in range(first, len(surface.motion)):
                    a, b, c, shine = surface.motion[k]
                    surface.motion[k] = (a, -1.-b, c, shine)

    def scute(self, sole, center, size):
        # Each plate wraps around the phalanx. Its rear edge beds beneath
        # the next plate and the sides return into the tendon.
        def shell(t, u):
            a = 2.582*(u-.5)
            offset = size*(t-.5) + .023*cos(a)
            if self.shape == "rake":
                # Asymmetric abraded margins running back over the
                # previous plate. The furrows spread on extension.
                sn=sin(a)
                seed=.537*self.index+15.39*center
                offset=size*(1.268*t-.706)+.018*cos(a+.22*cos(seed))
                offset+=.0074*cos(6.817*sn+seed)*t+.0031*cos(11.183*sn+seed)
                offset+=.023*sin(seed)*sn+.023*t*(.5-sn*sn)
            if self.shape=="bird":
                seed = .491*self.index+18.71*center
                offset = size*(1.137*t-.629)+.031*cos(a+.076*cos(seed))
                offset += .0057*cos(8.93*sin(a)+seed)*t+.0084*sin(seed)*sin(a)
            at = center + offset
            p,w,h = self.profile(at)
            tangent = self.profile(at+.009)[0]-self.profile(at-.009)[0]
            side = self.across(at) if self.shape=="rake" else unit(np.cross(UP,tangent))
            x,y = sin(a),cos(a)
            shell = .908 + (.252+.087*t)*sin(pi*u)**.421*sin(pi*.862*t)**.644
            if self.shape == "rake":
                ridge=exp(-((x+.041*cos(seed))**2)*16.)
                kerf=exp(-((x-.48*sin(seed))**2)*24.)
                rise=sin(pi*.669*t)**.627*sin(pi*u)**.391
                relief=(.168+.113*t+.127*ridge+.037*cos(14.16*x+seed))*rise
                shell=.923+relief-.022*cos(4.*a+.62*t)-.103*kerf*t**3-.198*t**8
            if self.shape=="bird":
                # Thin overlapping anterior shields, broadest over
                # each knuckle. A nearly buried return curls under the
                # following row instead of cutting a full black seam.
                rail = exp(-((x-.112*sin(seed))*4.85)**2)
                groove = exp(-((x+.571*cos(seed))*5.21)**2)
                lift = sin(pi*.773*t)**.648*sin(pi*u)**.517
                shell = .932+(.146+.071*t+.039*rail-.035*groove)*lift-.132*t**6
            p += shell * (side*w*power(x,.884) + UP*h*power(y,.884))
            hue = SCUTE if self.shape=='bird' else mix(RIDGE,SCUTE,.311)
            dye = mix(hue,CREASE,.802*smooth(.749,1.,t))
            if self.shape == "rake":
                hue = mix(HIDE,SCUTE,.202+.26*t+.113*ridge)
                dye = mix(hue,CREASE,.574*(1.-smooth(.04,.371,t))+.27*kerf)
                dye *= .873+.218*t+.126*cos(19.92*x+seed)+.157*ridge
                return p,side*x + UP*y,dye,(32.,t,1.),.075+.0051*x
            if self.shape=="bird":
                dye = mix(SCUTE,CREASE,.621*smooth(.773,1.,t))
                dye *= .716+.221*t+.106*rail-.039*groove+.052*cos(28.167*u+seed)
            return p,side*x + UP*y,dye*(.851+.196*t+.079*cos(32.*u)),None,.071
        sole.grid(4,8,shell,wrap=False,caps=False)

    def unguis(self, mesh):
        s = self.shape
        side = np.cross(UP,self.direction)
        t0 = .918 if s in ('grip','gecko') else .902 if s=='web' else .891
        root, width, height = self.profile(t0)
        root[1] += height*(.569 if s in ('grip','gecko') else .235)
        width*=.716 if s=='grip' else .418 if s=='gecko' else .793 if s in ("paw","rake") else .661
        height=width*(.669 if s=='grip' else .417 if s=='gecko' else .848 if s=='paw' else 1.071)
        reach = self.direction * self.nail

        def plate(t,u):
            # Store displacement along this specific digit so resizing a
            # nail never pulls its root sideways out of the nail bed.
            x, y = cos(tau*u),sin(tau*u)
            taper = max(.018,(1. - t**1.27)**.834)
            if s in ("paw","rake"):
                # Convex keratin plates widen into striated, chipped cutting
                # edges. The inner border is compressed by contact wear.
                taper = max(.051,(1.-t**1.552)**.716)
                taper *= 1.+.049*cos(5.*tau*u+.867*t)+.031*cos(4.*tau*t)
            if s=='rake':
                # Blunt concave ground face. A lateral kerf is cut
                # into one side from the thick base to the worn tip.
                seed=7.14*self.index
                taper=max(.097,(1.-t**1.722)**.704)
                taper*=1.+.063*cos(4.*tau*u+1.193*t+seed)+.027*cos(6.*tau*t+seed)
                taper*=1.-.172*smooth(.716,.96,t)*exp(-((y-.13)**2)*19.)
            if s=='grip':
                taper=max(.055,(1.-t**1.593)**.711)*(.984+.093*cos(4.*tau*u+1.591*t))
            # Rounded dorsal nail and flatter, worn ventral face. The
            # keel runs off centre as the toe turns. A narrow groove
            # follows each wall into a dark red-brown basal quick.
            groove=mound((abs(x)-.623-.083*sin(self.phase+2.651*t))*8.25)
            keel=mound((x-.164*sin(self.phase+2.11*t))*4.13)
            cut=.077*groove+.056*mound((t-.724-.123*x)*18.6)
            wall=1.+.119*keel*max(.0,y)-cut+.034*sin(8.144*t+4.6*x+self.phase)
            sway=.047*sin(pi*t)*cos(self.phase)
            p=root+reach*t+side*width*taper*(x*wall+sway)*(.828+.177*abs(y))
            p[1]=max(.004,mix(root[1],self.nail_y,t)+self.arc*sin(pi*t)
                     +y*height*taper*wall*(.694+.267*max(.0,y)))
            c = mix(KERATIN,HORN,smooth(.041,.573,t))
            c = mix(c,TIP,smooth(.554,.986,t))
            c *= (.849+.172*y+.119*abs(y)**2+.083*cos(13.*tau*u+1.3*t))
            if s in ('paw','web','grip','gecko'):
                c = mix(c,SUEDE,.247)
            if s in ("paw","rake"):
                c *= .683+.097*sin(t*tau*4.17+2.317*x)+.066*cos(tau*u*3.75)
            if s=='rake':
                p[1]=max(.003,p[1]+.117*height*max(.0,-y)*taper)
                c *= .914+.067*sin(4.93*tau*u+1.437*t+seed)
            if s=='grip':
                c *= .773+.121*cos(6.*tau*u+1.69*t)+.089*sin(4.13*tau*t+.814*x)
                p[1] += .061*height*max(.0,y)*cos(9.*tau*u)*taper
            c*=.941+.139*keel-.134*groove+.056*sin(17.79*t+5.35*x+self.phase)
            motion = (reach[0],t,reach[2])
            return p,side*x + UP*y,c,motion,.136+.079*t
        mesh.grid(mesh.lod(10,4,2),mesh.lod(10,5,4),plate)


def palm(sole,shape,count):
    width,back,front,height = {
        'paw': (.161,.142,.214,.113),
        'rake': (.159,.147,.192,.114),
        'spring': (.143,.209,.206,.127),
        'web': (.142,.122,.186,.096),
        'bird': (.104,.105,.149,.124),
        'grip': (.141,.116,.216,.088),
        'gecko': (.149,.126,.167,.081),
        'hoof': (.141,.141,.12,.119),
    }[shape]
    width *= 1. + .042*(count-4) if shape!='hoof' else 1.
    # Fascia over the carpal bones drops into valleys between rays.
    # Its dorsal contour meets each extensor before the toe separates.
    if shape in ("web","gecko"):
        body=np.array([
            (0.,.114,-back,.021,.037),(0.,.117,-back*.816,.09,.093),
            (.0,.121,-back*.485,.117,.114),(.0,.116,-.006,.124,.119),
            (.0,.108,front*.312,width*.974,.091),(.0,.096,front*.612,width,.068),
            (.0,.082,front*.826,width*.726,.05),(.0,.074,front,width*.296,.024)])
    elif shape=="spring":
        body=np.array([
            (.0,.105,-back,.028,.036),(.0,.114,-back*.818,.071,.094),
            (.0,.119,-back*.418,.103,.124),(.0,.114,-.012,.123,.121),
            (.0,.111,front*.348,width*.948,.101),(.0,.101,front*.627,width,.069),
            (.0,.088,front*.849,width*.771,.051),(.0,.08,front,width*.303,.026)])
    elif shape=="hoof":
        body=np.array([
            (.0,.148,-back,.027,.042),(.0,.164,-back*.798,.073,.078),
            (.0,.182,-back*.426,.096,.089),(.0,.183,-.008,.091,.085),
            (.0,.169,front*.342,.099,.074),(.0,.151,front*.594,.08,.058),
            (.0,.134,front*.819,.067,.038),(.0,.139,front*.903,.044,.021)])
    elif shape in ("paw","rake"):
        body=np.array([
            (0.,.131,-back,.023,.042),(.0,.134,-back*.819,.084,.107),
            (.0,.143,-back*.454,.111,.124),(.0,.131,-.007,.128,.121),
            (.0,.119,front*.318,width*.936,.108),(.0,.109,front*.638,width,.09),
            (.0,.103,front*.877,width*.838,.073),(.0,.087,front,width*.504,.031)])

    if shape=='bird':
        # A low trapezoidal pad under the trochleae. The rear collar
        # accepts the tarsus and pitches forwards to the splayed digits.
        body = np.array([
            (.0,.093,-.114,.016,.029),(.0,.103,-.099,.059,.084),
            (.0,.11,-.068,.086,.096),(.0,.103,-.023,.103,.094),
            (.0,.091,.031,width*1.066,.078),(.0,.079,.082,width*1.064,.061),
            (.0,.067,.12,width*.881,.047),(.0,.064,.157,width*.41,.031)])
    if shape=='grip':
        # A narrow carpal sulcus widens over the metacarpals. Keep the
        # foremost edge just behind the bend so it cannot pierce a fist.
        width *= .914+.061*(count-3)
        body = np.asarray([
            (.0,.107,-.109,.036,.039),(.0,.111,-.083,.079,.071),
            (.0,.113,-.043,.093,.08),(.003,.106,.011,.118,.086),
            (-.002,.1,.063,width,.083),(-.009,.099,.114,width*1.071,.071),
            (-.013,.098,.15,width*.961,.059),(-.018,.088,.183,width*.573,.024)])

    def core(t):
        sample = spline(body,t)
        return sample[:3], sample[3], sample[4]

    # Map each dorsal ray into the surface of the wrist. Stagger the
    # relief laterally, keeping the heel and plantar face in the same
    # plane as the ankle. Each crest splits before the first knuckle.
    n=count-int(shape=="grip" or (shape=="bird" and count==4))
    def landmark(t,x,v):
        split=.327+.119*t+.034*sin(8.413*t)
        turn=t+.024*x+.018*sin(3.6*x+1.121)
        web=smooth(.204,.57,t)*(1.-smooth(.798,1.,t))
        fold=mound((turn-.327)*24.347)+.74*mound((turn-.451)*28.331)
        joint=mound((turn-.617+.056*x)*9.31)
        brow=mound((abs(x)-split)*9.277)
        rim=mound((abs(x)-.749-.09*sin(8.3*t))*11.4)
        deep=mound((abs(x)-.578-.038*sin(13.4*t))*12.7)
        w=.229+.709*smooth(.282,.918,t)
        ray=cos(pi*(x/max(.62,w)+1.)*(n-1)+.189*sin(16.383*turn))
        ray*=1.-smooth(w*.93,w*1.52,abs(x))
        ridge=(.5+.5*ray)**1.421
        top=max(.0,v)
        relief=((.139*ridge-.064)*web+.103*joint*brow-.043*deep)*top
        relief+=.039*rim*joint-.057*fold*abs(x)
        pigment=.991+.088*brow-.114*deep+.099*ray*web-.106*fold
        if shape in ("paw","rake","spring"):
            relief+=(.109*ridge-.052)*web*top
            relief+=.041*rim*joint+.093*fold*top
            pigment+=.114*ridge*web*top-.061*deep
        if shape=="hoof":
            cleft=mound((x-.073*sin(8.471*t))*10.19) if count==2 else .0
            relief+=.121*joint*abs(x)-.181*cleft*web*top
            pigment-=.159*cleft*web
        if shape=="grip":
            # Thenar and hypothenar prominences either side of the hollow.
            relief*=.791
            relief+=.127*mound((x-.672)*4.14)*mound((t-.516)*6.75)
        return 1.+relief,pigment

    def carpus(t,u):
        p,w,h=core(t)
        x,v=cos(tau*u),sin(tau*u)
        r,tone=landmark(t,x,v)
        p[0]+=w*power(x,.889)*(.703+.297*r)
        p[1]+=h*power(v,.921)*r
        p[1]=max(.013 if not sole.level else .003,p[1])
        c=mix(HIDE,RIDGE,.574*smooth(.099,.858,t)*smooth(-.121,.883,v))
        c=mix(c,CREASE,.303*smooth(.241,.91,-v))
        if shape=="bird":c=mix(c,SCUTE,.397*smooth(.321,.852,t))
        if shape=="web":c=mix(c,WEB,.393*smooth(.447,1.,t))
        return p,RIGHT*x+UP*v,c*tone,None,.021

    sole.grid(sole.lod(16,6,4),sole.lod(32,8,6),carpus)
    if sole.level or shape=='hoof':return
    # The plantar pad has a three-lobed outline and a compressed base.
    color = VELVET if shape in ('gecko','web') else SUEDE
    if shape=='grip':
        def skin(t,x,z):
            folds=exp(-((z-.566+.316*x)*11.75)**2)+exp(-((z-.183+.427*x)*12.)**2)
            return mix(SUEDE,RIDGE,.367)*(.941+.071*cos(26.9*x-6.71*z)-.287*folds)
        sole.pad((-.006,.044,.056),(.879*width,.037,.077),skin,sides=22,rows=8,groove=.105,shine=.033)
        sole.pad((.046,.048,-.014),(.066,.031,.064),skin,sides=14,rows=6,shine=.033)
    elif shape=='bird':
        sole.pad((.0,.022,.053),(.932*width,.032,.086),color,sides=22,rows=8,groove=.086)
        sole.pad((.0,.023,-.043),(.726*width,.031,.069),color*.873,sides=14,rows=6)
    else:
        sole.pad((.0,.032,front*.276),(.773*width,.041,.109),color,sides=22,rows=8,groove=.207)
        sole.pad((.0,.048,-back*.543),(.422*width,.048,.076),color*.81,sides=14,rows=6)
    if shape=='spring':
        for side in [-1.,1.]:
            sole.pad((.047*side,.112,-.067),(.026,.052,.136),RIDGE*.79,
                     (.023*side,.0,1.),8,6)


def webbing(sole,toes):
    for a,b in zip(toes[:-1],toes[1:]):
        def membrane(t,u):
            # The scalloped free edge ends inside the neighbouring toes.
            # A shallow camber carries light along the radial fibres.
            seed=4.147*a.index
            edge=sin(pi*u)
            depth=.852-.113*edge**1.432+.017*sin(5.83*u+seed)*edge
            s=.064+t*depth
            p=mix(a.profile(s)[0],b.profile(s)[0],u)
            # Raised beam under the outer rim and oblique bands of
            # elastic tissue joining the thick inner digit margins.
            branch=u+.079*sin(pi*t)*sin(seed+.39*u)
            bar=mound((branch-.31)*11.14)+.73*mound((branch-.672-.17*t)*17.57)
            secondary=mound((branch-.876+.167*t)*24.68)
            fibre=.5+.5*cos(tau*(4.417*branch+.24*t))
            hem=mound((t-.947)*15.77)
            p[1]+=(.0091*bar+.007*fibre+.0042*secondary-.012*sin(pi*t)+.006*hem)*edge*smooth(.01,.368,t)
            p[1]-=.008*t
            tone=mix(WEB,RIDGE,.689*(1.-t))
            tone=mix(tone,SCUTE,.098+.233*bar+.134*hem)
            tone=mix(tone,CREASE,.19*secondary+.161*(1.-edge))
            tone*=.819+.181*t+.081*cos(15.32*branch+6.08*t)+.207*bar+.046*fibre
            return p,UP,tone,None,.113
        sole.grid(sole.lod(9,4,2),sole.lod(12,4,3),membrane,wrap=False,caps=False)


def hooves(sole,wall,count):
    # A single unbroken wall, paired cleft, or a central weight-bearing
    # digit flanked by two smaller, set-back side digits.
    if count==1:
        forms = [(0.,.058,.161,.198,.0)]
    elif count==2:
        forms = [(k*.082,.063,.077,.189,k*.124) for k in (-1,1)]
    else:
        forms = [(k*.108,.035 if k else .091,.046 if k else .087,
                  .126 if k else .191,k*.179) for k in (-1,0,1)]
    for x,z,w,l,angle in forms:
        axis=np.array((sin(angle),.0,cos(angle)))
        right=np.cross(UP,axis)
        toe=np.array((x,.0,z))
        cleft=count==2
        outside=1. if x>=.0 else -1.
        large=count==1 or (count==3 and abs(x)<.01)
        pitch=.032 if large else .051
        phase=x*29.137+count*.917
        # A cupped sole turns into a narrow bevel, a load-bearing
        # quarter and a raked toe. The heel is open between the two
        # buttresses of the wall. Each return tucks under the coronet.
        profile=np.array([
            (.0,.023,.121),(.0,.018,.721),(.0,.005,.926),(.0,.016,.982),
            (-.002,.041,1.),(-.019,.094,.939),(-.041,.132,.854),
            (-.055,.153,.803),(-.073,.156,.607),(-.073,.136,.088)])
        def hoof_surface(cs,sn,crown):
            # The medial side of each cloven wall is flatter. The
            # outside follows the rounded toe into the cleft.
            inboard=max(.0,-cs*outside) if cleft else .0
            outward=max(.0,cs*outside) if cleft else .0
            width=power(cs,.71+.098*(1. if large else .0)-.244*inboard)
            width*=1.-(.226 if cleft else .193 if not large else .067)*max(.0,sn)**2
            width*=1.-.076*outward*max(.0,sn)-.061*inboard
            heel=mound(cs*3.47)*max(.0,-sn)
            length=power(sn,.842 if large else .895)+(.239-.166*crown)*heel
            return width,length

        def rim(t,u):
            shift,y,r=spline(profile,t)
            cs,sn=cos(tau*u),sin(tau*u)
            top=smooth(.021,.153,y)
            a,b=hoof_surface(cs,sn,top)
            d=t+.019*sin(2.*tau*u+phase)-.016*cs
            # Growth runs across the wall in uneven laminae. A chip
            # removes the polished bevel locally near the outside toe.
            scuff=mound((d-.263)*17.)
            chip=mound((cs-.538*outside)*11.73)*max(.0,sn)
            flaw=mound((cs+.388*outside-.061*top)*12.33)*max(.0,sn)
            ridge=.5+.5*cos(13.83*pi*d+.726*sin(11.72*u+phase))
            line=.5+.5*sin(6.*tau*u+.467*top+phase)
            undulate=.013*line+.017*ridge-.029*flaw-.087*chip*scuff
            radius=r*(.991+undulate)
            p=toe+right*(w*radius*a)+axis*l*(radius*b+shift/.19)
            p[1]=max(.002,y+pitch*sn*top+.0016*cos(9.413*u)*top+.013*chip*scuff)
            c=mix(KERATIN,HORN,.198+.117*line+.121*ridge)
            c=mix(c,CREASE,.741*smooth(.586,.776,t))
            c=mix(c,TIP,.343*scuff*(.38+.276*line+.34*chip))
            c=mix(SUEDE*.843,c,smooth(.047,.219,t))
            c*=.816+.174*line+.137*ridge+.064*cos(19.38*u+phase)-.171*flaw
            normal=right*cs+axis*sn+UP*(smooth(.586,.949,t)*1.91-1.53*(1.-smooth(.103,.361,t)))
            return p,normal,c,(.0,.0,.0),.128
        wall.grid(wall.lod(15,7,5),wall.lod(24 if count==1 else 18,9,6),rim)

        # The narrow coronary band grows under a tapered, grooved
        # pastern. Its skin turns under the horn at the lowest margin.
        # Keep the same polar ring order as the original crown pad.
        cuff=np.array([
            (-.069,.279,.129),(-.061,.267,.51),(-.061,.241,.641),
            (-.053,.206,.708),(-.048,.184,.779),(-.05,.161,.854),
            (-.048,.151,.801),(-.043,.125,.577),(-.031,.111,.151)])
        def coronet(t,u):
            cs,sn=cos(tau*u),sin(tau*u)
            shift,y,r=spline(cuff,t)
            a,b=hoof_surface(cs,sn,1.)
            band=mound((t-.613-.029*cs)*12.87)
            fold=mound((t-.467+.018*cs)*12.37)
            cord=mound((cs-.139*sin(t*7.184))*6.94)*max(.0,sn)
            radius=r*(.981+.043*band-.035*fold+.089*cord+.022*cos(6.*tau*u+phase+.7*t))
            z=l*(radius*b+shift/.19)
            p=toe+right*(w*radius*a)+axis*z
            p[0]-=x*.437*(1.-smooth(.069,.646,t))
            p[1]=y+pitch*sn*smooth(.084,.549,t)-.0087*fold
            c=mix(HIDE,RIDGE,.193+.46*cord+.28*band)
            c=mix(c,SCUTE,.121+.19*band)
            c=mix(c,CREASE,.452*fold+.411*smooth(.671,.964,t))
            c*=.896+.086*cos(17.294*u+phase)+.117*cord+.086*band
            n=right*cs+axis*sn+UP*cos(pi*t)
            return p,n,c,None,.036
        sole.grid(sole.lod(8,4,3),sole.lod(19,7,6),coronet)
        if not sole.level:
            # A soft V-shaped frog and two heel bulbs carry the rear
            # of the foot. The central sulcus deepens towards the heel.
            def frog(t,u):
                cs,sn=cos(tau*u),sin(tau*u)
                a=sin(pi*(.012+.976*t))
                r=power(a,.734)
                left=cs*r*(.571-.263*sn)
                center=mound(left*6.5)*max(.0,-sn)
                p=toe+right*w*left+axis*l*(.596*sn*r-.223)
                p[1]=max(.002,.021+.022*cos(pi*t)+.014*center)
                return p,cs*right+sn*axis+UP*cos(pi*t),SUEDE*(.943-.341*center),None,.018
            sole.grid(6,14,frog)
            for k in (-1,1):
                heel=toe-axis*(.769*l)+right*(k*.251*w)+UP*.094
                sole.pad(heel,(w*.531,.068,.337*l),mix(HIDE,SUEDE,.397),axis,11,6,shape=.889)


def digital_fascia(sole,toes):
    """Cords, folds and webbing appended after the saved fingertip indices."""
    for finger in toes:
        start=len(sole.motion)
        index=finger.index
        line=finger.direction
        # Pair of extensor cords emerging at the common wrist.
        for k in ([-1.,1.] if not sole.level else [1.]):
            if sole.level>1:continue
            def tendon(t):
                q=max(.0,min(1.,t))
                ray=.068+.551*q
                p,width,height=finger.profile(ray)
                across=finger.across(ray)
                span=width*(.336+.127*q)
                h=height*(.23+.046*q)
                p+=across*k*width*(.279+.119*q)
                p[1]+=(.629+.126*sin(pi*q))*height
                size=.163+.827*sin(pi*q)**.627
                return p,span*size,h*size
            def shade(t,x,y):
                edge=.317+.22*t+.146*y-.119*cos(19.22*t+2.71*index)
                return mix(HIDE,RIDGE,edge)*(.914+.108*sin(30.13*t+3.83*x))
            sole.sweep(tendon,shade,sole.lod(17,8,4),sole.lod(7,4,3),shape=.843,
                       shine=.034,lateral=lambda t:finger.across(.068+.551*t))
        # A dorsal fold on each knuckle, with the margin turning down
        # along the side of the joint. Keep relief on the distal skin.
        for j,at in enumerate([.291,.543,.786] if not sole.level else [.541]):
            if sole.level>1:continue
            count=(3 if j==1 else 2) if not sole.level else 1
            for k in range(count):
                def plate(t,a):
                    phase=2.787*(a-.5)
                    sn,cn=sin(phase),cos(phase)
                    pos=at+.04*(k-(count-1)*.5)+.056*(t-.5)+.022*cn
                    pos+=.0057*cos(5.47*sn+.983*k+1.097*j)+.0081*sn*sin(3.78*index+1.381*j)
                    p,width,height=finger.profile(pos)
                    across=finger.across(pos)
                    dome=.851+.171*sin(pi*t)**.863+.024*max(.0,cn)+.014*cos(6.79*sn+.317*index+1.17*k)
                    p+=dome*(width*power(sn,.924)*across+height*power(cn,.873)*UP)
                    pigment=mix(HIDE,SCUTE,.139+.061*j+.037*k)
                    pigment=mix(pigment,CREASE,.61*smooth(.671,.991,t))
                    return p,across*sn+UP*cn,pigment*(.824+.189*cn),None,.037
                sole.grid(sole.lod(4,3,2),sole.lod(11,6,3),plate,wrap=False,caps=False)
        # The narrow fold around the nail shields the dorsal germinal bed.
        if not sole.level:
            for side in (-1.,1.):
                def flange(t):
                    q=max(.0,min(1.,t))
                    p,width,h=finger.profile(.762+.221*q)
                    p+=np.cross(UP,line)*side*width*(.514+.149*q)
                    p[1]+=(.732-.231*q)*h
                    size=.129+.896*sin(pi*q)**.632
                    return p,width*.384*size,h*.336*size
                sole.sweep(flange,lambda t,x,y:mix(RIDGE,CREASE,t),8,6,
                           shape=.916,shine=.034,lateral=lambda t:finger.across(.762+.221*t))
        if finger.thumb:
            for i in range(start,len(sole.motion)):
                a,b,c,shine=sole.motion[i]
                sole.motion[i]=(a,-1.-b,c,shine)
    if sole.level>1:return
    # Every ray shares a short, tensioned interdigital web with its
    # neighbouring ray. It stays clear of the opposing thumb.
    for i,(a,b) in enumerate(zip(toes[:-2],toes[1:-1])):
        for flip in (-1.,1.):
            def bridge(t,u):
                v=.142+(.271-.047*sin(pi*u))*t
                p0,_,h0=a.profile(v)
                p1,_,h1=b.profile(v)
                p=mix(p0,p1,u)
                rise=(1.-.731*sin(pi*u))*(1.-t*.667)
                p[1]+=mix(h0,h1,u)*rise*flip
                pigment=mix(CREASE,RIDGE,.139+.407*abs(2.*u-1.)+.229*t)
                return p,flip*UP,pigment,None,.034
            sole.grid(sole.lod(5,3,2),sole.lod(9,4,3),bridge,wrap=False,caps=False)


def plantar_fascia(sole,toes):
    """Tendons, claw beds and branching creases under the ankle."""
    if sole.level>1:return
    for digit in toes:
        first=len(sole.motion)
        seed=3.17*digit.index
        for k in ([-1.,1.] if not sole.level else [1.]):
            def cord(t):
                q=max(.0,min(1.,t))
                u=.02+.534*q
                p,w,h=digit.profile(u)
                tangent=digit.profile(u+.003)[0]-digit.profile(u-.003)[0]
                side=unit(np.cross(UP,tangent))
                p+=side*k*w*(.233+.059*q)
                p[1]+=h*(.651+.084*sin(pi*q))
                p[2]-=.079*(1.-q)**3
                size=.094+.891*sin(pi*q)**.741
                return p,.517*w*size,.29*h*size
            def shade(t,x,y):
                depth=.389+.244*y-.157*sin(35.41*t+seed+1.71*x)
                return mix(HIDE,RIDGE,depth)*(.957+.061*sin(51.23*t+4.781*x))
            sole.sweep(cord,shade,sole.lod(16,5,4),sole.lod(7,4,3),shape=.762,shine=.024)
        if not sole.level:
            # Fold of skin where the claw emerges. The sides of this
            # flange are drawn down, making a hood over the quick.
            for lateral in (-1.,1.):
                def cuff(t):
                    q=max(.0,min(1.,t))
                    p,w,h=digit.profile(.711+.238*q)
                    p+=np.cross(UP,digit.direction)*lateral*w*(.591+.093*q)
                    p+=digit.direction*.011*q
                    p[1]+=(.613-.183*q)*h
                    size=.091+.977*sin(pi*q)**.614
                    return p,w*.357*size,h*.381*size
                sole.sweep(cuff,lambda t,x,y:mix(RIDGE,CREASE,t)*(.911+.186*y+.139*sin(23.*t+x)),11,7,
                           shape=.834,shine=.037,lateral=lambda t:digit.across(.711+.238*t))
        for j in range(first,len(sole.motion)):
            a,b,c,shine=sole.motion[j]
            sole.motion[j]=(-1.-digit.index,b,c,shine)


def produce(shape,count,level):
    code = f'{shape}{count}'
    sole,claws = Surface('sole_'+code,level),Surface('ungual_'+code,level)
    palm(sole,shape,count)
    if shape=='hoof':
        hooves(sole,claws,count)
    else:
        toes = [Digit(shape,count,i) for i in range(count)]
        for toe in toes:
            toe.build(sole,claws)
        if shape=='web':
            webbing(sole,toes)
        if shape=='grip':
            digital_fascia(sole,toes)
        if shape=='rake':
            plantar_fascia(sole,toes)
    return sole.write(),claws.write()


def uv_map(uv, faces):
    """Separate each patch, open its wrap and fan the caps without overlap."""
    coords = uv[faces]
    t, u = coords[:, :, 0], coords[:, :, 1]
    end = (t < 0.) | (t > 1.)
    high = np.where(end, 0., u).max(axis=1)
    low = np.where(end, 1., u).min(axis=1)
    wrap = (high - low > .5)[:, None]
    u = np.where(wrap & (u < .5), u+1., u)
    u = np.where(end, np.where(end, 0., u).sum(axis=1)[:, None] * .5, u)
    columns = int(ceil(sqrt(1 + uv[:, 2].max())))
    cell = coords[:, :, 2]
    a = (cell % columns + .096 + t * .808) / columns
    b = (cell // columns + .054 + u * .892) / columns
    return np.stack([a, b], axis=2).astype(np.float32)


def pigment_material(label, roughness):
    mat = bpy.data.materials.new(label)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Roughness'].default_value = roughness
    col = mat.node_tree.nodes.new('ShaderNodeVertexColor')
    col.layer_name = 'Verdigris'
    col.location = (-480, 320)
    mat.node_tree.links.new(col.outputs['Color'], shader.inputs['Base Color'])
    return mat


def editable(component, collection, location, material):
    key, p, faces, uv, dyes, motion = component
    mesh = bpy.data.meshes.new(key)
    pos = p[:, [0, 2, 1]]
    pos[:, 1] *= -1.
    mesh.from_pydata(pos.tolist(), [], faces.tolist())
    mesh.update()
    mesh.polygons.foreach_set('use_smooth', np.ones(len(faces), dtype=bool))
    layer = mesh.uv_layers.new(name='Surface')
    layer.data.foreach_set('uv', uv_map(uv, faces).ravel())
    for name, data in [('fixed', dyes[:, :3]), ('pigments', dyes[:, 3:]),
                       ('bindings', motion[:, :3]), ('surface', motion[:, 3])]:
        scalar = data.ndim == 1
        channel = mesh.attributes.new(name, 'FLOAT' if scalar else 'FLOAT_VECTOR', 'POINT')
        channel.data.foreach_set('value' if scalar else 'vector', data.astype(np.float32).ravel())
    coat = np.array([[.275, .513, .462], [.923, .725, .557], [.985, .397, .181]])
    rgb = np.clip(dyes[:, :3] + dyes[:, 3:] @ coat, 0., 1.)
    color = np.ones((len(pos), 4), dtype=np.float32)
    color[:, :3] = np.where(rgb <= .04045, rgb / 12.92, ((rgb+.055)/1.055)**2.4)
    swatch = mesh.color_attributes.new(name='Verdigris', type='FLOAT_COLOR', domain='POINT')
    swatch.data.foreach_set('color', color.ravel())
    mesh.materials.append(material)
    ob = bpy.data.objects.new(key, mesh)
    collection.objects.link(ob)
    ob.location = location
    ob.rotation_euler.z = .372
    ob['section'] = 'fauna'
    ob['export_key'] = key
    ob['surface'] = 'pads' if key.startswith('sole') else 'digits'


# Stored inside Paws.blend. Re-export without collapsing an author's
# explicit distance cages or applying the gallery transforms.
EXPORT = """import bpy, runpy
from pathlib import Path

root = Path(bpy.data.filepath).parent.parent
export = runpy.run_path(str(root/'Blender'/'export_assets.py'))['export_component']
out = root/'Godot'/'art'/'fauna'
out.mkdir(parents=True, exist_ok=True)
for ob in bpy.context.scene.objects:
    key = ob.get('export_key', '')
    if key.startswith(('sole_', 'ungual_')):
        export(ob, out)
"""


def prepare_gallery():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.name = 'Bloomwild • Hands and feet'
    studio = bpy.data.collections.new('Studio • labels and lighting')
    scene.collection.children.link(studio)
    subjects = []
    for level, label in enumerate(('Atelier', 'Field', 'Distance')):
        root = bpy.data.collections.new(f'{level+1}  {label}')
        scene.collection.children.link(root)
        root.hide_viewport = root.hide_render = level > 0
        variants = {}
        for shape, (title, _) in SHAPES.items():
            group = bpy.data.collections.new(f'{title} • {label}')
            root.children.link(group)
            variants[shape] = group
        subjects.append(variants)
    ink = bpy.data.materials.new('Ivory ink')
    ink.diffuse_color = (.814, .678, .452, 1.)
    materials = (pigment_material('Skin • Verdigris', .551), pigment_material('Horn', .391))
    return studio, subjects, materials, ink


def caption(studio, label, location, material):
    letters = bpy.data.curves.new(label, type='FONT')
    letters.body = label
    letters.size = .079
    letters.align_x = 'CENTER'
    letters.align_y = 'CENTER'
    letters.materials.append(material)
    ob = bpy.data.objects.new(label, letters)
    studio.objects.link(ob)
    ob.location = (location[0]+.061, location[1]-.619, .001)


def save_library(studio):
    from mathutils import Vector
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 42
    scene.cycles.use_denoising = False
    scene.render.resolution_x = 2048
    scene.render.resolution_y = 1440
    scene.render.resolution_percentage = 100
    scene.render.filepath = '//Paws.png'
    scene.world = bpy.data.worlds.new('Slate')
    scene.world.color = (.026, .043, .049)
    mat = bpy.data.materials.new('Gallery • graphite')
    mat.diffuse_color = (.013, .021, .023, 1.)
    mesh = bpy.data.meshes.new('Mount')
    mesh.from_pydata([(-8,-6,0), (8,-6,0), (8,6,0), (-8,6,0)], [], [(0,1,2,3)])
    mesh.materials.append(mat)
    surface = bpy.data.objects.new('Mount', mesh)
    studio.objects.link(surface)
    surface.hide_select = True
    aim = Vector((.056, -.139, .0))
    lens = bpy.data.cameras.new('Paws')
    lens.type = 'ORTHO'
    lens.ortho_scale = 6.481
    camera = bpy.data.objects.new(lens.name, lens)
    studio.objects.link(camera)
    camera.location = aim + Vector((0., -2.87, 6.46))
    rotation = (aim-camera.location).to_track_quat('-Z', 'Y')
    camera.rotation_euler = rotation.to_euler()
    scene.camera = camera
    for name, loc, energy, size, rgb in [
            ('Key', (-2.8, -3.42, 5.), 719., 3.16, (1., .801, .627)),
            ('Rim', (1.68, 4., 3.43), 537., 3.28, (.547, .776, 1.)),
            ('Fill', (3.24, -1., 4.2), 335., 4.93, (.714, .886, 1.))]:
        lamp = bpy.data.lights.new(name, 'AREA')
        lamp.energy, lamp.size, lamp.color = energy, size, rgb
        ob = bpy.data.objects.new(name, lamp)
        studio.objects.link(ob)
        ob.location = Vector(loc)
        ob.rotation_euler = (aim - ob.location).to_track_quat('-Z', 'Y').to_euler()
    for screen in bpy.data.screens:
        for area in screen.areas:
            for browser in area.spaces:
                if browser.type == 'FILE_BROWSER' and browser.params:
                    # Blender stores the whole fixed-length directory buffer.
                    limit = browser.params.bl_rna.properties['directory'].length_max
                    browser.params.directory = b' ' * (limit - 1)
                    browser.params.directory = b'//'
            if area.type != 'VIEW_3D':
                continue
            space = area.spaces.active
            space.region_3d.view_location = aim
            space.region_3d.view_rotation = rotation
            space.region_3d.view_distance = 6.02
            space.region_3d.view_perspective = 'ORTHO'
            space.shading.type = 'SOLID'
            space.shading.color_type = 'VERTEX'
            space.shading.background_type = 'WORLD'
            space.overlay.show_overlays = False
    readme = bpy.data.texts.new('About the feet')
    readme.write(__doc__ + '\n'
                 'Show one collection at a time. Atelier is high detail. Field and Distance\n'
                 'are independently sampled, so a thin web or rear claw survives a change\n'
                 'of detail level. Each surface has its own UV islands and a preview color.\n'
                 'Edit the sole and matching ungual layer in local coordinates. Preserve\n'
                 'the fixed, pigments, bindings and surface attributes for use in-game.\n'
                 'Sole bindings.z blends the carpus with the toe. On rakes and bird\n'
                 'feet, a negative X identifies the digit as -1 minus its index. Keep\n'
                 'the fourth bird digit behind the ankle as the hallux. For nails, X and\n'
                 'Z give local extension and Y travels from root to point. Hoof walls are\n'
                 'fixed. Thumb vertices store -1-Y in the second channel. The Creature\n'
                 'Builder applies the saved palette and finger curl.\n\n'
                 'Run the Export Paws text in a copy of the library in the Blender directory\n'
                 'to update native meshes from your hand edits. This replaces all 144 feet\n'
                 'and nails, including both sets of distance meshes. Save your work first.\n'
                 'The factory-startup command above recreates the original library.\n')
    bpy.data.texts.new('Export Paws.py').write(EXPORT)
    path = Path(__file__).resolve().with_name('Paws.blend')
    bpy.ops.wm.save_as_mainfile(filepath=str(path), compress=True)


def build():
    save = bpy is not None and '--save-paws' in sys.argv
    if save:
        if not bpy.app.background or '--factory-startup' not in sys.argv:
            raise RuntimeError('Build with --background --factory-startup')
        studio, subjects, materials, ink = prepare_gallery()
    OUT.mkdir(parents=True, exist_ok=True)
    for family, (shape, (title, counts)) in enumerate(SHAPES.items()):
        for variant, count in enumerate(counts):
            column = variant + 3 * (family % 2)
            x = (column - 2.5) * .933 + (.118 if column >= 3 else -.118)
            location = (x, (1.5 - family // 2) * 1.153, .0)
            if save:
                caption(studio, f'{title}   /   {count}', location, ink)
            sizes = []
            for level in range(3):
                items = produce(shape, count, level)
                sizes.append(sum(len(item[2]) for item in items))
                if save:
                    for item, material in zip(items, materials):
                        editable(item, subjects[level][shape], location, material)
            print(title, count, 'triangles', sizes)
    if save:
        save_library(studio)


if __name__ == '__main__':
    build()
