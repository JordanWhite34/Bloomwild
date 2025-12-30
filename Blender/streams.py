"""Model the headwaters of Starfall in Blender 4.3.2.
From Bloomwild run
blender -b --factory-startup --python-exit-code 1 --python Blender/streams.py

The runs are art directed in XZ. Each section is sampled on the triangles
of island.map. Where a stream leaps a shelf its height and speed follow a
ballistic arc between the two measured ends. The tangent flow coordinate
stores the travel time to make foam move faster over a lip.

Streams.blend is an editable copy of the rock beds and water surfaces with
the banks, spring sources and impact sites marked as collections. See the
notes in that scene for re-exporting mesh edits to Godot.
"""
from math import sin, cos, pi, tau, sqrt, atan2, exp, ceil
from pathlib import Path
from random import Random
import json
import struct
import sys

import numpy as np

try:
    import bpy
except ImportError:
    bpy = None

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import strata
PROJECT = HERE.parent / 'Godot'
STREAMS = PROJECT / 'art' / 'streams'
STREAMS.mkdir(exist_ok=True)
HEIGHT = np.fromfile(PROJECT / 'assets' / 'terrain' / 'island.map',
                     '<f4', 801 ** 2).astype(float).reshape((801, 801))
UP = np.array([0., 1., 0.])
# X, Z, half-width in metres. The lips are listed in plan metres downstream.
TRIBUTARIES = [
    ('rush', 'Rushbank brook', 'vale', [
        (-8.8, -2.15, .35), (-9.13, -3.7, .63), (-9.19, -4.76, .47),
        (-9.87, -6.11, .59), (-10.05, -7.46, .9)], [(3.15, .74)]),
    ('glen', 'Mossback falls', 'glen', [
        (20., -30., .66), (18.7, -29.88, 1.03), (17.5, -29.65, 1.37),
        (16.4, -29.37, 1.04), (15.14, -29.16, 1.18), (14., -28.87, 1.58),
        (12.35, -28.46, 1.33), (11.38, -28.22, 1.72)],
        [(2.85, 1.25), (4.88, 1.84), (7.02, .82)]),
    ('burn', 'The long burn', 'glen', [
        (38.04, 4., .53), (36.31, 4.86, .81), (34.25, 5.99, 1.21),
        (32.64, 7.14, 1.13), (31.44, 8.16, 1.34), (29.31, 9.61, .78),
        (27.69, 10.69, 1.13), (26.42, 11.84, 1.42), (25.35, 13.17, 1.11),
        (24.88, 14.45, .98), (24.81, 15.65, 1.15), (24.56, 17.46, .83),
        (24.14, 19.28, 1.18), (22.96, 21.19, 1.56)],
        [(1.04, .92), (4.05, 2.05), (6.82, .93), (9.94, .89), (11.75, 1.1), (21., 1.36)]),
    ('gorge', 'The hanging gardens', 'gorge', [
        (-73., -39., .63), (-74.7, -37.74, 1.12), (-76.27, -36.7, 1.64),
        (-77.98, -35.67, 1.38), (-79.47, -34.91, 1.29), (-80.5, -34.4, 1.49),
        (-81.97, -33.69, 1.72)], [(1.15, .98), (2.93, 1.15), (4.34, 2.67), (7.76, 1.17)]),
    ('highland', 'Windward steps', 'highland', [
        (-43., -87., .85), (-42.63, -85.11, 1.47), (-42.32, -83.24, 1.24),
        (-42., -81.09, 1.77), (-41.78, -79.16, 1.26), (-41.72, -77.18, .84),
        (-41.63, -75.12, .91), (-42., -73., 1.27), (-42.67, -71., .99),
        (-43.2, -69.08, 1.45)],
        [(.87, 1.63), (2.86, 2.54), (6.45, 2.06), (8.91, 1.09), (11.2, .83), (15.78, 1.31)]),
    ('divide', 'Glacial scar', 'highland', [
        (-76., -88., 1.23), (-76.38, -86.2, 1.86), (-76.77, -84.07, 1.57),
        (-76.97, -82.02, 1.81), (-77.34, -79.84, 2.14), (-77.77, -78.14, 1.87),
        (-78.35, -75.89, 2.26)],
        [(1.17, 1.52), (3.89, 2.05), (6.32, 1.64), (8.06, 2.32), (10.55, 1.07)]),
    ('basalt', 'The black cataract', 'basalt', [
        (102., -21., .68), (103.77, -20.05, 1.53), (105.54, -19.13, 1.19),
        (107.3, -18.17, 1.49), (109.13, -17.4, 1.78), (111.02, -16.78, 1.58),
        (113.07, -16.55, 1.61), (114.1, -16.44, 2.04)],
        [(.86, 1.63), (3.17, 1.49), (5.16, 2.37), (8., 1.78), (10.37, 1.54)]),
    ('fen', 'Three moss pools', 'fen', [
        (1., 87., .41), (.33, 88.59, .93), (-.53, 90.36, 1.06),
        (-1.48, 92.18, .91), (-2.72, 93.58, 1.31)], [(1.43, 1.18), (3.36, 1.08), (5.27, 1.08)]),
    ('scree', 'Reedwater', 'fen', [
        (16., 94., .68), (17.43, 93.63, .97), (18.9, 93.1, .82),
        (20.49, 92.66, 1.17), (22.13, 92.41, 1.44)],
        [(.76, .97), (2.71, 1.5), (4.8, .93)]),
]


def unit(v):
    return v / np.maximum(1e-9, np.linalg.norm(v, axis=-1, keepdims=True))


def length(v):
    return np.linalg.norm(v, axis=-1)


def ease(a, b, x):
    k = np.clip((x-a)/(b-a), 0., 1.)
    return k*k*(3.-2.*k)


def mix(a, b, t):
    return a + (b-a)*t


def land(xz):
    # Same diagonals as terrain.gd. The gameplay field is bilinear.
    x, z = np.moveaxis(xz, -1, 0)
    p = np.clip((x+200.)*2., 0., 799.999)
    q = np.clip((z+224.)*2., 0., 799.999)
    i = p.astype(int)
    j = q.astype(int)
    u = p-i
    v = q-j
    return (HEIGHT[j, i]*np.maximum(0., 1.-u-v)
            + HEIGHT[j+1, i+1]*np.maximum(0., u+v-1.)
            + HEIGHT[j, i+1]*np.minimum(u, 1.-v)
            + HEIGHT[j+1, i]*np.minimum(v, 1.-u))


def v3(p, y):
    a = np.asarray(p)
    return np.stack((a[..., 0], np.broadcast_to(y, a.shape[:-1]), a[..., 1]), -1)


def v2(v):
    return v[..., [0, 2]]


def cross2(v):
    return np.stack((-v[..., 1], v[..., 0]), -1)


def point_at(rows, t):
    # Per-metre Hermite interpolation keeps the radii independent of
    # the distance between the hand-chosen bends.
    ds = length(np.diff(rows[:, :2], axis=0))
    path = np.r_[0., np.cumsum(ds)]
    t = np.clip(np.asarray(t), 0., path[-1])
    i = np.minimum(np.maximum(np.searchsorted(path, t)-1, 0), len(ds)-1)
    a = (t-path[i])[..., None]/ds[i][..., None]
    m = np.gradient(rows, path, axis=0)
    return (mix(rows[i], rows[i+1], a*a*(3.-2.*a))
            + a*(1.-a)*ds[i][..., None]*(m[i]*(1.-a)-m[i+1]*a))


def normals(points, faces, mix_flat=0.):
    v, f = np.asarray(points), np.asarray(faces)
    p = v[f]
    face = np.cross(p[:, 1]-p[:, 0], p[:, 2]-p[:, 0])
    n = np.zeros_like(v)
    for k in range(3):
        np.add.at(n, f[:, k], face)
    return unit(n)


class Mesh:
    def __init__(self):
        self.blocks = []
        self.n = 0

    def add(self, points, faces, uv=None, aux=None, color=None, nrm=None):
        p = np.asarray(points).reshape((-1, 3))
        q = np.asarray(faces).reshape((-1, 3)).astype(int)
        n = normals(p, q) if nrm is None else nrm.reshape((-1, 3))
        t = np.zeros((len(p), 2)) if uv is None else np.broadcast_to(uv, (len(p), 2))
        b = np.zeros((len(p), 2)) if aux is None else np.broadcast_to(aux, (len(p), 2))
        c = np.ones((len(p), 4)) if color is None else np.broadcast_to(color, (len(p), 4))
        self.blocks.append((p, n, t, b, c, q+self.n))
        self.n += len(p)

    def arrays(self):
        return tuple(np.concatenate(fields) for fields in zip(*self.blocks))

    @staticmethod
    def write_arrays(f, data):
        p, n, t, b, c, tri = data
        assert np.min(tri) >= 0 and np.max(tri) < len(p)
        assert np.allclose(length(n), 1., atol=.001)
        assert all(np.isfinite(a).all() for a in data)
        f.write(struct.pack('<II', len(p), len(tri)*3))
        for col in [p, n, t, b, c]:
            f.write(col.astype('<f4').tobytes())
        # Godot treats clockwise winding as the front face.
        f.write(tri[:, ::-1].astype('<i4').tobytes())


def grid_faces(n, m):
    i = np.arange(n*m).reshape(n, m)[:-1, :-1].ravel()
    return np.concatenate((np.column_stack([i, i+1, i+m]),
                           np.column_stack([i+m, i+1, i+m+1])))


class Reach:
    def __init__(self, entry, index):
        self.tag, self.title, self.zone, knots, self.lips = entry
        self.index = index
        self.knots = np.asarray(knots)
        self.length = np.sum(length(np.diff(self.knots[:, :2], axis=0)))
        self.grid = np.linspace(0., self.length, ceil(self.length/.064)+1)
        self.seed = index*831+3126
        rng = self.rng = Random(self.seed)
        self.frame = []
        self.size = float(np.median(self.knots[:, 2]))
        self.spray = []
        self.stones = []
        self.shingle = Mesh()
        self.shelf = Mesh()
        self.water = Mesh()
        self.jets = Mesh()
        self.wisps = Mesh()
        self.wake = Mesh()
        self.foam = []
        pt = self.point(self.grid)
        p = pt[:, :2]
        self.tangent = unit(np.gradient(p, axis=0))
        self.bank = cross2(self.tangent)
        self.base = land(p)
        # Drain a pool through a notch instead of making the water run uphill.
        self.flow_y = np.maximum.accumulate(self.base[::-1])[::-1]
        self.slope = -np.gradient(self.flow_y, self.grid)
        self.impact = []
        self.walk = []
        for start, distance in self.lips:
            end = start+distance
            a, b = np.interp([start, end], self.grid, self.flow_y)
            assert a > b+.1, (self.tag, start, a, b)
            # In unimpeded flight the transit time is sqrt(2*drop/g).
            speed = distance*sqrt(9.81/(2*(a-b)))
            self.impact.append((start, end, a, b, speed, rng.uniform(-.38, .38)))
        print(self.tag, 'length %.2f drop %.2f maximum ponding %.3f' %
              (self.length, self.base[0]-self.base[-1], (self.flow_y-self.base).max()))

    def point(self, s):
        return point_at(self.knots, s)

    def sample(self, s):
        s = np.asarray(s)
        p = self.point(s)
        d = unit(self.point(s+.05)[..., :2]-self.point(s-.05)[..., :2])
        return p[..., :2], p[..., 2], d, cross2(d)

    def height(self, s):
        return np.interp(s, self.grid, self.flow_y)

    def width(self, s, r, w):
        phase = 1.91*self.index
        # Inlets cut in from opposite banks, with a quieter pool below
        # each cataract. Preserve a smooth interior cross-section.
        variation = (.043*np.sin(2.91*s+phase)+.056*np.cos(5.81*s+.7)
                     +.034*np.sin(11.21*s+phase)+.026*np.sin(17.52*s))
        bank = .072*np.sin(2.71*s+phase)-.028*np.sin(8.1*s)
        adjustment = (1.+variation*np.abs(r)+bank*r)
        return w*adjustment*(.318+.682*ease(.0, .71, s))

    def plane(self, s, r, w, terrain):
        y = self.height(s)
        grade = np.interp(s, self.grid, self.slope)
        slow = 1.-ease(.15, .75, grade)
        edge = np.abs(r)
        puddle = (.085+.074*slow)*np.minimum(1., w)
        # The centre stays level on a cross-slope. Edges reconnect to the
        # terrain and end below it, so no face hangs in the air.
        bank = ease(.22, .93, edge)
        smooth = mix(y, terrain, .816*bank)
        sheet = smooth+puddle-.135*ease(.733, 1., edge)
        sheet = np.maximum(sheet, terrain + (.068+.04*slow)*(1.-ease(.59, .97, edge)))
        fall = np.zeros_like(sheet)
        burst = np.zeros_like(sheet)
        velocity = np.clip(.593+1.31*np.sqrt(np.maximum(.0, grade)), .43, 2.43)
        lip = np.zeros_like(sheet)
        for a, b, top, toe, speed, skew in self.impact:
            l = b-a
            k = r*skew*l*.416
            t = (s-a-k)/l
            before = ease(-.461, .02, t)
            after = 1.-ease(.676, 1.06, t)
            air = before*after
            peek = top+np.interp(a+k, self.grid, self.flow_y)-self.height(a)
            base = toe+np.interp(b+k, self.grid, self.flow_y)-self.height(b)
            arc = mix(peek, base, np.maximum(.0, t)**2)+puddle+.055
            pushed = np.maximum(sheet, arc)
            sheet = mix(sheet, pushed, air)
            fall = np.maximum(fall, air)
            lip = np.maximum(lip, ease(-.544, -.15, t)*(1.-ease(-.09, .08, t)))
            burst = np.maximum(burst, ease(.47, .931, t)*(1.-ease(.998, 1.54, t)))
            jet = np.hypot(speed, 9.81*np.clip(t, .0, 1.)*l/speed)
            velocity = mix(velocity, jet, air)
        # Narrow the very edge into a lacy stream of droplets.
        cap = ease(.0, .291, s)
        bedded = ease(.89, 1., edge) * (1.-fall*.983)
        sheet = mix(terrain-.061, sheet, cap)
        sheet = mix(sheet, terrain-.06, bedded)
        spec = np.clip(np.maximum(grade*.432, .0)+burst*.727, .0, 1.)
        return sheet, fall, burst, spec, velocity, lip



    def stone(self, pos, scale, yaw, damp, lid=False, flake=False, moss=None, lean=None):
        # A tilted fault plane is inherited by the neighboring beds. Chipping
        # the corners, caps and two dominant fracture axes avoids sphere rocks.
        r = self.rng
        count = (r.randint(5, 7) if flake else r.randint(9, 12))
        span = max(scale[0], scale[2])
        worn = r.uniform(.1, .36) if not lid else r.uniform(.05, .21)
        chroma = r.random()
        dark = 1.-.25*r.random()
        hardness = r.random()
        moss = r.uniform(.11, .97) if moss is None else moss
        # An angular roughness sample surrounds each block. Preserve the
        # sequence of draws from the reach RNG: later spray and whitewater
        # placement must be independent of which resolution is used here.
        az = np.array([tau*(k+r.uniform(-.21, .21))/count for k in range(count)])
        fluted = .293 if flake else r.uniform(.391, .78)
        radii = np.array([r.uniform(.667, 1.064) if r.random()<.16 else
                          r.uniform(.974, 1.021) for _ in az])
        trim = np.array([r.uniform(-.181, .04) for _ in az])
        joint = r.uniform(-.22, .21)
        slope = r.uniform(-.218, .192)
        cap = r.uniform(-.173, .13)
        if lid:
            joint *= .29
            slope *= .42
            cap *= .37
        rows = 4 if flake else 6
        stress = np.array([[r.random() for _ in range(count*3+1)] for _ in range(rows)])
        # Reserve polygons for the few large shelves which break the water
        # line and enter the skyline. Most shingle needs just 32 triangles.
        if flake:
            dims = (2,1,2) if span<.119 else (2,2,2) if span<.184 else (3,2,2)
        else:
            scales = [.119,.184,.261,.331,.416,.541,.661,.844]
            detail = [(2,2,2),(3,2,2),(3,2,3),(3,3,3),(4,3,3),
                      (4,3,4),(4,4,4),(5,4,5),(6,5,6)]
            dims = detail[np.searchsorted(scales,span)]
        cage, triangle = strata.grid(*dims)
        seed = int(stress[0,0]*2147483646)
        kind = 'shingle' if flake else ('basalt' if self.tag=='basalt' and lid
                                      else 'slate' if lid else 'flint')
        # Erosion is strongest on the exposed ends of each tilted joint.
        p, brightness, stain = strata.weather(cage, .381 if lid else .681,
                                             seed, kind, .056+.412*worn, '')
        x, y, z = p.T.copy()
        theta = np.arctan2(z,x)
        bearing = np.interp(theta,az,radii,period=tau)
        chipped = np.interp(theta,az,trim,period=tau)
        q = np.minimum(rows-1, (np.clip(y*.5+.5,.0,1.)*rows).astype(int))
        j = np.floor((theta/tau+.5)*count).astype(int)%count
        s = np.column_stack([stress[q,j+count*axis]-.5 for axis in range(3)])
        # Shingle is rolled by the current. Leave jointed, chisel-like
        # faces on the larger shelves to hold the lip of a fall.
        polish = 1.-.32*(1.-fluted)*np.maximum(.0,np.hypot(x,z)-1.)
        width = polish*(.46+.54*bearing+np.maximum(.0,y)*chipped)
        p[:,0] = x*width+joint*y
        p[:,2] = z*width+cap*y
        p[:,1] += slope*x+cap*z
        p += s*(.064 if lid else .117)
        # Keep large dry blocks and the wet centre of each riffle at
        # their designed heights even when a corner has spalled away.
        p[:,1] *= (.904 if flake else 1.05)/max(.4,np.max(p[:,1]))
        p[:,1] += np.minimum(.0,p[:,1])*.121
        pts = p*scale
        heights = p[:,1]
        wet = np.clip(damp-np.maximum(heights,.0)*(.437 if not lid else .233)
                      +.137*(stain-.52),.0,1.)
        material = np.column_stack([wet,
                    np.clip(chroma*(.876+.116*brightness-.057*stress[q,-1]),.0,1.),
                    np.clip(moss*(.631+.81*stain),.0,1.),
                    np.full(len(p),hardness)])
        recess = np.clip((.31+.69*ease(-.81,.52,heights))*(.766+.29*brightness),.0,1.)
        cavity = np.column_stack([recess,np.clip(dark*(.637+.42*brightness),.0,1.)])
        uv = np.column_stack((theta/tau+.5,heights))
        a = cos(yaw)
        b = sin(yaw)
        pts = np.column_stack((pts[:, 0]*a-pts[:, 2]*b, pts[:, 1],
                               pts[:, 0]*b+pts[:, 2]*a))
        if lean is not None:
            pts[:, 1] += pts[:, 0]*lean[0]+pts[:, 2]*lean[1]
        pts += pos
        mesh = self.shingle if flake else self.shelf
        qr = np.asarray(triangle)
        # Weight the broad joint faces slightly, then temper the result
        # with the local angle for the smaller chips.
        n = normals(pts, qr)
        local = unit(np.cross(pts[qr[:, 1]]-pts[qr[:, 0]], pts[qr[:, 2]]-pts[qr[:, 0]]))
        angles = np.zeros_like(pts)
        for k in range(3):
            np.add.at(angles, qr[:, k], local)
        n = unit(n*.57+unit(angles)*.43)
        mesh.add(pts, qr, uv, cavity, material, n)

    def rock_run(self):
        r = self.rng
        near = self.tag == 'rush'
        black = self.tag == 'basalt'
        # Offset bedding planes continue behind the falling water, protecting
        # the silhouette even from a side view through the mist.
        for a, b, top, toe, speed, skew in self.impact:
            p, w, d, n = self.sample(a)
            drop = top-toe
            extent = self.width(a, .0, w)
            angle = atan2(n[1], n[0])
            yaw = angle-r.uniform(-.242, .213)
            # Layered ledges. A dark, eroded gap between two beds is
            # where the clear water gathers, then leaves the lip.
            for s in [-1, 1]:
                x = r.uniform(.09, .24)*w
                k = 0
                while x < w*1.31:
                    span = min(w*r.uniform(.17, .448), .616)
                    center = x+span*.66
                    r0 = min(1., center/w)*s
                    u = a+r0*skew*(b-a)*.411
                    locus = self.sample(u)[0]+n*center*s
                    h = land(locus)
                    half = (.216+.074*drop)*r.uniform(.871, 1.211)
                    rises = r.uniform(.094, .233) if abs(r0)>.68 else r.uniform(.01, .127)
                    grade = float(np.interp(u, self.grid, self.slope))
                    depth = r.uniform(.194, .297)+.055*drop
                    self.stone(v3(locus-d*depth*.46, h-half+rises),
                               [span, half, depth], yaw+r.uniform(-.21, .181),
                               .979, True, False, r.uniform(.034, .57), -d*grade*.064)
                    # Stepped fault below the lip. Do not make a solid
                    # tube, leave blue shadows under overhanging stone.
                    if drop > .83 and r.random()<.83:
                        self.stone(v3(locus+d*depth*.28, h-.475*drop),
                                   [span*r.uniform(.62, 1.47), .41*drop, depth*.673],
                                   yaw+r.uniform(-.084, .09), .971, True, False,
                                   r.uniform(.17, .61))
                    x += span*r.uniform(1.39, 1.99)
                    k += 1
                # Shoulder of the ledge breaks into jointed blocks.
                center = self.width(a, s, w)+r.uniform(.129, .357)
                wall = min(r.uniform(.291, .526)+drop*.156, .77)
                if near:
                    wall *= .643
                shelf = r.uniform(.39, .763)+drop*.083
                locus = p+n*s*center
                h = land(locus)
                for layer in range(1 if near else r.randint(2, 3)):
                    q = locus + d*(layer*.36*shelf+r.uniform(-.12, .16))
                    y = land(q)+.117
                    span = r.uniform(.47, .823)*wall+.126
                    top = y + wall*(.62 if black else .186)-layer*.088
                    self.stone(v3(q, top-wall*.226), [span, wall*r.uniform(.54, .861),
                               shelf*r.uniform(.67, 1.04)], yaw+.13*r.uniform(-1., 1.),
                               .72-layer*.117, True)
            # Aerated riffle and short bow waves sit at the impact, away
            # from the crisp overhang. The shader adds small moving bubbles.
            end, w, d, n = self.sample(min(b, self.length))
            self.spray.append((v3(end, self.height(b)+.07), d, float(w), drop, speed))
        # Spring head. Fill an undercut with angled blocks, then draw the
        # emerging water from between the two tallest stones.
        p, w, d, n = self.sample(.11)
        angle = atan2(n[1], n[0])
        size = self.size*(.6 if not black else .746)
        for j in range(8):
            k = j*2.397
            deep = np.array([r.uniform(.418, .911),r.uniform(.47, .914),r.uniform(.39, .972)])*size
            deep[1] = min(.567, deep[1]) if not black else deep[1]
            q = p+n*sin(k)*size*.92-d*(.47+cos(k)*.453)*size
            self.stone(v3(q, land(q)-deep[1]*.19), deep, angle+r.uniform(-.503, .273), .913, True)
        # Braids of washed shingle and a few exposed islands in the stream.
        for side in (-1., 1.):
            i = .0
            while i < self.length:
                p, w, d, n = self.sample(i)
                e = self.width(i, side, w)
                grade = float(np.interp(i, self.grid, self.slope))
                bars = .5+.5*sin(i*.937+side*1.424)*cos(i*.459+self.index*.937)
                size = (.075+.178*bars+r.random()**2*.262)*min(1., w*.811)
                direction = atan2(n[1], n[0])
                shoulder = e + .073 + r.uniform(.0,.41)*size
                q = p+n*shoulder*side
                angle = direction+r.uniform(-.764, .77)
                lean = -d*grade*.34
                scale = np.array([r.uniform(.742, 1.321),r.uniform(.74, 1.242),
                                  r.uniform(.82, 1.652)])*size
                self.stone(v3(q,land(q)-size*.138), scale, angle, r.uniform(.48,.917),
                           False, False, lean=lean)
                # Two smaller stones inherit their nearest fracture plane.
                for j in range(r.randint(1, 3)):
                    a = r.uniform(.532, 1.75)
                    at = q+n*side*size*a+d*r.uniform(-1.,1.)*size
                    h = size*r.uniform(.42,.72)
                    self.stone(v3(at,land(at)-h*.18),
                               [size*.63,h,size*.78], angle+r.uniform(-.3,.45),
                               r.uniform(.32,.723), False, True, lean=lean)
                if bars>.52 and r.random()<.44:
                    a = side*r.uniform(.27,.731)
                    position = p+n*a*w
                    height = r.uniform(.138,.271)*(.71+.29*w)
                    self.stone(v3(position,land(position)-height*.211),
                               [size*.714,height,size*.972], angle+.71, .963,
                               False, False, r.uniform(.04,.38), lean)
                    self.foam.append((i, a, .22+height))
                i += size*r.uniform(.824,1.816)+.046

    def water_run(self):
        m = 27
        r = np.linspace(-1., 1., m)[None, :]
        s = self.grid[:, None]
        p, w, d, n = self.sample(self.grid)
        width = self.width(s, r, w[:, None])
        pos = p[:, None, :]+n[:, None, :]*(r*width)[..., None]
        terrain = land(pos)
        y, fall, burst, spec, velocity, lip = self.plane(s, r, width, terrain)
        # Blend the outfall into standing water and let the ocean hide the
        # last cross-section entirely.
        contact = np.interp(.02,self.flow_y[::-1],self.grid[::-1])
        y = mix(y, np.minimum(y,-.21),ease(contact+.03,self.grid[-1],s))
        # Small edge curls and striations that run from lip to impact.
        vertical = (.017*np.sin(31.*r+np.sin(2.741*s+r*6.))
                    +.023*np.sin(18.4*r+3.81*s)+.007*np.cos(39.*r-1.9*s))
        y += fall*vertical*w[:, None]
        # The edge of a falling sheet tapers into strands. The ragged
        # silhouette is completed by the adjacent threads and droplets.
        y -= fall*.129*ease(.837,1.,np.abs(r))
        crest = np.zeros_like(y)
        jetter = np.zeros_like(y)
        for length_here, ratio, scale in self.foam:
            distance = s-length_here
            width_here = np.abs((r-ratio)*width)
            k = np.maximum(0., distance)
            wake_radius = k*.256+scale*.323
            strength = (ease(-.17,-.05,distance)*(1.-ease(.07,.983,distance))
                        *np.exp(-np.abs(width_here-wake_radius)*12.))
            jetter = np.maximum(jetter, strength)
            crest += .056*strength
        y += crest
        pts = v3(pos, y)
        # Positions along each streamline are parameterized by particle
        # transit time, including the extra distance of the waterfall.
        arc = length(np.diff(pts, axis=0))
        travel = np.cumsum(arc/np.maximum(.59, (velocity[1:]+velocity[:-1])*.5), axis=0)
        center = travel[:,m//2][:,None]
        travel = mix(center, travel, .07)
        travel = np.vstack((np.zeros_like(y[:1]), travel))
        centerline = pts[:, m//2]
        hue = np.full_like(y, self.rng.uniform(.271,.728))
        opaque = np.clip(.732*spec+.607*jetter, 0., 1.)
        underwater = y-terrain
        wet = 1.-ease(.341, 1., np.abs(r))
        foil = np.clip(underwater/.454, 0., 1.)
        ink = np.stack((fall, np.maximum(burst,jetter), opaque, foil),axis=-1)
        uv = np.stack((np.broadcast_to(r, y.shape), travel),axis=-1)
        aux = np.stack((r*width, np.broadcast_to(s, y.shape)),axis=-1)
        slope = np.gradient(pts,axis=0)
        across = np.gradient(pts,axis=1)
        nrm = unit(np.cross(across,slope))
        assert np.mean(nrm[...,1])> .1
        self.water.add(pts, grid_faces(*y.shape), uv.reshape(-1,2), aux.reshape(-1,2),
                       ink.reshape(-1,4), nrm)
        self.contact = (contact,self.sample(contact))
        # The gameplay channel needs only a decimated footprint.
        for j in list(range(0,len(p)-1,5))+[len(p)-1]:
            self.frame.append([*p[j], float(width[j,m//2])*.926,
                               float(self.slope[j]), float(centerline[j, 1])])
        self.motion = (pts,uv,aux,ink,nrm)



    def white_water(self):
        # Thin outer streams follow independent ballistic arcs, rather than
        # stretching the same texture over every edge of the channel.
        r = self.rng
        for a,b,top,toe,speed,skew in self.impact:
            l = b-a
            drop = top-toe
            if drop<.412:
                continue
            for side in [-1., 1.]:
                for j in range(int(6*min(self.size,1.43))):
                    ratio = side*(.962+r.uniform(-.349,.013))
                    u = a + ratio*skew*l*.416
                    pt, w, d, n = self.sample(u)
                    A = pt+n*ratio*self.width(u,ratio,w)
                    extra = r.uniform(-.273, .293)
                    v = b+ratio*skew*l*.416+extra*.34
                    q, ew, tail, ed = self.sample(v)
                    B = q+ed*ratio*(self.width(v,ratio,ew)+extra)
                    start = max(land(A), self.height(u))+.115+r.uniform(-.071,.096)
                    end = max(land(B),self.height(v), .0)+.036
                    delta = start-end
                    if delta<.3:
                        continue
                    count = ceil(length(B-A)*8+3)
                    t = np.linspace(-.062,1.077,count)
                    radius = r.uniform(.017,.054)
                    span = radius*(1.-.536*t)*(1.+.188*np.sin(23.*t+j))
                    mid = mix(A,B,t[:,None])
                    altitude = start-delta*np.maximum(.0,t)**2-r.uniform(.0,.29)*t*(1.-t)
                    pts = v3(mid,altitude)
                    across = v3(cross2(unit(B-A)), .046)
                    sheet = (pts[:,None,:]+across*span[:,None,None]*np.linspace(-1.,1.,3)[None,:,None])
                    sheet[:,1,1] += span*.612
                    aux = np.zeros((count,3,2))
                    aux[:,:,0] = np.linspace(-1.,1.,3)
                    aux[:,:,1] = t[:,None]
                    fade = ease(-.062,.081,t)*(1.-ease(.782,1.061,t))
                    color = np.column_stack([np.full(count,r.random()), fade, np.full(count,r.random()),
                                             np.ones(count)])
                    uv = np.zeros((count,3,2))
                    uv[:,:,0] = np.linspace(-1.,1.,3)
                    uv[:,:,1] = t[:,None]*sqrt(2*delta/9.81)
                    self.jets.add(sheet,grid_faces(count,3),uv.reshape(-1,2),
                        aux.reshape(-1,2),np.repeat(color,3,axis=0))
        # A low fan of aerated water spreads across the actual sea plane.
        contact,(p,w,d,n) = self.contact
        h = max(.1,min(1.35,float(np.interp(contact,self.grid,self.slope))))
        m,k = 26, 23
        span = 1.1+.426*w+.712*h
        x = np.linspace(-1.326,1.326,m)[None,:]
        y = np.linspace(-.417,span,k)[:,None]
        rad = w + .601*y
        at = p+n*(x*rad)[...,None]+d*y[...,None]
        point = v3(at,.021+.008*np.sin(7.*y+2.*x))
        uv = np.stack((x+0.*y,y/span+0.*x),axis=-1)
        aux = np.stack((x*rad,y+0.*x),axis=-1)
        ink = [w/3., min(1.,.274+h),r.random(),1.]
        self.wake.add(point,grid_faces(k,m),uv.reshape(-1,2),aux.reshape(-1,2),ink)
        self.spray.append((v3(p,.035),d,w,h*.942,1.843*h))
        for pos,tangent,radius,drop,speed in self.spray:
            side = cross2(tangent)
            strength = min(1., .43*drop+.213)
            radius = min(2.14,radius)
            for mist in (True,False):
                count = int((13. if mist else 82.)*radius*strength)
                for k in range(count):
                    t = r.uniform(-.913,.913)
                    offset = tangent*r.uniform(-.15,.242)+side*t*radius
                    spawn = pos+v3(offset,r.uniform(.01,.12))
                    spawn[1] = max(spawn[1], land(v2(spawn))+.05)
                    if mist:
                        size = r.uniform(.216,.714)*(.64+strength)
                        lifetime = r.uniform(.826,2.16)
                        up = r.uniform(.143,.547)*(.416+strength)
                        away = r.uniform(.071,.46)
                        spread = side*r.uniform(-.36,.353)
                    else:
                        size = r.uniform(.006,.018)*(.72+strength*.716)
                        up = r.uniform(.841,2.466)*(.536+strength)
                        lifetime = min(1.13,.273*up)
                        away = r.uniform(.256,1.327)*(.43+strength)
                        spread = side*r.uniform(-1.239,1.196)
                    drift = v3(tangent*away+spread,up)
                    points = np.array([spawn+np.array([dx*.001,dy*.001,0.])
                                       for dx,dy in [(-1,-1),(1,-1),(-1,1),(1,1)]])
                    uv = [[-1,-1],[1,-1],[-1,1],[1,1]]
                    color = [r.random(),strength,float(mist), min(1.,length(drift)*.18)]
                    self.wisps.add(points,[[0,1,2],[1,3,2]],uv,
                                   [size,lifetime],color,np.tile(unit(drift),(4,1)))


    def build(self):
        self.rock_run()
        self.water_run()
        self.white_water()

    def models(self):
        return [self.shelf,self.water,self.shingle,self.jets,self.wake,self.wisps]

    def save(self):
        models = self.models()
        with (STREAMS/(self.tag+'.dat')).open('wb') as f:
            f.write(b'RUN2')
            f.write(struct.pack('<I',len(models)))
            for mesh in models:
                if not mesh.n:
                    f.write(struct.pack('<II',0,0))
                    continue
                Mesh.write_arrays(f,mesh.arrays())


class Valley(Reach):
    """Longwater is a broad, gently graded valley, with rare gravel riffles.

    The sculpt supplies the water level independently of the streambed. Keep
    the cross-sections level, carving the ragged littoral in the bed instead.
    """
    def __init__(self, index):
        path = PROJECT/'art'/'highlands'/'longwater.json'
        points = np.asarray(json.loads(path.read_text(encoding='utf8')))
        assert np.all(np.diff(points[:, 3]) <= .0)
        # Continue the last run into the sea below the water mesh.
        nose = points[-1].copy()
        axis = unit(nose[:2]-points[-2, :2])
        ext = [nose+np.r_[axis*d, .23*d, -.034*d] for d in [.5, 1., 1.63]]
        knots = np.vstack([points, ext])
        super().__init__(('longwater','Longwater','valley',knots,[]),index)
        self.grid = np.linspace(.0,self.length,ceil(self.length/.092)+1)
        pt = self.point(self.grid)
        self.base = land(pt[:, :2])
        self.flow_y = pt[:, 3]
        self.tangent = unit(np.gradient(pt[:, :2],axis=0))
        self.bank = cross2(self.tangent)
        self.slope = -np.gradient(self.flow_y,self.grid)
        self.size = .73
        self.contact = (self.length-.846,self.sample(self.length-.846))

    def rock_run(self):
        """Set stone size, exposure and alignment from the eroded water line."""
        r = self.rng
        # A stepped spring head from two unbroken beds.
        p, w, d, n = self.sample(.0)
        for j in range(13):
            side = 1. if j%2 else -1.
            span = r.uniform(.18,.61)
            top = r.uniform(.09,.43)
            if j>8:
                span*=1.72
                top*=1.63
            along = (-.486 if j>8 else r.uniform(-.21,1.1))
            at = p + n*side*(.02+.13*j) + d*along
            self.stone(v3(at,land(at)-.21*top),[span,top,r.uniform(.29,.67)],
                       r.uniform(-.54,.23),.816,j>6,False)
        # Jointed outcrops on the eroding outer bends. A few groupings
        # continue into the stream where the clear flow splits.
        for u,side,size in [
            (2.23,-1,.462), (4.92,1,.21), (6.41,-1,.43), (9.381,-1,.567),
            (13.26,1,.37), (15.53,1,.32), (17.,-1,.346), (20.53,-1,.739),
            (22.04,-1,.438), (24.52,1,.36), (27.91,-1,.53), (28.48,1,.396),
            (31.72,-1,.472), (33.06,1,.69), (35.29,1,.463), (36.18,-1,.473),
            (39.4,-1,.627), (40.17,1,.393), (41.36,-1,.332), (45.12,-1,.524),
            (46.68,1,.491), (48.97,-1,.431), (49.76,-1,.33)]:
            p, w, d, n = self.sample(u)
            angle = atan2(d[1],d[0])+r.uniform(-.45,.483)
            center = p+n*side*(w+r.uniform(-.14,.459))
            for j in range(8):
                scale = size*(1. if j==0 else r.uniform(.194,.761))
                q = center + size*(d*sin(j*2.41)*1.42+n*cos(j*2.41)*.786)
                y = land(q)
                damp = .923-.444*ease(.03,.263,y-self.height(u))
                self.stone(v3(q,y-.116*scale),
                           [scale*r.uniform(.772,1.681),scale*r.uniform(.41,.895),
                            scale*r.uniform(.52,1.246)],angle+r.uniform(-.163,.174),
                           damp,j%4==0,False,r.uniform(.262,.973))
        # Three braided stone ribs. Split the larger riffles into boulders
        # of unequal size so the bow waves fork before meeting downstream.
        for u,ratio,span,lift in [
            (1.72,.38,.164,.042), (2.74,-.56,.219,.067), (6.27,.19,.217,.038),
            (12.95,-.44,.383,.103), (13.47,-.23,.239,.059), (14.18,.52,.29,.091),
            (17.74,.62,.217,.052), (22.82,-.538,.436,.155), (23.62,-.38,.323,.078),
            (24.31,.351,.434,.113), (25.18,.563,.237,.069), (26.14,.613,.351,.167),
            (29.71,-.63,.349,.091), (30.41,.32,.207,.022), (31.93,.61,.371,.122),
            (32.81,.51,.343,.123), (33.92,.47,.162,.039), (34.6,.213,.164,.037),
            (35.31,-.518,.378,.094), (35.12,-.713,.457,.203), (36.23,-.324,.239,.031),
            (37.14,-.189,.177,.04), (38.53,.635,.273,.029), (39.33,.382,.432,.106),
            (40.42,.214,.255,.034), (40.26,-.619,.353,.14), (41.72,-.531,.188,.062),
            (44.63,.726,.248,.086), (45.19,.689,.162,.031), (46.82,-.73,.211,.047),
            (48.97,-.314,.29,.067), (49.58,-.577,.424,.147), (50.43,-.163,.39,.119)]:
            p,w,d,n = self.sample(u)
            q = p+n*ratio*w
            angle = atan2(d[1],d[0])+r.uniform(-.89,.646)
            top = self.height(u)+lift
            base = land(q)
            ry = max(.061,.68*span,.623*(top-base))
            self.stone(v3(q,top-ry),[span*r.uniform(.79,1.23),ry,span*.866],
                       angle,1.13,False,False,r.uniform(.031,.293))
            self.foam.append((u,ratio*w,span*.763))
            for j in range(6):
                at = q+d*span*r.uniform(-1.94,1.45)+n*span*r.uniform(-1.64,1.592)
                a = span*r.uniform(.27,.751)
                self.stone(v3(at,land(at)),[a,.836*a,.619*a],
                           angle+.71,1.1,False,j>1,.19)
        # Inner bend bars and submerged shingle. Child stones inherit
        # the transport direction and fracture colour of the group.
        for side in [-1.,1.]:
            u = 1.31
            while u<self.length-.67:
                p,w,d,n = self.sample(u)
                grade = (.5+.5*cos(.767*u+2.631*side))
                inner = .5+.5*sin(.416*u-.613*side)
                band = .21+.66*inner+.486*grade
                at = p+side*n*(w-.32*inner+.16*grade+r.uniform(-.463,.524))
                yaw = atan2(d[1],d[0])+r.uniform(-.443,.213)
                for k in range(int(7*band)):
                    q = at+d*(r.uniform(-.89,.814)*band)+n*r.uniform(-.846,.714)
                    rad = .03+r.random()**3*.139*band
                    alt = land(q)
                    damp = .974-.684*ease(.01,.136,alt-self.height(u))
                    self.stone(v3(q,alt-.103*rad),
                               [rad*r.uniform(.916,1.41),rad*r.uniform(.396,.841),rad*.741],
                               yaw+r.uniform(-.61,.5),damp,False,True,r.uniform(.03,.48))
                u+=r.uniform(.34,.731)

    def water_run(self):
        m = 53
        r = np.linspace(-1.,1.,m)[None,:]
        s = self.grid[:,None]
        p,w,d,n = self.sample(self.grid)
        grade = self.slope[:,None]
        width = (w+.991)[:,None]
        lateral = width*r
        pos = p[:,None,:]+n[:,None,:]*lateral[...,None]
        terrain = land(pos)
        y = np.broadcast_to(self.flow_y[:,None],lateral.shape).copy()
        cap = ease(.0,.294,s)
        rim = 1.-ease(.918,.999,np.abs(r))
        y -= (1.-cap)*.118+(1.-rim)*.127
        # Shallow channels speed up in constrictions and behind rocks.
        riffle = (ease(.01,.067,grade)*.536+.038*ease(.4,2.,width))
        flow = (.311+.37*ease(4.2,2.45,width)+.27*riffle+.29*ease(.19,.467,y-terrain))
        strength = np.zeros_like(y)
        standing = np.zeros_like(y)
        curl = np.zeros_like(y)
        for u,delta,span in self.foam:
            affected = np.abs(self.grid-u)<3.31
            f = s[affected]-u
            across = lateral[affected]-delta
            offset = np.abs(across)
            wake = np.maximum(.0,f)
            # Front bow, narrowing downstream V and two separated trailing eddies.
            arc = np.hypot(across,f)+.29*f
            bow = np.exp(-np.square((arc-span-.071)/.087))*(1.-ease(.0,.286,f))
            feather = .022*np.sin(13.2*f+.691+u*.41)+.027*np.cos(4.11*f-u)
            size = .083+.084*ease(.0,1.617,wake)
            ripple = offset-(span+.159*wake+feather)
            train = (np.exp(-np.square(ripple/size))*ease(-.146,.024,f)
                     *(1.-ease(.0,1.36+3.02*span,wake)))
            crest = np.exp(-np.square((ripple-.178)/.081))*np.exp(-1.42*wake)
            crest *= ease(-.14,.116,f)
            strength[affected] = np.maximum(strength[affected],bow*.96+train*.913+crest*.315)
            curl[affected] += .166*train*np.sin(f*6.81+u)*np.sign(across)
            standing[affected] += .043*bow+.032*train+.019*crest
        splash = np.clip(.837*strength+riffle*.049,.0,1.)
        force = np.clip(.864*strength+riffle*.68,.0,1.)
        depth = np.clip((y-terrain)/.454,.0,1.)
        y += standing*depth
        y += (.0091*np.sin(4.1*s+2.31*lateral)+.0163*np.cos(10.2*s-3.62*lateral))*force
        pts = v3(pos,y)
        # Keep longitudinal speed smooth across changes in channel width.
        speed = np.maximum(.337,np.mean(flow[:,18:-18],axis=1))
        t = np.r_[0.,np.cumsum(np.diff(self.grid)/(.5*(speed[1:]+speed[:-1])))]
        duration = t[:,None]+curl+.093*np.sin(1.745*lateral+s*.316)
        ink = np.stack([np.zeros_like(y),splash,force,depth],axis=-1)
        uv = np.stack([np.broadcast_to(r,y.shape),duration],axis=-1)
        aux = np.stack([lateral+curl,np.broadcast_to(s,y.shape)],axis=-1)
        nrm = unit(np.cross(np.gradient(pts,axis=1),np.gradient(pts,axis=0)))
        self.water.add(pts,grid_faces(*y.shape),uv.reshape(-1,2),aux.reshape(-1,2),
                       ink.reshape(-1,4),nrm)
        self.motion=(pts,uv,aux,ink,nrm)
        for i in list(range(0,len(p)-1,3))+[len(p)-1]:
            self.frame.append([*p[i],float(w[i])-.071,float(self.slope[i]),
                               self.flow_y[i]])

    def build(self):
        self.rock_run()
        self.water_run()
        # The broad, shallow mouth needs no waterfall spray.
        print('Longwater %.1f m' % self.length,'stone',self.shelf.n,
              'gravel',self.shingle.n,'water',self.water.n)



def bank_atlas(runs, destination=None):
    """Calibrate chart etching against the same knots as navigation.

    Each tile is local to one reach and valid under arbitrary translation.
    The in-game chart keeps a live fallback for edited waterways.
    """
    path=destination or PROJECT/'art'/'highlands'/'reach_ink.dat'
    with path.open('wb') as out:
        out.write(b'INK1')
        out.write(struct.pack('<I',len(runs)))
        for row in runs:
            path=np.asarray(row['course'])
            radius=path[:,2]
            points=path[:,:2]
            border=1.43
            margin=6.61 if row['zone'] in ('valley','cataract') else 4.41
            start=points.min(axis=0)-margin
            size=points.max(axis=0)-start+margin
            width,height=np.ceil(size*4.).astype(int)
            y,x=np.mgrid[0:height,0:width]
            field=start+size*(np.stack([x,y],axis=2)+.5)/[width,height]
            body=np.zeros((height,width))
            for center,r in zip(points,radius):
                body=np.maximum(body,border+r-length(field-center))
            mouth=points[-1]
            axis=unit(mouth-points[-3])
            last=np.sum((field-mouth)*axis,axis=2)/max(.4,radius[-1])
            water=np.rint(body*42.).clip(.0,255.)
            lip=np.where(water>.0,np.rint(255.*ease(-.46,.96,last)),.0)
            ink=np.stack((water,lip),axis=2).astype('u1')
            key=row['id'].encode('ascii')
            out.write(struct.pack('<I',len(key)))
            out.write(key)
            out.write(struct.pack('<IIIff',width,height,len(points),*size))
            out.write(ink.tobytes())



def save_data(runs):
    field = []
    for reach in runs:
        reach.save()
        field.append(dict(id=reach.tag,title=reach.title,zone=reach.zone,
                          course=np.round(reach.frame,4).tolist()))
    bank_atlas(field)
    (STREAMS/'catchments.json').write_text(json.dumps(field,ensure_ascii=False,
                                      separators=(',',':')),encoding='utf8')


LAYER_NAMES=('Jointed shelves','Surface','Shingle','Filaments','Outflow','Spray')
NOTES = """Starfall   /   Streams and cataracts

The opening camera looks up The long burn. Select a collection in the Outliner
and press the numpad decimal key to frame another reach. The ten local
assemblies use the island's original metre coordinates, Z up in Blender.
The game applies world offsets when placing them. The dark patches of relief
are references to the island's half-metre triangles. They never export.

Each collection contains individual bedrock, gravel and water meshes.
Where water falls, extra spill threads, spray and an outflow fan finish the
silhouette. To edit a rock, hover it in Edit Mode and use L to select the
connected component. The small emitter quads under Spray are intentionally
hidden in the preview. In Godot they billboard, rise, and fall under gravity.

Point attributes
  * CrossTime holds the cross-channel coordinate and travel time in seconds.
  * DetailUV gives the water shader lateral distance and downstream chainage
    in metres. On stone it carries ambient occlusion and tonal variation.
  * Masks stores the aeration, bow wave, turbulence and depth on water.
    On stone it stores dampness, tone, moss and joint hardness.
  * Launch gives the launch direction of the particles.
  * Field coat is a temporary colour preview, not a runtime texture.

Scripting
Select one of the hydraulic meshes. Open 'Write selected reach.py' in the
Text Editor and run it to re-export only that selected watercourse. Use a
local copy of the original Bloomwild directory structure. Edits to the main
course or the height field need matching changes in Blender/streams.py and
Blender/glen.py. Run those scripts from a backup copy as regeneration
replaces the binary channel files and this .blend.

The runtime shaders sample the simulation wind, weather, submerged ground,
rainfall, foot positions, reflected landscape and sky. The static material
preview here is for checking shapes, surface composition and overlap.
"""
EXPORT_SCRIPT = """# Write one selected watercourse. This replaces its local game mesh.
from pathlib import Path
import struct
import bpy
import numpy as np


def read_vertex_attr(mesh, name, component, n):
    values = np.empty(len(mesh.vertices)*n, dtype='f')
    mesh.attributes[name].data.foreach_get(component, values)
    return values.reshape(-1,n)


def write_reach(target=None):
    active = bpy.context.active_object
    if not active or 'reach_id' not in active:
        raise RuntimeError('Select a stream component, then run this script.')
    tag = active['reach_id']
    parts = [obj for obj in bpy.context.scene.objects if obj.get('reach_id') == tag]
    path = (Path(bpy.path.abspath('//')).parent/'Godot'/'art'/'streams') if target is None else Path(target)
    out = path/(tag+'.dat')
    pieces = [b'RUN2',struct.pack('<I',6)]
    for k in range(6):
        objects = [obj for obj in parts if obj['layer_id']==k]
        if not objects:
            pieces.append(struct.pack('<II',0,0))
            continue
        if len(objects)!=1:
            raise ValueError('Keep one mesh per material in each watercourse.')
        ob=objects[0]
        if ob.mode!='OBJECT':
            raise RuntimeError('Enter Object Mode before exporting.')
        mesh=ob.data
        mesh.calc_loop_triangles()
        n=len(mesh.vertices)
        faces=np.empty(len(mesh.loop_triangles)*3,dtype='<i4')
        mesh.loop_triangles.foreach_get('vertices',faces)
        faces=faces.reshape(-1,3)[:,::-1]
        v=np.empty(n*3,dtype='f')
        mesh.vertices.foreach_get('co',v)
        transform=np.asarray(ob.matrix_world)
        axes=transform[:3,:3]
        v=v.reshape(n,3)@axes.T+transform[:3,3]
        if k==5:
            normal=read_vertex_attr(mesh,'Launch','vector',3)@axes.T
        else:
            normal=np.empty(n*3,dtype='f')
            mesh.vertices.foreach_get('normal',normal)
            normal=normal.reshape(n,3)@np.linalg.inv(axes)
        normal/=np.maximum(np.linalg.norm(normal,axis=1,keepdims=True),1.e-9)
        coords=v[:,(0,2,1)]*(1,1,-1)
        unit=normal[:,(0,2,1)]*(1,1,-1)
        values=[coords,unit,read_vertex_attr(mesh,'CrossTime','vector',2),
                read_vertex_attr(mesh,'DetailUV','vector',2),read_vertex_attr(mesh,'Masks','color',4)]
        if not all(np.isfinite(x).all() for x in values):
            raise ValueError('Invalid point data in '+ob.name)
        pieces.append(struct.pack('<II',n,faces.size))
        pieces.extend(x.astype('<f4').tobytes() for x in values)
        pieces.append(faces.astype('<i4').tobytes())
    body=b''.join(pieces)
    out.write_bytes(body)
    print('Exported',out.name,len(body),'bytes')


if __name__ == '__main__':
    write_reach()
"""


def blender_points(points):
    return (points[:,(0,2,1)]*np.array([1.,-1.,1.])).astype('f')


def surface_material(name, water=False, rock=False, opaque=False):
    mat=bpy.data.materials.new(name)
    mat.use_nodes=True
    graph=mat.node_tree
    bsdf=graph.nodes.get('Principled BSDF')
    ref=graph.nodes.new('ShaderNodeVertexColor')
    ref.layer_name='Field coat'
    ref.location=(-471,321)
    grain=graph.nodes.new('ShaderNodeTexNoise')
    grain.location=(-659,-31)
    grain.inputs['Scale'].default_value=19. if water else 11.6
    grain.inputs['Detail'].default_value=4.3 if rock else 2.3
    grain.inputs['Roughness'].default_value=.69
    xyz=graph.nodes.new('ShaderNodeTexCoord')
    xyz.location=(-883,-36)
    graph.links.new(xyz.outputs['Object'],grain.inputs['Vector'])
    bump=graph.nodes.new('ShaderNodeBump')
    bump.location=(-298,-41)
    bump.inputs['Strength'].default_value=.28 if water else .57
    bump.inputs['Distance'].default_value=.016 if water else .036
    graph.links.new(grain.outputs['Fac'],bump.inputs['Height'])
    graph.links.new(bump.outputs['Normal'],bsdf.inputs['Normal'])
    graph.links.new(ref.outputs['Color'],bsdf.inputs['Base Color'])
    if water:
        bsdf.inputs['Roughness'].default_value=.107
        bsdf.inputs['IOR'].default_value=1.333
        bsdf.inputs['Transmission Weight'].default_value=.071 if opaque else .496
        bsdf.inputs['Coat Weight'].default_value=.176
    elif rock:
        masks=graph.nodes.new('ShaderNodeVertexColor')
        masks.layer_name='Masks'
        masks.location=(-678,597)
        vec=graph.nodes.new('ShaderNodeSeparateColor')
        vec.location=(-484,586)
        graph.links.new(masks.outputs['Color'],vec.inputs['Color'])
        rough=graph.nodes.new('ShaderNodeMapRange')
        rough.location=(-309,611)
        rough.inputs['To Min'].default_value=.84
        rough.inputs['To Max'].default_value=.086
        graph.links.new(vec.outputs['Red'],rough.inputs['Value'])
        graph.links.new(rough.outputs['Result'],bsdf.inputs['Roughness'])
    return mat


def coat(points,normal,c,t,kind):
    if kind in (0,2):
        amount=c[:,0:1]
        tone=c[:,1:2]
        rock=(.074+.162*tone)*[.96,.941,.921]
        rock*=np.clip(.472+.57*t[:,0:1],.215,1.)*(1.-amount*.619)
        moss=(.49+.567*c[:,2:3])*[.136,.168,.048]
        k=ease(.04,.82,normal[:,1:2])*ease(.269,.863,c[:,2:3]-.364*amount)
        base=mix(rock,moss,k)
    elif kind==1:
        white=np.clip(c[:,0:1]*.631+.71*c[:,1:2]+.436*c[:,2:3],.0,1.)
        water=np.array([.038,.132,.146])+.067*ease(-.03,.96,normal[:,2:3])
        base=mix(water,np.array([.713,.82,.864]),white)
    else:
        base=np.tile([.716,.781,.831],(len(points),1))
    return np.c_[base,np.ones(len(points))]


def object_with_mesh(group,title,pts,tri,mat,preview):
    mesh=bpy.data.meshes.new(title)
    mesh.vertices.add(len(pts))
    mesh.vertices.foreach_set('co',blender_points(pts).ravel())
    mesh.loops.add(tri.size)
    mesh.loops.foreach_set('vertex_index',tri.astype(np.int32).ravel())
    mesh.polygons.add(len(tri))
    mesh.polygons.foreach_set('loop_start',np.arange(len(tri),dtype=np.int32)*3)
    mesh.polygons.foreach_set('use_smooth',np.full(len(tri),True,dtype=bool))
    mesh.update(calc_edges=True)
    obj=bpy.data.objects.new(title,mesh)
    group.objects.link(obj)
    mesh.materials.append(mat)
    palette=mesh.color_attributes.new('Field coat','BYTE_COLOR','POINT')
    palette.data.foreach_set('color',preview.astype('f').ravel())
    return obj


def export_view(group,reach,slot,material):
    model=reach.models()[slot]
    if not model.n:return None
    p,n,t,b,c,tri=model.arrays()
    obj=object_with_mesh(group,reach.title+'  /  '+LAYER_NAMES[slot],p,tri,material,
                         coat(p,n,c,b,slot))
    obj['reach_id']=reach.tag
    obj['layer_id']=slot
    mesh=obj.data
    for key,fields in [('CrossTime',t),('DetailUV',b)]:
        attr=mesh.attributes.new(key,'FLOAT2','POINT')
        attr.data.foreach_set('vector',fields.astype('f').ravel())
    masks=mesh.color_attributes.new('Masks','FLOAT_COLOR','POINT')
    masks.data.foreach_set('color',c.astype('f').ravel())
    mesh.color_attributes.active_color=mesh.color_attributes.get('Field coat')
    if slot==5:
        launch=mesh.attributes.new('Launch','FLOAT_VECTOR','POINT')
        launch.data.foreach_set('vector',blender_points(n).ravel())
        obj.hide_render=True
        obj.hide_viewport=True
    elif slot==1:
        mesh.normals_split_custom_set_from_vertices(blender_points(n))
    return obj


def terrain_guide(collection,reach,material):
    # Reference surface from the exact surrounding terrain triangles.
    p=reach.knots[:,:2]
    a=np.floor((p.min(axis=0)-reach.size-3.)*2.)*.5
    b=np.ceil((p.max(axis=0)+reach.size+3.)*2.)*.5
    z,x=np.mgrid[a[1]:b[1]+.1:.5,a[0]:b[0]+.1:.5]
    points=np.column_stack([x.ravel(),z.ravel()])
    points=v3(points,land(points))
    tri=grid_faces(*x.shape)[:,::-1]
    n=normals(points,tri)
    c=mix(np.array([.09,.069,.041]),np.array([.134,.123,.047]),ease(.74,.979,n[:,1:2]))
    c*=.92+.08*np.sin(points[:,0:1]*3.14+points[:,2:3]*1.833)
    obj=object_with_mesh(collection,reach.title+'  /  island guide',
                         points,tri,material,np.c_[c,np.ones(len(points))])
    obj.hide_select=True
    where=reach.sample(.04)[0]
    for name,pos in [('Spring',v3(where,reach.height(.04)))]+[
                     ('Impact %02d'%(i+1),q[0]) for i,q in enumerate(reach.spray)]:
        marker=bpy.data.objects.new(reach.title+'  /  '+name,None)
        collection.objects.link(marker)
        marker.empty_display_size=.23
        marker.empty_display_type='CIRCLE'
        marker.location=blender_points(pos[None])[0]
        marker.show_name=True
        marker.hide_render=True


def make_blend(runs):
    from mathutils import Vector
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    scene.name='Bloomwild   /   Headwaters'
    scene.render.engine='CYCLES'
    scene.cycles.samples=24
    scene.cycles.use_denoising=True
    scene.render.resolution_x=1584
    scene.render.resolution_y=891
    scene.render.resolution_percentage=100
    scene.world=bpy.data.worlds.new('Cloud ceiling')
    scene.world.use_nodes=True
    sky=scene.world.node_tree.nodes['Background']
    sky.inputs['Color'].default_value=(.373,.46,.591,1.)
    sky.inputs['Strength'].default_value=.711
    mats=[surface_material('Moss and basalt',rock=True),
          surface_material('Riffles',water=True),
          surface_material('Shingle',rock=True),
          surface_material('Falling water',water=True,opaque=True),
          surface_material('Sea foam',water=True,opaque=True),
          surface_material('Mist',water=True,opaque=True)]
    ground=surface_material('Bank relief')
    focus=None
    for index,reach in enumerate(runs):
        group=bpy.data.collections.new('%02d     %s'%(index+1,reach.title))
        scene.collection.children.link(group)
        for slot,material in enumerate(mats):
            component=export_view(group,reach,slot,material)
            if slot==1 and reach.tag=='burn':focus=component
        guide=bpy.data.collections.new(reach.title+'   /   Guides')
        group.children.link(guide)
        terrain_guide(guide,reach,ground)
    sun=bpy.data.lights.new('Pale sun','SUN')
    sun.energy=1.928
    sun.angle=.43
    sun.color=(1.,.871,.661)
    light=bpy.data.objects.new('Western ridge',sun)
    scene.collection.objects.link(light)
    light.rotation_euler=(.558,-.641,.28)
    camera=bpy.data.cameras.new('Study camera')
    camera.lens=38.7
    camera.clip_start=.041
    obj=bpy.data.objects.new('The long burn',camera)
    obj.location=Vector((21.94,-19.71,6.08))
    target=Vector((30.741,-9.36,5.842))
    obj.rotation_euler=(target-obj.location).to_track_quat('-Z','Y').to_euler()
    scene.collection.objects.link(obj)
    scene.camera=obj
    bpy.context.view_layer.objects.active=focus
    focus.select_set(True)
    instructions=bpy.data.texts.new('Read me')
    instructions.write(NOTES)
    bpy.data.texts.new('Write selected reach.py').write(EXPORT_SCRIPT)
    for screen in bpy.data.screens:
        for area in screen.areas:
            for browser in area.spaces:
                if browser.type=='FILE_BROWSER' and browser.params:
                    browser.params.directory=b' '*(browser.params.bl_rna.properties['directory'].length_max-1)
                    browser.params.directory=b'//'
            editor=area.spaces.active
            if area.type=='TEXT_EDITOR':editor.text=instructions
            if area.type!='VIEW_3D':continue
            editor.region_3d.view_distance=14.8
            editor.region_3d.view_location=target
            editor.region_3d.view_rotation=obj.rotation_euler.to_quaternion()
            editor.region_3d.view_perspective='PERSP'
            editor.shading.type='SOLID'
            editor.shading.color_type='VERTEX'
            editor.shading.show_cavity=True
            editor.shading.cavity_type='BOTH'
            editor.shading.curvature_ridge_factor=.471
            editor.overlay.show_overlays=False
            editor.clip_start=.013
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(HERE/'Streams.blend'),compress=True)



def main():
    if bpy is not None and (not bpy.app.background or '--factory-startup' not in sys.argv):
        raise RuntimeError('Start Blender in background mode with --factory-startup')
    runs = []
    for i,entry in enumerate(TRIBUTARIES):
        reach = Reach(entry,i)
        reach.build()
        runs.append(reach)
    valley=Valley(len(runs))
    valley.build()
    runs.append(valley)
    save_data(runs)
    if bpy is not None:make_blend(runs)
    print('Tributaries saved',len(runs))


if __name__=='__main__':
    main()

