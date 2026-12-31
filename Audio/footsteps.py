"""Soft footsteps for Bloomwild's walking animals.

Replaces the ground and sole recordings inside Godot/sound/foley.dat and
leaves every other recording byte for byte as it was. foley.py calls this
last, so a full rebuild and a quick one give the same steps.

A paw is a soft pad, not a boot. Each step is a short felt press, the ground
giving way underneath and the foot peeling off again. The ground is made of
hundreds of tiny filtered grains. Nothing here is a tuned resonator: at almost
five steps a second any pitch turns walking into a xylophone.

python3 Audio/footsteps.py
python3 Audio/footsteps.py --preview work/steps.wav
"""
from pathlib import Path
import argparse
import json
import struct

import numpy as np
from scipy import signal
from scipy.io import wavfile

bank_path = Path(__file__).resolve().parent.parent / "Godot" / "sound" / "foley.dat"
sr = 48000
rate = 24000

# count, low Hz, high Hz, grain ms, press level, body level, peel level, spread s
GROUND = {
    "grass": dict(n=150, lo=900, hi=5200, grain=(1.5, 5.), press=.60, bed=.85, peel=.50, spread=.045, level=-25.),
    "leaf": dict(n=95, lo=1100, hi=6800, grain=(.8, 3.2), press=.50, bed=1., peel=.55, spread=.050, level=-25.),
    "silt": dict(n=110, lo=260, hi=1700, grain=(4., 11.), press=.80, bed=.75, peel=.60, spread=.050, level=-24.5),
    "sand": dict(n=420, lo=1300, hi=6200, grain=(.6, 2.), press=.55, bed=.95, peel=.38, spread=.050, level=-25.5),
    "stone": dict(n=60, lo=700, hi=4200, grain=(.7, 2.4), press=.85, bed=.55, peel=.22, spread=.022, level=-25.),
    "frost": dict(n=300, lo=700, hi=4600, grain=(1., 4.), press=.62, bed=1., peel=.45, spread=.058, level=-25.),
}


def rms(x):
    return x / max(1e-9, np.sqrt(np.mean(x * x)))


def band(x, lo, hi, order=2):
    return signal.sosfiltfilt(signal.butter(order, [lo, min(hi, 11500)], "bandpass", fs=sr, output="sos"), x)


def low(x, hi, order=2):
    return signal.sosfiltfilt(signal.butter(order, hi, "lowpass", fs=sr, output="sos"), x)


def bump(n, at, rise, fall):
    """A rounded envelope. The attack is a curve, never an edge."""
    t = np.arange(n) / sr - at
    up = .5 - .5 * np.cos(np.pi * np.clip((t + rise) / rise, 0., 1.))
    return up * np.exp(-np.maximum(t, 0.) / fall)


def press(rng, n, at, hardness=0.):
    """Weight settling onto the pad: damped low noise with no single pitch."""
    x = band(rng.standard_normal(n), 95., 330. + 420. * hardness, 1)
    return rms(x * bump(n, at, .009 - .004 * hardness, .021 - .006 * hardness))


def grains(rng, n, count, lo, hi, size, at, spread):
    y = np.zeros(n)
    for _ in range(count):
        m = max(16, int(sr * rng.uniform(*size) / 1000.))
        start = int(sr * (at + rng.gamma(1.7, spread / 1.7)))
        if start + m >= n:
            continue
        # A one-pole noise puff. Broad enough that no grain has a note.
        puff = rng.standard_normal(m) * np.hanning(m)
        fc = np.exp(rng.uniform(np.log(lo), np.log(hi)))
        tilt = np.exp(-2. * np.pi * fc / sr)
        puff = signal.lfilter([1. - tilt], [1., -tilt], puff)
        y[start:start + m] += puff * rng.lognormal(0., .55) / np.sqrt(np.mean(puff**2) + 1e-12) * .1
    return rms(band(y, lo * .6, hi * 1.25))


def ground(rng, kind):
    c = GROUND[kind]
    n = int(sr * .30)
    at = .010
    toe = at + rng.uniform(.020, .030)
    lift = at + rng.uniform(.088, .112)
    hard = 1. if kind == "stone" else 0.
    x = press(rng, n, at, hard) * c["press"]
    x += press(rng, n, toe, hard) * c["press"] * .45
    x += grains(rng, n, c["n"], c["lo"], c["hi"], c["grain"], at - .006, c["spread"]) * c["bed"]
    peel = grains(rng, n, c["n"] // 2, c["lo"] * 1.2, c["hi"], c["grain"], lift, .030)
    x += peel * c["peel"] * .6
    if kind == "silt":
        x += low(rms(band(rng.standard_normal(n), 180, 900) * bump(n, lift, .03, .03)), 1100) * .35
    return x, c["level"]


def sole(rng, kind):
    n = int(sr * .20)
    if kind == "pad":
        return press(rng, n, .012) + low(press(rng, n, .030), 260) * .4, -26.
    if kind == "hoof":
        # Horn on soil: two edges landing close together, dull and dry.
        x = rms(band(rng.standard_normal(n), 380, 1500, 1) * bump(n, .005, .003, .009))
        x += .55 * rms(band(rng.standard_normal(n), 520, 1900, 1) * bump(n, .005 + rng.uniform(.012, .018), .003, .008))
        return x + .6 * press(rng, n, .008, .5), -25.5
    if kind == "nail":
        x = np.zeros(n)
        for j in range(3):
            at = .005 + j * rng.uniform(.006, .012)
            x += rms(band(rng.standard_normal(n), 1400, 4400, 1) * bump(n, at, .0015, .0035)) * .7**j
        return x, -29.
    x = grains(rng, n, 70, 1200, 5200, (2., 6.), .012, .040)
    return x * bump(n, .05, .04, .045), -28.


def finish(x, level):
    x = signal.sosfiltfilt(signal.butter(2, 85., "highpass", fs=sr, output="sos"), x)
    fade = int(sr * .05)
    x[:48] *= np.linspace(0., 1., 48)
    x[-fade:] *= .5 + .5 * np.cos(np.linspace(0., np.pi, fade))
    y = rms(signal.resample_poly(x, 1, sr // rate)) * 10. ** (level / 20.)
    # Shave rare grain peaks without squaring them.
    y = .42 * np.tanh(y / .42)
    y[0] = y[-1] = 0.
    return np.rint(y * 32767).astype("<i2")


def recordings():
    out = {}
    for j, kind in enumerate(GROUND):
        for i in range(6):
            out[kind + str(i)] = finish(*ground(np.random.default_rng([7119, j, i]), kind))
    for j, kind in enumerate(("pad", "hoof", "nail", "quill")):
        for i in range(4):
            out[kind + str(i)] = finish(*sole(np.random.default_rng([8231, j, i]), kind))
    return out


def install(path=bank_path):
    raw = path.read_bytes()
    assert raw[:4] == b"FOL3"
    width, hz, size = struct.unpack("<III", raw[4:16])
    assert hz == rate and len(raw) == 16 + width + size
    catalog = json.loads(raw[16:16 + width])
    base = 16 + width
    new = recordings()
    assert set(new) <= set(catalog)
    pos, data = 0, []
    for name, (at, length, channels, loop) in catalog.items():
        pcm = raw[base + at:base + at + length]
        if name in new:
            pcm, channels, loop = new[name].tobytes(), 1, 0
        catalog[name] = [pos, len(pcm), channels, loop]
        data.append(pcm)
        pos += len(pcm)
    header = json.dumps(catalog, separators=(",", ":")).encode("ascii")
    target = path.with_suffix(".tmp")
    target.write_bytes(b"FOL3" + struct.pack("<III", len(header), rate, pos) + header + b"".join(data))
    target.replace(path)
    print(f"{len(new)} of {len(catalog)} recordings replaced")
    return new


def preview(path, new):
    """Four seconds of walking on each surface at the in-game cadence."""
    out = []
    for kind in GROUND:
        x = np.zeros(rate * 4)
        for step in range(17):
            clip = new[kind + str(step * 5 % 6)] / 32768.
            at = int(rate * .22 * step)
            x[at:at + len(clip)] += clip * (1. if step % 2 else .78)
        out += [x, np.zeros(rate // 2)]
    x = np.concatenate(out)
    wavfile.write(path, rate, np.rint(x * .6 / np.max(abs(x)) * 32767).astype("<i2"))


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bank", type=Path, default=bank_path)
    parser.add_argument("--preview", type=Path)
    opt = parser.parse_args()
    made = install(opt.bank)
    if opt.preview:
        preview(opt.preview, made)
