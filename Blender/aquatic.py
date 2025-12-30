"""Build the Opalfin and Veilray for Bloomwild's coastal waters.

From the Bloomwild folder, rebuild the editable library and runtime assets:

    blender --background --factory-startup --python-exit-code 1 --python Blender/aquatic.py -- --save-aquatic

Or use Python with NumPy to rebuild the Godot assets alone:

    python3 Blender/aquatic.py

The Blender library contains both detail levels, packed preview materials
and a four-second loop of the swimming motion. Unhide the distant collection
to edit the simplified UV meshes. The procedural runtime skin, steering and
stroke rate are driven by the Godot shader and simulation.

Geometry is authored in the game's coordinate system (+Z toward the nose,
+Y up). Each BIO3 file carries two UV sets. The first follows the skin or
the rays of a fin. The second encodes tissue and distance from its hinge.
world/shoals.gd binds the data to shaders/shoal.gdshader.
"""
from pathlib import Path
import json
from math import cos, pi, sin, tau
import struct
import sys

import numpy as np

try:
    import bpy
except ModuleNotFoundError:
    bpy = None

ROOT = Path(__file__).resolve().parent.parent / 'Godot'
OUT = ROOT / 'art' / 'shoals'
# The same tissue numbers are used in the Godot shader.
SKIN, SAIL, CAUDAL, PECTORAL, GILL, VENT, SOCKET, IRIS, PUPIL, PEARL, BARBEL, LIP, TAIL, BROW = range(14)
MATERIALS = (
    ('Mantle', (0.054, 0.279, 0.32)), ('Sail', (0.846, 0.351, 0.071)),
    ('Caudal fin', (0.98, 0.516, 0.126)), ('Pectoral fin', (0.211, 0.636, 0.554)),
    ('Operculum', (0.139, 0.548, 0.515)), ('Gills', (0.015, 0.04, 0.046)),
    ('Orbital rim', (0.02, 0.083, 0.094)), ('Iris', (0.98, 0.63, 0.089)),
    ('Pupil', (0.005, 0.009, 0.01)), ('Photophore', (0.64, 1.0, 0.898)),
    ('Filament', (0.937, 0.618, 0.19)), ('Lip', (0.882, 0.593, 0.322)),
    ('Tail', (0.048, 0.318, 0.304)), ('Brow', (0.021, 0.115, 0.171)))


def unit(x):
    return x / max(1e-9, np.linalg.norm(x))


def profile(rows, u):
    """Shape-preserving cubic interpolation across non-uniform stations."""
    key = min(max(u, 0.), 1.)
    j = 0
    while j + 2 < len(rows) and rows[j + 1][0] < key:
        j += 1
    a, b = rows[max(j - 1, 0)], rows[j]
    c, d = rows[j + 1], rows[min(j + 2, len(rows) - 1)]
    t = (key - b[0]) / (c[0] - b[0])
    result = []
    for i in range(1, len(rows[0])):
        m0 = (c[i] - a[i]) * (c[0] - b[0]) / (c[0] - a[0])
        m1 = (d[i] - b[i]) * (c[0] - b[0]) / (d[0] - b[0])
        if (b[i] - a[i]) * (c[i] - b[i]) <= 0. and a is not b:
            m0 = 0.
        if (d[i] - c[i]) * (c[i] - b[i]) <= 0. and c is not d:
            m1 = 0.
        result.append(b[i] + t * (m0 + t * (3. * (c[i] - b[i]) - 2. * m0 - m1
                                             + t * (2. * (b[i] - c[i]) + m0 + m1))))
    return result


def bezier(points, t):
    a, b, c, d = points
    s = 1. - t
    return a * s ** 3 + 3. * b * s * s * t + 3. * c * t * t * s + d * t ** 3


class Skin:
    def __init__(self, name, distant):
        self.name = name
        self.far = distant
        self.points = []
        self.triangles = []
        self.channels = []
        self.outside = []
        self.seams = []

    def grid(self, u_count, v_count, tissue, sample, wrap=False):
        """A seam can have two UVs while sharing its lighting normal."""
        start = len(self.points)
        for i in range(u_count + 1):
            u = i / u_count
            for j in range(v_count + 1):
                v = j / v_count
                point, hint, uv, hinge = sample(u, v)
                self.points.append(point)
                self.outside.append(hint)
                self.channels.append((*uv, tissue, hinge))
                if i and j:
                    b = len(self.points) - 1
                    a = b - v_count - 1
                    self.triangles.extend(((a - 1, b - 1, b), (a - 1, b, a)))
            if wrap:
                self.seams.append((start + i * (v_count + 1), len(self.points) - 1))

    def sphere(self, center, radii, tissue, axis=(0., 1., 0.), detail=10):
        c = np.array(center)
        x = unit(np.cross(axis, (0., 0., 1.)))
        a = unit(np.array(axis))
        y = unit(np.cross(a, x))
        axes = np.array([x, y, a]).T
        rx, ry, rz = radii

        def ball(u, v):
            t, angle = pi * (.001 + .998 * u), v * tau
            nx, ny, nz = sin(t) * cos(angle), sin(t) * sin(angle), cos(t)
            delta = axes @ np.array((rx * nx, ry * ny, rz * nz))
            normal = axes @ np.array((nx / rx, ny / ry, nz / rz))
            return c + delta, normal, (.5 + .5 * nx, .5 + .5 * ny), nz

        self.grid(max(3, detail // 2), detail, tissue, ball, True)

    def ribbon(self, curve, width, normal, tissue, detail=12, bend=0.):
        # The shoulders are embedded in the parent surface. A softly rounded
        # cross-section catches a narrow glint even when seen edge-on.
        def sample(u, v):
            p = np.array(curve(u))
            d = np.subtract(curve(min(1., u + .001)), curve(max(0., u - .001)))
            n = np.array(normal)
            edge = unit(np.cross(d, n))
            a = 2. * v - 1.
            radius = width(u) if callable(width) else width
            return p + radius * (a * edge + n * bend * (1. - a * a)), n, (u, v), u

        self.grid(detail, 2 if bend else 1, tissue, sample)

    def tube(self, curve, radii, tissue, length=16, sides=7):
        def sample(u, v):
            p = np.array(curve(u))
            d = unit(np.subtract(curve(min(1., u + .001)), curve(max(0., u - .001))))
            right = unit(np.cross(d, (0., 1., 0.)))
            up = unit(np.cross(right, d))
            x, y = radii(u)
            radial = right * (cos(tau * v) * x) + up * (sin(tau * v) * y)
            return p + radial, radial, (u, v), u

        self.grid(length, sides, tissue, sample, True)

    def fin(self, root, leading, trailing, tissue, normal, camber, detail=(8, 6)):
        leading = np.array(leading)
        trailing = np.array(trailing)
        base = np.array(root)
        n = np.array(normal)

        def membrane(u, v):
            # v runs out along a ray, u from the leading spine to the veil.
            # The thin trailing membrane curves inward between the spines.
            t = v - .104 * v * v * sin(pi * u) * (1.57 + .221 * sin(11. * pi * u))
            front = bezier(leading, t)
            back = bezier(trailing, t)
            p = front * (1. - u) + back * u
            p += (bezier(base, u) - (1. - u) * leading[0] - u * trailing[0]) * (1. - v)
            p += n * camber * (sin(pi * u) * (.51 + .49 * v)
                               + .119 * sin(7 * pi * u) * v)
            return p, n, (u, v), v

        self.grid(*detail, tissue, membrane)

    def eye(self, p, normal, size):
        a = unit(np.array(normal))
        p = np.array(p)
        self.sphere(p - .26 * size * a, size * np.array((1.38, 1.36, .984)),
                    SOCKET, a, 6 if self.far else 14)
        self.sphere(p + .34 * size * a, size * np.array((1., 1., .681)),
                    IRIS, a, 6 if self.far else 16)
        self.sphere(p + .82 * size * a, size * np.array((.62, .548, .295)),
                    PUPIL, a, 5 if self.far else 12)
        if not self.far:
            glint = p + size * (a * 1.061 + unit(np.cross(a, (0., 0., 1.))) * .204
                               + np.array((0., 0., .172)))
            self.sphere(glint, np.full(3, size * .117), PEARL, a, 6)

    def finish(self):
        p = np.asarray(self.points, dtype=np.float64)
        f = np.asarray(self.triangles)
        hints = np.asarray(self.outside)
        f_normal = np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]])
        reverse = (f_normal * hints[f].sum(axis=1)).sum(axis=1) < 0.
        f[reverse] = f[reverse][:, [0, 2, 1]]
        f_normal[reverse] *= -1.
        n = np.zeros_like(p)
        for j in range(3):
            np.add.at(n, f[:, j], f_normal)
        for a, b in self.seams:
            n[a] = n[b] = n[a] + n[b]
        n /= np.maximum(1e-12, np.linalg.norm(n, axis=1, keepdims=True))
        data = np.asarray(self.channels)
        colors = np.asarray([MATERIALS[int(k)][1] for k in data[:, 2]])
        assert np.isfinite(p).all() and np.isfinite(data).all() and np.isfinite(n).all()
        assert np.min(np.linalg.norm(n, axis=1)) > .99, self.name
        assert np.min(np.linalg.norm(f_normal, axis=1)) > 1e-12, self.name
        path = OUT / (self.name + ('_far' if self.far else '') + '.bio')
        with path.open('wb') as out:
            out.write(struct.pack('<4sII', b'BIO3', len(p), f.size))
            for array in [p, n, colors, np.zeros_like(p), data]:
                out.write(array.astype('<f4').tobytes())
            out.write(f[:, [0, 2, 1]].astype('<i4').tobytes())
        print(f'{path.name}: {len(p)} vertices, {len(f)} faces')
        return p, f, data, n

    def editable(self, collection, surface, materials, location):
        p, f, data, normals = surface
        name = self.name.capitalize() + (' • distant' if self.far else '')
        mesh = bpy.data.meshes.new(name + ' • skin')
        mesh.from_pydata(p[:, [0, 2, 1]] * (1., -1., 1.), [], f)
        mesh.update()
        for mat in materials:
            mesh.materials.append(mat)
        for face in mesh.polygons:
            face.use_smooth = True
            face.material_index = int(data[face.vertices[0], 2])
        for j, label in enumerate(['Skin and fin UV', 'Tissue and hinge']):
            tex = mesh.uv_layers.new(name=label)
            for loop in mesh.loops:
                tex.data[loop.index].uv = data[loop.vertex_index, j * 2:j * 2 + 2]
        mesh.uv_layers.active_index = 0
        mesh.uv_layers[0].active_render = True
        ob = bpy.data.objects.new(name, mesh)
        collection.objects.link(ob)
        ob.location = location
        ob['shader'] = 'res://shaders/shoal.gdshader'
        ob['positive_axis'] = 'Swims toward Blender -Y'
        ob['species'] = self.name.capitalize()
        ob['runtime_asset'] = f'res://art/shoals/{self.name}{"_far" if self.far else ""}.bio'
        ob.rotation_euler = (.0, .347, 1.262) if self.name == 'opalfin' else (.074, -.058, -.56)
        if not self.far:
            animate(ob, self.name, p, data, normals)


# Stations progress from the soft lip to the base of the forked tail.
# Longitudinal position, half breadth, half height, elevation.
DACE = [
    (0., .399, .002, .003, -.021), (.035, .387, .029, .025, -.016),
    (.083, .358, .053, .059, -.001), (.17, .291, .081, .091, .012),
    (.29, .198, .094, .118, .018), (.39, .127, .09, .126, .021),
    (.53, .027, .076, .111, .022), (.69, -.099, .054, .078, .019),
    (.81, -.188, .036, .048, .015), (.937, -.284, .019, .026, .012),
    (1., -.33, .009, .024, .012)]


def dace(u, a):
    z, x, h, y = profile(DACE, u)
    cheek = 1. + .075 * sin(pi * u) * cos(2. * a)
    return np.array((x * sin(a) * cheek, y + h * cos(a), z))


def opalfin(mesh):
    far = mesh.far

    def body(u, v):
        a = tau * v
        p = dace(u, a)
        return p, (sin(a), cos(a), 0.), (u, v), 0.

    mesh.grid(11 if far else 32, 7 if far else 18, SKIN, body, True)

    # The deep leading sail is offset by a smaller trailing keel.
    fin_size = (4, 3) if far else (14, 6)
    mesh.fin([(0., .091, .201), (0., .1, .081),
              (0., .061, -.109), (0., .029, -.227)],
             [(0., .091, .201), (0., .153, .167),
              (0., .25, .088), (0., .231, -.024)],
             [(0., .029, -.227), (0., .055, -.239),
              (0., .085, -.204), (0., .081, -.278)],
             SAIL, (1., 0., 0.), .009, fin_size)
    mesh.fin([(0., -.047, .022), (0., -.052, -.074),
              (0., -.027, -.145), (0., -.014, -.236)],
             [(0., -.047, .022), (0., -.091, -.005),
              (0., -.128, -.038), (0., -.139, -.106)],
             [(0., -.014, -.236), (0., -.024, -.256),
              (0., -.038, -.225), (0., -.043, -.283)],
             SAIL, (1., 0., 0.), -.007, fin_size)

    def fork(u, v):
        # One continuous crescent with a stiff upper lobe and a softer,
        # shorter lower one. The fan struts emanate from the peduncle.
        a = 2. * u - 1.
        q = abs(a)
        leading = -.272 - (.315 if a > 0 else .271) * q ** 1.24
        trailing = -.398 - (.208 if a > 0 else .164) * q ** 1.97
        trailing += .0035 * sin(pi * 18 * u)
        y = .011 + a * (.176 if a > 0 else .148) * (1. - .032 * v)
        z = leading + (trailing - leading) * v
        x = .007 * sin(pi * v) * q + .002 * sin(14. * pi * u)
        radial = .5 + .5 * a * (1. + .27 * (1. - v) * (1. - q))
        return (x, y, z), (1., 0., 0.), (radial, v), max(v, q)

    mesh.grid(10 if far else 28, 2 if far else 7, CAUDAL, fork)
    for s in (1., -1.):
        # Motile paired fins attach behind, just below the gill cover.
        mesh.fin([(.067 * s, -.007, .196), (.079 * s, -.013, .165),
                  (.081 * s, -.044, .148), (.076 * s, -.052, .098)],
                 [(.067 * s, -.007, .196), (.156 * s, .012, .157),
                  (.226 * s, .067, .091), (.238 * s, .048, -.117)],
                 [(.076 * s, -.052, .098), (.108 * s, -.094, .042),
                  (.143 * s, -.091, -.013), (.16 * s, -.06, -.081)],
                 PECTORAL, (s * .42, .76, .325), .012, (3, 2) if far else (12, 7))
        if not far:
            mesh.fin([(.038 * s, -.057, .079), (.039 * s, -.065, .046),
                      (.042 * s, -.051, -.016), (.039 * s, -.052, -.06)],
                     [(.038 * s, -.057, .079), (.071 * s, -.108, .051),
                      (.116 * s, -.148, -.006), (.138 * s, -.139, -.187)],
                     [(.039 * s, -.052, -.06), (.054 * s, -.083, -.093),
                      (.076 * s, -.104, -.094), (.085 * s, -.124, -.133)],
                     PECTORAL, (s, .52, .144), .008, (9, 5))

        mesh.eye((s * .061, .042, .313), (s * .79, .47, .38), .027)
        if not far:
            mesh.sphere((.032 * s, .023, .365), (.0051, .008, .0047),
                        VENT, (s * .64, .76, .21), 7)
            for j in range(3):
                def arch(u, v):
                    angle = (.674 + 1.94 * u) * s
                    arc = sin(pi * u)
                    t = .211 + .037 * j + .061 * arc + .036 * (v - .5) * (.062 + .938 * arc ** .74)
                    n = np.array((sin(angle), cos(angle), .0))
                    p = dace(t, angle) + n * ((.003 + .005 * v) * arc - .0014)
                    return p, n, (u, v), v * arc
                mesh.grid(12, 3, GILL, arch)
            for j in range(8):
                p = dace(.366 + j * .073, s * (1.06 + .084 * sin(j * .85)))
                mesh.sphere(p, (.004, .004, .003), PEARL, (s, .3, .1), 4)

            def tendril(t):
                return (.038 * s + s * .077 * t,
                        -.018 - .051 * sin(2.24 * t) + .002 * t, .375 - .104 * t * t)
            mesh.tube(tendril, lambda t: (.0035 - .0025 * t, .0035 - .0025 * t),
                      BARBEL, 9, 4)
            mesh.sphere(tendril(1.), (.005, .006, .005), PEARL, (s, .1, .1), 5)

    if not far:
        for top in (1., -1.):
            def lip(t):
                a = 2. * t - 1.
                return (.041 * a, -.023 + .003 * top + .005 * (1. - a * a) * top,
                        .397 - .024 * a * a)
            mesh.ribbon(lip, .0033, (0., 0., 1.), LIP, 10, .84)

        def mouth(t):
            a = 2. * t - 1.
            return (.042 * a, -.023, .401 - .025 * a * a)
        mesh.ribbon(mouth, .0036, (0., 0., 1.), VENT, 10)


# Half-span stations. Front and back of the chord, camber, thickness.
RAY = [
    (0., .429, -.461, .016, .106), (.094, .438, -.431, .022, .098),
    (.173, .413, -.387, .016, .081), (.262, .357, -.324, .008, .054),
    (.398, .285, -.289, -.011, .035), (.542, .178, -.305, -.018, .026),
    (.703, .018, -.367, -.012, .019), (.849, -.147, -.431, .013, .011),
    (.947, -.284, -.438, .044, .006), (1., -.394, -.416, .068, .001)]


def mantle(x, theta):
    lead, trail, camber, h = profile(RAY, abs(x))
    chord = .5 - .5 * cos(theta)
    z = lead + (trail - lead) * chord
    y = camber + h * sin(theta) * (1.19 - .609 * chord)
    y += .012 * sin(pi * chord) * (1. - abs(x))
    y += .007 * sin(8.3 * pi * abs(x)) * chord ** 3
    z += (.009 * sin(9. * pi * abs(x)) + .003 * sin(17. * pi * abs(x))) * chord ** 5
    return np.array((x * .934, y, z))


def veilray(mesh):
    far = mesh.far

    def wing(u, v):
        x = 2. * u - 1.
        t = tau * v
        return mantle(x, t), (0., sin(t), .411 * cos(t)), (u, v), abs(x)

    mesh.grid(20 if far else 54, 10 if far else 32, SKIN, wing, True)

    def whip(t):
        return (.0, -.012 + .053 * sin(t * 4.4), -.279 - .889 * t)
    mesh.tube(whip, lambda t: (.009 + .089 * (1. - t) ** 4, .009 + .044 * (1. - t) ** 5),
              TAIL, 8 if far else 22, 5 if far else 9)
    for side in (-1., 1.):
        s = float(side)
        # A leaf-shaped distal rudder on either side of the flexible tail.
        def leaf(u, v):
            t = .682 + .316 * u
            width = .004 + .056 * sin(pi * u) ** 1.4
            p = np.array(whip(t)) + (.003 * s + s * width * v, .019 * v, -.051 * v)
            return p, (0., 1., 0.), (u, v), v

        mesh.grid(4 if far else 10, 1 if far else 4, CAUDAL, leaf)
        # Two little swept pelvic fins close to the base of the whip.
        mesh.fin([(.065 * s, -.013, -.171), (.127 * s, -.006, -.224),
                  (.174 * s, -.009, -.269), (.212 * s, -.024, -.296)],
                 [(.065 * s, -.013, -.171), (.076 * s, -.031, -.298),
                  (.058 * s, -.048, -.382), (.091 * s, -.047, -.583)],
                 [(.212 * s, -.024, -.296), (.232 * s, -.041, -.366),
                  (.201 * s, -.059, -.451), (.149 * s, -.051, -.517)],
                 PECTORAL, (0., -1., 0.), .017, (3, 2) if far else (8, 5))
        # Cephalic vanes curl backwards along the inner lip.
        def horn(u, v):
            x = .16 + .091 * u - .055 * u * u
            y = .019 + .034 * sin(pi * u) - .022 * u
            z = .317 + .281 * u
            width = .018 + .074 * (1. - u) ** .73
            arc = (v - .5) * 3.511
            p = (s * (x + width * sin(arc)), y + width * (.634 - .6 * cos(arc)),
                 z - .052 * v * u)
            return p, (-s * .62 * sin(arc), cos(arc), .041), (u, v), u

        mesh.grid(4 if far else 9, 4 if far else 9, BARBEL, horn)
        mesh.sphere((s * .129, .089, .235), (.074, .092, .049), BROW,
                    (s * .321, 1., .251), 5 if far else 12)
        mesh.eye((s * .149, .119, .25), (s * .412, .797, .419), .038)
        if not far:
            # The second pair of ocelli sits behind the larger eyes.
            mesh.eye((s * .174, .093, .169), (s * .462, .89, .062), .016)
            for k in range(4):
                center_angle = 1.471 + .114 * k
                def arch(u, v):
                    arc = sin(pi * u)
                    x = .125 + .154 * u - .023 * k
                    theta = center_angle + u * .164 + arc * .079 + (v - .5) * (.006 + .07 * arc ** .82)
                    n = (s * .26, .946, -.18)
                    p = mantle(x * s, theta) + np.array(n) * ((.003 + .0071 * v) * arc - .001)
                    return p, n, (u, v), v * arc
                mesh.grid(12, 3, GILL, arch)

                def vent(t):
                    x = .073 + .167 * t
                    return mantle(s * x, tau - (.877 + .141 * k + .15 * t)) - (0., .002, 0.)
                mesh.ribbon(vent, .006, (0., -1., 0.), VENT, 9)

            def feeler(t):
                return (.151 * s + .128 * s * sin(2.322 * t),
                        .015 - .089 * sin(3.467 * t), .373 + .29 * t)
            mesh.tube(feeler, lambda t: (.007 - .005 * t, .007 - .005 * t), BARBEL, 10, 5)
            mesh.sphere(feeler(1.), (.008, .014, .009), PEARL, (s, .3, .178), 6)

            for i in range(9):
                q = mantle((.234 + .078 * i) * s, .577 + .145 * sin(2. * i))
                mesh.sphere(q, (.007, .007, .006), PEARL, (0., 1., 0.), 4)

    if not far:
        def mouth(t):
            a = 2. * t - 1.
            return (.152 * a, -.018 - .018 * (1. - a * a), .407 - .012 * a * a)
        mesh.ribbon(mouth, lambda t: .003 + .022 * sin(pi * t), (0., -.5, .68), VENT, 18)
        mesh.ribbon(lambda t: np.array(mouth(t)) - (0., .013, .004),
                    .009, (0., -.5, .68), LIP, 18, .7)


def navigation():
    """A distance field for submerged terrain and rocks. The original grid
    is in half metres, cells in the output store clearance in 5 cm units.
    A fish turning circle must fit entirely within this field.
    """
    height = np.fromfile(ROOT / 'assets/terrain/island.map', '<f4', count=801*801).reshape(801, 801)
    x, z = np.meshgrid(np.arange(-200., 200.1, .5), np.arange(-224., 176.1, .5))
    swimmable = (-height > .736) & (x*x + (z + 24.) ** 2 < 190. ** 2)
    habitat = json.loads((ROOT / 'assets/catalog/island.json').read_text())
    for o in habitat['obstacles']:
        if o['top'] < -.72:
            continue
        radius = o['r'] + .232
        ix, iz = round(400 + o['x'] * 2), round(448 + o['z'] * 2)
        steps = int(2 * radius) + 1
        box = np.s_[max(0, iz-steps):iz+steps+1, max(0, ix-steps):ix+steps+1]
        swimmable[box] &= ((x[box]-o['x']) ** 2 + (z[box]-o['z']) ** 2) > radius ** 2
    # Eight-neighbour chamfer transform. The runtime keeps an additional
    # sample cell clear so that even the tips of swept wings stay submerged.
    clearance = np.where(swimmable, 255, 0).astype(np.int16)
    for _ in range(26):
        prev = clearance
        clearance = np.minimum.reduce([prev] + [
            np.roll(prev, (i, j), axis=(0, 1)) + (14 if i*j else 10)
            for i in (-1, 0, 1) for j in (-1, 0, 1) if i or j])
    # Prefer 3-6 metre runs in the sheltered bays. Reserve the first feeding
    # grounds for water the player can reach early in the journey.
    preferred = [(-8, -13), (-58, 22), (15, -49), (-44, -63), (36, 51), (60, 61),
                 (-80, 29), (-25, -32), (-13, 104)]
    rng = np.random.default_rng(835211)
    iz, ix = np.where((clearance >= 43) & (clearance <= 138))
    points = np.stack([x[iz, ix], z[iz, ix]], axis=1)
    depth = -height[iz, ix]
    radius = clearance[iz, ix] * .05
    goodness = (rng.random(len(ix)) * .33 - np.abs(radius - 4.51)*.227 -
                np.abs(depth - 1.684)*.317)
    seeds = []

    def pick(i):
        pos = points[i]
        seeds.append((*pos, radius[i]))
        dx = points[:, 0] - pos[0]
        dz = points[:, 1] - pos[1]
        goodness[dx*dx + dz*dz < (15.5 + radius[i] * .391) ** 2] = -1e9

    for goal in preferred:
        dist = np.linalg.norm(points - goal, axis=1)
        j = np.argmax(goodness - dist * .441)
        if dist[j] < 7.:
            pick(j)
    while goodness.max() > -1.537:
        pick(np.argmax(goodness))
    path = OUT / 'currents.dat'
    with path.open('wb') as out:
        out.write(struct.pack('<4sII', b'SEA1', 801, len(seeds)))
        out.write(np.asarray(seeds, dtype='<f4').tobytes())
        out.write(clearance.astype(np.uint8).tobytes())
    print(f'{len(seeds)} feeding grounds, {sum(s[2] >= 3.6 for s in seeds)} suitable for rays')
    print('First five:', [tuple(map(float, p)) for p in seeds[:5]])


def smooth(a, b, t):
    x = np.clip((t - a) / (b - a), 0., 1.)
    return x * x * (3. - 2. * x)


def animation_pose(name, points, data, normals, phase):
    """Sample a straight, constant-speed swim for Blender's shape keys.

    The shader uses the same travelling waves with per-animal speed, turn
    and braking terms. A positive phase runs from nose to tail in both.
    """
    p = points.copy()
    x, y, z = points.T
    kind, weight = data[:, 2], data[:, 3]
    if name == 'veilray':
        span = np.maximum(0., np.minimum(1., np.abs(x) * 1.071) - .154) * 1.182
        pulse = phase + 5.68 * z - 1.287 * np.abs(x) * 1.071
        stroke = .131 + .058 * smooth(.33, 2.4, .943)
        p[:, 1] += stroke * span ** 2 * np.sin(pulse)
        p[:, 0] *= 1. - .036 * span * np.sin(pulse) ** 2
        tail = np.maximum(0., -z - .281)
        p[:, 0] += .151 * tail ** 2 * np.sin(phase + 5.91 * z)
        p[:, 1] += .042 * tail * np.sin(phase + 5.91 * z + .74)
        feeler = smooth(.398, .647, z) * ((kind == BARBEL) | ((kind == PEARL) & (z > .638)))
        p[:, 1] += .027 * np.sin(phase * 2. - 1.4 * feeler) * feeler
        p[:, 0] += .021 * np.sign(x) * np.cos(phase - 1.2 * feeler) * feeler
    else:
        t = np.clip((.399 - z) * .991, 0., 1.)
        wave = phase - 6.74 * t
        drive = .061 + .057 * smooth(.28, 2.7, .972)
        amplitude = drive * (.038 + 1.157 * t * t)
        slope = .991 * (6.74 * amplitude * np.cos(wave) - 2.314 * t * drive * np.sin(wave))
        transverse = x / np.sqrt(1. + slope ** 2)
        p[:, 0] = transverse + amplitude * np.sin(wave)
        p[:, 2] += .041 * t ** 3 * smooth(.04, .137, amplitude) - slope * transverse
        fan = weight * (kind == PECTORAL)
        p[:, 1] += .034 * np.sin(phase - 1.98 * weight) * fan
        p[:, 0] += .016 * np.sign(x) * np.cos(phase - 1.98 * weight) * fan
        p[:, 0] += .031 * weight ** 2 * np.sin(wave - 1.248) * (kind == CAUDAL)
        p[:, 0] += .013 * weight * np.sin(wave - .782 * weight) * (kind == SAIL)
        feeler = (1. - smooth(.271, .375, z)) * ((kind == BARBEL) | ((kind == PEARL) & (y < -.048)))
        p[:, 1] += .011 * np.sin(phase - 1.4 * feeler) * feeler
        p[:, 0] += .009 * np.sign(x) * np.cos(phase - 1.2 * feeler) * feeler
    p += normals * ((.0023 + .0021 * sin(phase)) * weight * (kind == GILL))[:, None]
    return p[:, [0, 2, 1]] * (1., -1., 1.)


def animate(ob, name, points, data, normals):
    # Basis is the unmodified mesh that was written to the game. The extra
    # keys on either side keep the spline tangent continuous across a loop.
    ob.shape_key_add(name='Basis', from_mix=False)
    keys = ob.data.shape_keys
    keys.use_relative = False
    period = 64 if name == 'veilray' else 24
    poses = []
    for i in range(-1, 18):
        label = 'Loop in' if i == -1 else 'Loop out' if i == 17 else f'Stroke {i:02d}'
        key = ob.shape_key_add(name=label, from_mix=False)
        co = animation_pose(name, points, data, normals, tau * i / 16.)
        key.data.foreach_set('co', np.ascontiguousarray(co, dtype='<f4').ravel())
        key.interpolation = 'KEY_CATMULL_ROM'
        if 0 <= i <= 16:
            poses.append(key.frame)
    assert poses[-1] > poses[0]
    for frame, value in ((1, poses[0]), (1 + period, poses[-1])):
        keys.eval_time = value
        keys.keyframe_insert('eval_time', frame=frame)
    action = keys.animation_data.action
    action.name = ob.name + ' • swimming'
    if hasattr(action, 'fcurves'):
        curves = action.fcurves
    else:
        curves = action.layers[0].strips[0].channelbag(action.slots[0]).fcurves
    for curve in curves:
        for key in curve.keyframe_points:
            key.interpolation = 'LINEAR'
        curve.modifiers.new('CYCLES')


def paint_preview(species, tissue):
    """Bake a representative colour morph into the Blender file itself.

    Each anatomical surface has its own UVs. The runtime shader recomputes
    pigmentation per animal, including iridescence, caustics and night glow.
    """
    ray = species == 'veilray'
    w, h = ((1024, 768 if ray else 512) if tissue == SKIN else (256, 192))
    u, v = np.meshgrid((np.arange(w) + .5) / w, (np.arange(h) + .5) / h)
    rng = np.random.default_rng(149 + tissue)
    dust = rng.random((h, w)) - .5

    def band(value, width, feather):
        return 1. - smooth(width, width + feather, np.abs(value))

    def mix(a, b, t):
        return np.asarray(a) + (np.asarray(b) - a) * np.asarray(t)[..., None]

    ink = (.007, .018, .032)
    ivory = (.817, .823, .589)
    amber = (.982, .163, .041) if ray else (.993, .421, .034)
    sea = (.021, .176, .429) if ray else (.018, .392, .369)
    line = (.211, .866, .887) if ray else (.821, .96, .521)
    dark = (.021, .049, .081)
    if tissue == SKIN and ray:
        span = np.abs(2. * u - 1.)
        x = .934 * span
        fore = np.cos(tau * v)
        across = .5 - .5 * fore
        stations, lead, trail, _, _ = np.array(RAY).T
        z = np.interp(span, stations, lead) * (1. - across) + np.interp(span, stations, trail) * across
        sweep = z + .931 * x * x - .096 * np.sin(5.4 * x)
        ridge = .5 + .5 * np.sin(33. * sweep + 2.37 * np.sin(16.47 * x))
        c = mix((.032, .037, .13), sea, .23 + .19 * ridge + .32 * span)
        c *= (.771 + .341 * ridge ** 3)[..., None]
        c = mix(c, line, .53 * band(sweep - .04 * np.sin(16. * x), .008, .026))
        dx, dz = (x - .416) * .917, (z - .009) * 1.19
        angle = np.arctan2(dz, dx)
        r = np.hypot(dx, dz) + .008 * np.sin(3. * angle + .51) + .004 * dust
        ripple = .5 + .5 * np.sin(39. * angle + 131. * r)
        c = mix(c, ink, 1. - smooth(.103, .127, r))
        c = mix(c, amber, (.814 + .164 * ripple) * band(r - .127, .003, .009))
        c = mix(c, line, (.795 + .205 * ripple) * band(r - .082, .006, .013))
        c = mix(c, sea, .416 * ripple * band(r - .064, .006, .015))
        c = mix(c, ivory, 1. - smooth(.007, .021, np.hypot(dx - .019, dz - .029)))
        fringe = smooth(.774, .974, np.abs(fore))
        bars = .5 + .5 * np.cos(103. * span + across * 7.48)
        c = mix(c, mix(amber, ivory, .447 * bars), .808 * fringe)
        c = mix(c, ink, .768 * band(np.abs(fore) - .741, .021, .042))
        c = mix(c, ivory, .76 * smooth(.827, .993, span))
        i, j = x * 28., sweep * 26. + (np.floor(28. * x) % 2) * .5
        seed = .5 + .5 * np.sin(131.113 * np.floor(i) + 96.553 * np.floor(j))
        spots = band(np.hypot(i % 1 - .5, j % 1 - .5), .046, .115)
        c = mix(c, line, .679 * spots * seed * smooth(.141, .19, r) * (1. - fringe))
        c = mix(mix(sea, ivory, .814), c, smooth(-.52, -.008, np.sin(tau * v)))
    elif tissue == SKIN:
        level = np.cos(tau * v)
        stripe = level - .087 * np.sin(8.62 * u) - .07
        head = 1. - smooth(.197, .291, u)
        c = mix(sea, dark, .83 * smooth(.032, .99, level))
        c = mix(c, ivory, .88 * (1. - smooth(-.911, -.336, level)))
        bars = .5 + .5 * np.sin(51.7 * u + 3.18 * level + 1.42 * np.sin(15. * u) + dust * .226)
        mask = smooth(-.24, .132, level) * smooth(.217, .394, u)
        c = mix(c, amber, .955 * smooth(.327, .849, bars) * mask)
        c = mix(c, ivory, .349 * bars ** 9 * mask)
        brow = level - .44 - .136 * np.sin(21. * u)
        c = mix(c, dark, .71 * band(brow, .18, .17) * head)
        c = mix(c, amber, .78 * band(brow - .273, .037, .099) * head)
        c = mix(c, ink, .71 * band(stripe, .148, .116))
        c = mix(c, line, .921 * band(stripe, .049, .073) * smooth(.127, .251, u))
        c = mix(c, line, .768 * band(np.abs(v - .5) - .473, .003, .011) * smooth(.131, .211, u))
        r = np.hypot((u - .814) * 1.43, (level - .351) * .093)
        c = mix(c, amber, band(r - .047, .004, .009))
        c = mix(c, ink, 1. - smooth(.034, .041, r))
        c = mix(c, ivory, .618 * band(r - .019, .001, .005))
        x = (u * 33. + .5 * (np.floor(v * 28.) % 2)) % 1 - .5
        y = (v * 28.) % 1 - .5
        scales = band(x + .92 * y * y - .227, .017, .081)
        c *= (1. + (.31 * y - .38 * scales) * (1. - head))[..., None]
    elif tissue in (SAIL, CAUDAL, PECTORAL):
        ribs = (.5 + .5 * np.cos(u * tau * (14 if tissue == SAIL else 12))) ** 5
        c = mix(sea, amber, smooth(.082, .791, v))
        c = mix(c, dark, .769 * ribs)
        c = mix(c, ivory, .894 * np.maximum(smooth(.879, .991, v), 1. - smooth(0., .079, u)))
        c = mix(c, dark, .931 * band(v - .759 - .027 * np.sin(11. * u), .017, .042))
        c = mix(c, line, .702 * band(v - .653 - .027 * np.sin(11. * u), .011, .027))
    elif tissue == GILL:
        c = mix(dark, sea, .592 * np.sin(pi * u))
        c = mix(c, ivory, .537 * np.sin(pi * u) * band(v - .449, .124, .177))
        c = mix(c, amber, .831 * np.sin(pi * u) * band(v - .621, .064, .173))
        c = mix(c, ink, smooth(.618, .878, v))
    elif tissue == IRIS:
        r = np.hypot(u - .5, v - .5)
        fibres = .5 + .5 * np.cos(31. * np.arctan2(v - .5, u - .5) + 9.41 * r)
        c = mix(amber, ivory, .452 * fibres + .244 * band(r - .323, .008, .039))
        c = mix(c, ink, .73 * smooth(.412, .493, r))
    elif tissue == TAIL:
        c = mix(mix(ink, sea, .741), amber, .937 * smooth(.764, .82, np.sin(u * 47.7)))
    elif tissue == BARBEL:
        c = mix(sea, amber, smooth(.169, .96, u))
        c = mix(c, line, smooth(.292, .468, np.abs(v - .5)))
    elif tissue == BROW:
        r = np.hypot(u - .5, v - .5)
        c = mix(dark, sea, .341 + .437 * r)
        c = mix(c, line, .398 * band(r - .429, .006, .028))
    else:
        return None
    rgb = np.clip(c * (1. + .183 * dust[..., None]), 0., 1.)
    rgba = np.empty((h, w, 4), dtype=np.float32)
    rgba[:, :, :3] = rgb
    rgba[:, :, 3] = 1.
    image = bpy.data.images.new(species.capitalize() + ' • ' + MATERIALS[tissue][0],
                                width=w, height=h, alpha=False)
    image.colorspace_settings.name = 'Non-Color'
    image.pixels.foreach_set(rgba.ravel())
    image.update()
    image.pack()
    return image


def make_materials(species):
    materials = []
    for k, (label, color) in enumerate(MATERIALS):
        m = bpy.data.materials.new(species.capitalize() + ' • ' + label)
        m.diffuse_color = (*color, 1.)
        m.use_nodes = True
        tree = m.node_tree
        shader = tree.nodes.get('Principled BSDF')
        shader.inputs['Base Color'].default_value = (*color, 1.)
        shader.inputs['Roughness'].default_value = .156 if k in (IRIS, PUPIL) else .359
        shader.inputs['Metallic'].default_value = .274 if k < GILL else .081
        shader.inputs['Coat Weight'].default_value = .219 if k in (IRIS, PUPIL) else .113
        shader.inputs['Coat Roughness'].default_value = .21
        image = paint_preview(species, k)
        if image:
            node = tree.nodes.new('ShaderNodeTexImage')
            node.location = (-394., 246.)
            node.image = image
            node.extension = 'EXTEND'
            tree.links.new(node.outputs['Color'], shader.inputs['Base Color'])
            tree.nodes.active = node
        if k == PEARL:
            shader.inputs['Emission Color'].default_value = (*color, 1.)
            shader.inputs['Emission Strength'].default_value = 1.237
        materials.append(m)
    return materials


def studio():
    from mathutils import Vector
    scene = bpy.context.scene
    scene.name = 'Bloomwild • The shallows'
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 48
    scene.cycles.use_denoising = False
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 1000
    scene.render.resolution_percentage = 100
    scene.render.filepath = '//Aquatic.png'
    scene.frame_start, scene.frame_end = 1, 192
    scene.render.fps = 48
    scene.frame_set(1)
    scene.world = bpy.data.worlds.new('Lagoon')
    scene.world.color = (.014, .057, .068)
    group = bpy.data.collections.new('Studio • lights and camera')
    scene.collection.children.link(group)
    look = Vector((0., .178, .089))
    cam = bpy.data.cameras.new('Lagoon camera')
    cam.type = 'ORTHO'
    cam.ortho_scale = 3.19
    camera = bpy.data.objects.new(cam.name, cam)
    group.objects.link(camera)
    camera.location = look + Vector((.11, -3.319, 4.213))
    rotation = (look - camera.location).to_track_quat('-Z', 'Y')
    camera.rotation_euler = rotation.to_euler()
    scene.camera = camera
    for name, loc, power, size, rgb in [
            ('Key', (-2., -3., 4.), 319., 2.93, (1., .817, .651)),
            ('Rim', (-2.73, 2.6, 1.4), 216., 2.32, (.497, .748, 1.)),
            ('Fill', (2.32, 1.59, 3.66), 128., 4.57, (.683, .877, 1.)),
            ('Bounce', (3., -2., .4), 167., 2.79, (.677, .942, 1.))]:
        lamp = bpy.data.lights.new(name, 'AREA')
        lamp.energy, lamp.size, lamp.color = power, size, rgb
        ob = bpy.data.objects.new(name, lamp)
        group.objects.link(ob)
        ob.location = Vector(loc)
        ob.rotation_euler = (look - ob.location).to_track_quat('-Z', 'Y').to_euler()
    for screen in bpy.data.screens:
        for area in screen.areas:
            for browser in area.spaces:
                if browser.type == 'FILE_BROWSER' and browser.params:
                    # Blender saves the full buffer even if the new path is shorter.
                    limit = browser.params.bl_rna.properties['directory'].length_max
                    browser.params.directory = b' ' * (limit - 1)
                    browser.params.directory = b'//'
            if area.type != 'VIEW_3D':
                continue
            space = area.spaces.active
            space.region_3d.view_location = look
            space.region_3d.view_rotation = rotation
            space.region_3d.view_distance = 3.17
            space.region_3d.view_perspective = 'ORTHO'
            space.shading.type = 'SOLID'
            space.shading.color_type = 'TEXTURE'
            space.shading.background_type = 'WORLD'
            space.overlay.show_overlays = False
    readme = bpy.data.texts.new('About the shallows')
    readme.write(__doc__ + '\n'
                 'Play frames 1–192 to inspect the swimming cycles. The first shape key, Basis,\n'
                 'is the original geometry. Set evaluation time to zero to see the rest pose.\n'
                 'The first UV map uses separate islands per material. The second stores the\n'
                 'shader tissue index in U and the movement weight in V.\n')
    path = Path(__file__).resolve().with_name('Aquatic.blend')
    bpy.ops.wm.save_as_mainfile(filepath=str(path), compress=True)


def build():
    OUT.mkdir(parents=True, exist_ok=True)
    save = bpy is not None and '--save-aquatic' in sys.argv
    if bpy is not None:
        if save:
            if not bpy.app.background or '--factory-startup' not in sys.argv:
                raise RuntimeError('Build from the command line with --background --factory-startup')
            bpy.ops.wm.read_factory_settings(use_empty=True)
        collections = []
        for label in ('01 • The shallows', '02 • Distant swimmers'):
            c = bpy.data.collections.new(label)
            bpy.context.scene.collection.children.link(c)
            collections.append(c)
        collections[1].hide_viewport = True
        collections[1].hide_render = True
    for i, produce in enumerate((opalfin, veilray)):
        if bpy is not None:
            materials = make_materials(produce.__name__)
        for distant in (False, True):
            body = Skin(produce.__name__, distant)
            produce(body)
            surface = body.finish()
            if bpy is not None:
                loc = (-.792, -.116, .142) if i == 0 else (.416, .156, .053)
                body.editable(collections[int(distant)], surface, materials, loc)
    navigation()
    if save:
        studio()


if __name__ == '__main__':
    build()
