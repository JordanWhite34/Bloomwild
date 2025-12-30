"""Bake Ridgeback cobble fractures in isolation, in metres with Z up.
Standalone Python 3.12, NumPy, SciPy and Physika 0.4.2. All scene geometry
is authored here. The game needs the exported mesh and motion samples only.
Run with --write to replace Godot/art/chert.dat after validation.
"""
from pathlib import Path
from tempfile import TemporaryDirectory
from struct import pack
from collections import namedtuple
import argparse
import math

import numpy as np
from scipy.spatial import ConvexHull
from scipy.spatial.transform import Rotation
import physika as pk


TARGET = Path(__file__).resolve().parents[1] / "Godot/art/chert.dat"
FPS = 40
FRAMES = 97
COUNT = 16
DROP = .646
GRAVITY = 17.47
Take = namedtuple("Take", "key seed cohesion run down spin bounce")
# The wet take loses more energy on the softer, saturated river bed. The
# river and splash are evaluated in Godot. These are all solid impacts.
TAKES = (
    Take("Talus", 512, .13, 6.8, -15.4, (2.3, -1.6, .2), .39),
    Take("Gravel", 334, .07, 5.11, -16.8, (3.65, -1., .7), .428),
    Take("Silt", 431, .24, 4.1, -12.6, (1.4, -2.2, .7), .23),
)


def cobble():
    # A water-worn block of banded chert with one sheared edge.
    rng = np.random.default_rng(431)
    n = 155
    z = np.arange(n)*2/n - 1 + 1/n
    a = np.arange(n)*math.pi*(3-math.sqrt(5))
    r = np.sqrt(1-z*z)
    xs = np.c_[np.cos(a)*r, np.sin(a)*r, z]
    f = np.array(ConvexHull(xs).simplices)
    s0, s1, s2 = xs[f].transpose(1, 0, 2)
    wrong = np.einsum('ij,ij->i', np.cross(s1-s0, s2-s0), s0) < 0
    f[wrong] = f[wrong][:, ::-1]
    q = np.sign(xs)*np.abs(xs)**np.array([.77, .84, .64])
    q[:, 1] *= 1+.169*xs[:, 0]+.097*xs[:, 2]
    q[:, 0] -= .166*xs[:, 2]
    q[:, 2] = np.minimum(q[:, 2], 1.18-.49*xs[:, 0]+.121*xs[:, 1])
    q[:, 2] *= 1.-.1*np.sin(q[:, 1]*2.1+q[:, 0])
    q *= np.expand_dims(rng.uniform(.949, 1.034, n), 1)
    q *= np.array([.713, .518, .451])
    return q, f


def simulate(path, recipe):
    p, tri = cobble()
    scene = pk.Scene(fps=FPS, iterations=12, substeps=6, gravity=(0, 0, -GRAVITY))
    floor = pk.Material(friction=.72, restitution=recipe.bounce)
    scene.box("Bank", (100., 100., .5), static=True, position=(0, 0, -.25), material=floor)
    stone = scene.mesh("Chert", p, tri, position=(0, 0, DROP), mass=2340.,
                       velocity=(0, recipe.run, recipe.down),
                       angular_velocity=recipe.spin, margin=.003,
                       material=pk.Material(friction=.557, restitution=recipe.bounce,
                                            linear_damping=.976, angular_damping=.743))
    scene.fracture(stone, material="stone", count=COUNT, seed=recipe.seed,
                   strength=recipe.cohesion, detail=1, relief=1.13)
    return scene.bake(path, frames=FRAMES, threads=1)


def normal(v):
    return v/np.maximum(1.e-13, np.linalg.norm(v, axis=-1, keepdims=True))


def boundary(p, f):
    # Plane normals and offsets of the intact stone. A triangle of a broken
    # face will almost never be coplanar with the *original* weathered skin.
    base = p[f]
    normals = normal(np.cross(base[:, 1]-base[:, 0], base[:, 2]-base[:, 0]))
    return normals, (base[:, 0]*normals).sum(axis=1)


def surface(p, f, offset, skin, whole):
    normals, distances = skin
    v = p[f].astype(np.float64)
    n = normal(np.cross(v[:, 1]-v[:, 0], v[:, 2]-v[:, 0]))
    initial = v + offset
    # Remove only collapsed triangles. Never decimate the two matching edges.
    keep = np.linalg.norm(n, axis=1) > .95
    v, n, initial = v[keep], n[keep], initial[keep]
    covers = np.max(np.abs(initial@normals.T-distances), axis=1)
    exposed = (covers.min(axis=1)>.00048) if not whole else np.zeros(len(v), bool)
    if not whole:
        assert exposed.any() and not exposed.all()
    # Preserve the glints on sharp mineral ridges and soften worn outer faces.
    vs = v.reshape((-1, 3))
    nn = np.repeat(n, 3, axis=0)
    tags = np.repeat(exposed.astype(float), 3)
    _, remap = np.unique(np.c_[np.round(vs, 5), tags], axis=0, return_inverse=True)
    remap = remap.ravel()
    soft = np.zeros((np.max(remap)+1, 3))
    np.add.at(soft, remap, nn)
    smooth = normal(soft[remap])
    dot = np.einsum("ij,ij->i", smooth, nn)
    weight = np.clip((dot-.6)*2.9, 0., .76)*(1.-tags*.68)
    nn = normal(nn+(smooth-nn)*weight[:, None])
    # Local surface and unbroken reference position are both retained. The
    # stone's mineral grain stays glued to it during flight and breakup.
    # Godot is Y up and uses clockwise front faces. Writing vertex streams
    # together lets the game upload whole arrays on the first encounter.
    def positions(raw):
        return (raw.reshape((-1, 3, 3))[:, [0, 2, 1]].reshape((-1, 3))[:, [0, 2, 1]] * [1., 1., -1.])
    rest = positions(initial)
    out = (positions(vs), positions(nn), rest[:, :2], np.c_[rest[:, 2], tags.reshape(-1, 3)[:, [0, 2, 1]].ravel()])
    assert all(np.isfinite(a).all() for a in out)
    return pack("<I", len(vs))+b"".join(a.astype("<f4").tobytes() for a in out), len(n), tags.mean()


def take_data(take, recipe, skin):
    report = take.inspect()["report"]
    assert report["broken"] >= COUNT
    meshes = dict(take.meshes())
    ids = [s for s, data in meshes.items() if data[0].startswith("Chert_piece_")]
    assert len(ids) == COUNT
    raw = []
    for tick, births, poses, debris in take.frames():
        assert tick == len(raw)
        raw.append([np.r_[poses[key][0], poses[key][1]] for key in ids])
    frames = np.array(raw)
    assert frames.shape == (FRAMES, COUNT, 7) and np.isfinite(frames).all()
    quat = frames[:, :, 3:]
    assert np.allclose(np.linalg.norm(quat, axis=-1), 1., atol=.00012)
    assert np.allclose(quat[0], [0., 0., 0., 1.])
    # Make the track continuous across the antipodal quaternion seam.
    for tick in range(1, FRAMES):
        flip = np.sum(quat[tick]*quat[tick-1], axis=-1)<0.
        quat[tick, flip] *= -1
    radius = np.linalg.norm(frames[:, :, :2], axis=-1)
    assert radius.max()<3.61 and np.median(radius[-1])>.91
    assert np.max(np.linalg.norm(frames[-1, :, :3]-frames[-2, :, :3], axis=-1)) < .017
    motion = frames[:, :, :3]
    # Strongest secondary contact controls a single quiet spatial rattle.
    lift = np.diff(motion[:, :, 2], axis=0)*FPS
    echo, jp = np.unravel_index(np.argmax(np.diff(lift, axis=0)[5:34]), (29, COUNT))
    echo += 6
    chunks = [pack("<II", int(echo), int(jp))]
    nf = 0
    ratios = []
    lowest = np.zeros((FRAMES, COUNT))
    for j, key in enumerate(ids):
        label, v, tri = meshes[key]
        origin = frames[0, j, :3]-[0, 0, DROP]
        data, faces, ratio = surface(v, tri, origin, skin, False)
        nf += faces
        ratios.append(ratio)
        rots = Rotation.from_quat(quat[:, j]).as_matrix()[:, 2, :]
        lowest[:, j] = (rots@v.T).min(axis=1)+frames[:, j, 2]
        # Store the actual support height at every sample for tests and
        # terrain adaptation. Convert both rotations and translations to Y up.
        chunks.append(data)
        part = frames[:, j]
        godot = part[:, [0, 2, 1, 3, 5, 4, 6]] * [1., 1., -1., 1., 1., -1., 1.]
        chunks.append(np.c_[godot, lowest[:, j]].astype("<f4").tobytes())
    print(recipe.key, len(ids), "objects", nf, "faces",
          "fresh", round(np.mean(ratios), 3),
          "broken", report["broken"], "settled", np.round(np.percentile(radius[-1], [50, 100]), 2),
          "peak", round(radius.max(), 2), "clearance", np.round([lowest[0].min(), lowest.min(), np.median(lowest[-1])], 4),
          "rattle", echo, jp)
    assert lowest.min()>-.21
    assert abs(np.median(lowest[-1])) < .06
    return b"".join(chunks)


def run():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--write", action="store_true")
    args = parser.parse_args()
    p, f = cobble()
    skin = boundary(p, f)
    chunks = [pack("<4s4If", b"BWC2", len(TAKES), COUNT, FPS, FRAMES, DROP)]
    chunks.append(surface(p, f, (0, 0, 0), skin, True)[0])
    with TemporaryDirectory(prefix="bloomwild-chert-") as temp:
        for recipe in TAKES:
            take = simulate(str(Path(temp)/(recipe.key+".vsim")), recipe)
            chunks.append(take_data(take, recipe, skin))
    result = b"".join(chunks)
    print(len(result), "bytes")
    if args.write:
        TARGET.write_bytes(result)
        print("Saved", TARGET)


if __name__ == "__main__":
    run()

