"""Sound of the giant trees. Run python3 Audio/highwood.py from the project.

A wind-caught dry leaf, wood under strain and air whistling across a fork.
Each emitter in the companion table is a vertex of an outer leaf or limb
in one of the three Blender trees. No mesh has to be loaded for the audio.
"""
from pathlib import Path
import argparse
import json
import struct

import numpy as np
from scipy.io import wavfile

import design as d
import foley as f

SOUND = Path(__file__).resolve().parents[1] / "Godot" / "sound"
BOTANY = SOUND.parent / "art" / "botany"
STANDS = ("mistwood", "redvault", "mossdrake")
D, F, A, C, E = f.D, f.F, f.A, f.C, f.E
TAU = 2. * np.pi
rng = np.random.default_rng(276635)


def branches(species):
    """Keep three rings of eight anchors per material at the outer envelope.
    The last partial sector can be empty where a branch broke off.
    Both BIO layouts share xyz and the material channel in the last float2.
    """
    buf = (BOTANY / (species + ".bio")).read_bytes()
    rev, n, indices = struct.unpack_from("<4sII", buf)
    assert rev in (b"BIO3", b"BIO4")
    assert len(buf) == 12 + n * (56 if rev == b"BIO4" else 64) + indices * 4
    xyz = np.frombuffer(buf, "<f4", count=3*n, offset=12).reshape(n, 3)
    channel = 2 if rev == b"BIO4" else 4
    tag = np.frombuffer(buf, "<f4", count=channel*n, offset=12+48*n)
    material = tag.reshape(n, channel)[:, channel-1 if channel == 2 else 2].astype(int)
    radius = np.hypot(xyz[:, 0], xyz[:, 2])
    angle = np.arctan2(xyz[:, 0], xyz[:, 2]) / TAU
    sector = np.floor(8. * (angle % 1.)).astype(int)
    height = xyz[:, 1] / xyz[:, 1].max()
    rows = []
    for tag in (2, 4):
        for a, b in ((.214, .528), (.528, .763), (.763, 1.1)):
            for k in range(8):
                mask = (material == tag) & (sector == k) & (height >= a) & (height < b)
                options = np.flatnonzero(mask)
                if not len(options):
                    continue
                pos = xyz[options[np.argmax(radius[options])]]
                rows.append([*(round(float(p), 3) for p in pos), tag])
    assert 24 <= len(rows) <= 48
    return rows


def anchors(dest):
    grove = {name: branches(name) for name in STANDS}
    text = json.dumps(grove, separators=(",", ":")) + "\n"
    temp = dest.with_suffix(".staging")
    temp.write_text(text, "utf8")
    temp.replace(dest)
    print("Emitter samples", {k: len(v) for k, v in grove.items()})


def flex(t, freq, bend, rng):
    # Pressure grows on the fibers, then slips on several scales. Excite
    # the same low modes with friction pulses and the noisy body of a gust.
    modulation = f.texture(t, .94, 2.91)
    root = freq * (1. + .016 * modulation + bend * np.sin(t * 2.86))
    wave = np.zeros_like(t)
    for ratio, power in ((1., .61), (1.61, .38), (2.075, .19), (3.71, .069)):
        wave += f.sine(root * ratio, t) * power
    wave *= .53 + .23 * f.texture(t, 1.73, 5.34)
    wave += f.texture(t, freq*.87, freq*2.39, 18., .37) * .466
    pulse = np.zeros_like(t)
    for i in range(3):
        at = rng.uniform(.05, .43) + i*.33
        for j in range(rng.integers(5, 16)):
            u = d.wave(rng.uniform(.06, .213))
            note = f.contact(u, rng.uniform(.68, 1.89)*freq, 1., .566)
            snap = f.texture(u, 222., 3251.) * d.env(u, .002, .005, .026)
            f.add(pulse, note + snap*.113, at, rng.uniform(.39, .98))
            at += rng.uniform(.013, .034)
    return wave*d.env(t, .168, .66, t[-1]) + pulse*.74


def canopy():
    trail = f.source("footfalls")
    gale = f.source("leeward")
    for i in range(3):
        # Leaves move first, the thicker limbs recoil a beat later.
        t = d.wave(1.817 + i*.119)
        bed = f.chop(gale, (.871, 6.647, 2.378)[i], 2.65, 1.094, .132, .31, 241., 6433.)
        body = f.texture(t, 785., 4600., 9., .387)*.27 + .326*bed[:len(t)]
        spray = np.zeros_like(t)
        for j in range(16):
            flake = f.source_hit(trail, f.LEAVES[(3*i+j) % len(f.LEAVES)],
                                 rng.uniform(.091, .264), rng.uniform(.67, 1.58), (614., 9173.))
            f.add(spray, flake, rng.uniform(.04, 1.274), rng.uniform(.143, .291))
        air = f.texture(t, 191., 476., 3., .46)
        swirl = np.sin(t*(4.68-i*.183)) * .5 + .5
        body += spray*.73 + air*.24
        body *= d.env(t, .163, .892, t[-1]) * (.53+.47*swirl)
        f.put("wood_leaf"+str(i), body, -21.7, .721)
        t = d.wave(1.956-i*.161)
        stem = flex(t, (103., 119., 136.)[i], .066, rng)
        f.put("wood_flex"+str(i), d.fade(stem, .034, .316), -21.9, .653)
    for i in range(2):
        t = d.wave(1.63+.166*i)
        rush = f.chop(gale, (2.438, 6.081)[i], 2.411, 1.127, .41, .411, 79., 3387.)
        wash = d.env(t, .419, .67, t[-1]) * rush[:len(t)]
        for j in range(36):
            u = d.wave(rng.uniform(.217, .5))
            tip = f.texture(u, 417., 7798., 21., .31) * d.env(u, .047, .053, u[-1])
            f.add(wash, tip, rng.normal(.67, .281), rng.uniform(.066, .276))
        f.put("wood_swirl"+str(i), wash, -20.87, .656)


def openings():
    # Partial chords answer the existing D/A field theme. Sparse enough
    # for the two birds to take over. The last ascent completes the line.
    endings = ([A/2, D, E, A], [D, A, C, D*2], [D/2, A/2, F, C], [D/2, A/2, D, E, A, D*2])
    for i, notes in enumerate(endings):
        duration = 3.18 if i < 3 else 4.24
        t = d.wave(duration)
        out = np.zeros((len(t), 2))
        for j, freq in enumerate(notes):
            at = (.036, .186, .584, .831, 1.098, 1.618)[j]
            u = d.wave(duration-at)
            shape = d.env(u, .226, .277, u[-1])*np.exp(-1.33*u)
            cavity = f.texture(u, 381., 1431., 4., .49)*.068*shape
            pan = np.sin(j*2.53+.417)*.31
            for ch in (0, 1):
                side = 2*ch-1
                hz = freq * (1. + side*.00097)
                stem = f.contact(u, hz, .593, 1.423, "wood")
                tine = f.contact(u, hz*2., .086, 1.643, "glass")
                breath = f.sine(hz*(1.+.00197*np.sin(23.*u)), u)
                reed = shape*(breath*.551+.128*f.sine(hz*2.001, u)) + cavity
                direct = stem + tine + reed*.744
                f.add(out[:, ch], direct, at, (1.+side*pan)*.893**j)
                scatter = d.butter(direct, 2801.)
                for k in range(6):
                    when = at+.084 + k*.103 + ch*.035 + rng.uniform(.0,.019)
                    f.add(out[:, ch], scatter, when, .144*.674**k)
        f.put("wood_air"+str(i), d.fade(out, .003, .337), -22.42, .684)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--table", type=Path, default=SOUND/"branches.json")
    parser.add_argument("--bank", type=Path, default=SOUND/"landscape"/"highwood.dat")
    parser.add_argument("--preview", type=Path)
    opt = parser.parse_args()
    f.rng = np.random.default_rng(174724)
    f.rand = f.rng.uniform
    canopy()
    openings()
    assert len(f.bank) == 12
    for key, (x, loop) in f.bank.items():
        assert not loop and not np.any(x[0]) and not np.any(x[-1])
        assert abs(x.astype(np.int32)).max() < 24300, key
        assert (x.ndim == 2) == key.startswith("wood_air"), key
    anchors(opt.table)
    f.encode(opt.bank)
    if opt.preview:
        tape = []
        for x, _ in f.bank.values():
            tape.extend([x if x.ndim == 2 else np.column_stack((x, x)), np.zeros((8203, 2), dtype="<i2")])
        wavfile.write(opt.preview, f.rate, np.concatenate(tape))


if __name__ == "__main__":
    main()

