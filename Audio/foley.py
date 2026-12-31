"""Build Bloomwild's additional tactile, vocal and landscape sound bank.

Python 3 + NumPy and SciPy. All sources are made here or taken from the
included original sessions. Run after design.py and resonance.py. Waveforms
use 48 kHz during synthesis and 24 kHz playback, packed with a small seek
table. The same 24 kHz notes drive the jaw and throat through phrasing.json.
No plug-ins, imported presets or online material required.

python3 Audio/foley.py
python3 Audio/foley.py --preview work/foley.wav
"""
from pathlib import Path
from math import pi, exp
import argparse
import json
import struct

import numpy as np
from scipy.io import wavfile
from scipy import signal

import design as d

root = Path(__file__).resolve().parent
out = root.parent / "Godot" / "sound" / "foley.dat"
sr = d.sr
rate = 24000
bank = {}
rng = np.random.default_rng(39532)
zero = lambda time: np.zeros(round(sr * time))
rand = rng.uniform
TAU = pi * 2
D, F, A, C, E = (293.665, 349.228, 440, 523.251, 659.255)


def normalize(x):
    return x / max(1e-7, np.sqrt(np.mean(x * x)))


def source(name):
    raw = d.load(name)
    return raw.mean(axis=1) if raw.ndim > 1 else raw


def rate_change(x, k):
    u = np.arange(0., len(x), k)
    return np.interp(u, np.arange(len(x)), x)


def chop(x, a, duration, pitch=1., attack=.002, release=.052, lo=48, hi=9850):
    y = x[round(sr * a):round(sr * (a + duration))]
    y = rate_change(y, pitch)
    y = d.band(y, lo, hi)
    return normalize(d.fade(y, attack, min(release, .42 * len(y) / sr)))


def add(x, y, at=0., volume=1.):
    if at < len(x)/sr:
        d.attach(x, y, max(0., at), volume)
    return x


def sine(f, t):
    phase = np.broadcast_to(f, t.shape)
    return np.sin((TAU / sr) * np.cumsum(phase))


def texture(t, low, high, grain=0, depth=.6):
    x = normalize(d.band(rng.standard_normal(t.shape), low, high))
    if grain:
        x *= 1 + depth * normalize(d.butter(rng.standard_normal(t.shape), grain))
    return x


def impact(duration, freq, attack=.002, sustain=.006, width=.021):
    t = d.wave(duration)
    y = sine(freq * (1 + .23 * np.exp(-124 * t)), t)
    y *= np.exp(-np.maximum(0., t - sustain) / width)
    return normalize(y * d.env(t, attack, duration * .71, duration))


def contact(t, freq, amplitude=1., stretch=1., material="wood"):
    """A struck resonator with non-integer partials and a short felt attack."""
    y = t * 0.
    if material == "wood":
        modes = [(1, .96, .064), (1.998, .261, .038),
                 (2.772, .123, .025), (4.263, .053, .018)]
    elif material == "glass":
        modes = [(1, .81, .176), (2.005, .27, .096),
                 (3.017, .18, .112), (4.557, .06, .097), (6.268, .043, .057)]
    elif material == "shell":
        modes = [(1, .65, .038), (1.513, .61, .026),
                 (2.691, .33, .014), (3.123, .281, .008), (4.274, .136, .007)]
    else:
        modes = [(1., .68, .099), (1.347, .46, .065),
                 (2.024, .22, .061), (2.791, .137, .044)]
    for ratio, weight, span in modes:
        if ratio * freq > 11000:
            continue
        y += sine(freq * ratio * (1 + .017 * np.exp(-142 * t)), t) * weight * np.exp(-t / (span * stretch))
    return y * d.env(t, .0026, t[-1] * .62, t[-1]) * amplitude


def put(name, x, level=-21., ceiling=.806, loop=0.):
    """Record one voice at a known loudness, with click-free edges."""
    assert name not in bank, name
    x = d.butter(x, 36., "highpass")
    if loop > 0.:
        n = round(loop * sr)
        assert len(x) >= 3 * n
        y = x[n:].copy()
        a = np.linspace(0., np.pi / 2, n)
        if x.ndim > 1:
            a = a[:, None]
        y[-n:] *= np.cos(a)
        y[-n:] += np.sin(a) * x[:n]
        x = y
        # Resample as one period, keeping the filter taps across the cut.
        y = signal.resample_poly(x, 1, sr // rate, axis=0, padtype="wrap")
    else:
        x = d.fade(x, .0006, min(.024, .14 * len(x) / sr))
        y = signal.resample_poly(x, 1, sr // rate, axis=0)
    y = normalize(y) * 10. ** (level / 20)
    y *= min(1., ceiling * 2.13 / np.max(abs(y)))
    y = ceiling * np.tanh(y / ceiling)
    if not loop:
        y[0] = y[-1] = 0.
    assert np.isfinite(y).all() and np.sqrt(np.mean(y*y)) > .012, name
    pcm = np.rint(y * 32767).astype("<i2")
    # Bird and marsh calls are placed into fields of silence for mixing.
    # Spare room at the end can be over a second. Trim only digital zero
    # after quantization. Keep 12 ms as an interpolation guard. Loops,
    # speech, music and events tied to animation retain their full timing.
    if not loop and name.startswith(("meadow", "marsh", "forest", "gull", "distant")):
        occupied = np.flatnonzero(np.any(pcm.reshape(len(pcm), -1) != 0, axis=1))
        pcm = pcm[:occupied[-1] + 1 + round(.012 * rate)]
    bank[name] = (pcm, bool(loop))


def interface():
    """Soft clicks have no tail. Outcomes use the same notes as the score."""
    for i in range(3):
        t = d.wave(.095 + .006 * i)
        base = [D, D * 1.007, D * .985][i]
        tick = texture(t, 1100, 4700) * d.env(t, .001, .002, .015)
        thump = texture(t, 147, 1357) * d.env(t, .0018, .0046, .042)
        body = contact(t, base * 1.5, stretch=.429)
        put("tap" + str(i), .176 * tick + .366 * thump + body, -24.3)
        click = contact(t, base * 2, stretch=.273) + .277 * tick
        put("focus" + str(i), click, -29.1)
        t = d.wave(.179)
        grab = contact(t, base, .8, .749, "wood")
        grab += texture(t, 234, 1164) * d.env(t, .002, .008, .043) * .269
        add(grab, contact(t, A, .48, .65, "shell"), .026)
        add(grab, impact(.109, 133., width=.044), .011, .18)
        put("attach" + str(i), grab, -20.9)
    signals = {
        "toggle_on":  ([(D, 0., 1.), (A, .042, .933)], .213, "wood", -24.3),
        "toggle_off": ([(A, 0., .937), (D, .042, 1.)], .215, "wood", -24.6),
        "back":       ([(F, 0., 1.), (D, .049, .84)], .176, "wood", -25.5),
        "blocked":    ([(D * .764, 0., 1.), (D * .703, .064, .711)], .215, "shell", -23.2),
        "success":    ([(A, 0., .911), (D*2, .081, .834), (A*2, .194, .51)], .637, "glass", -23.6),
        "marker":     ([(A, 0., .924), (E, .072, .79)], .375, "glass", -22.9),
        "reward":     ([(D, 0., .68), (A, .118, .62), (D*2, .234, .83),
                        (C*2, .367, .281), (A*2, .479, .535)], 1.56, "glass", -22.1),
        "answer":     ([(D, 0., .67), (A, .105, .78), (F*2, .198, .728)], .782, "glass", -21.9),
        "echo":       ([(D*2, 0., 1.), (A*2, .118, .613), (D*3, .211, .322)], .817, "glass", -18.8),
    }
    for name, (notes, duration, shell, level) in signals.items():
        t = d.wave(duration)
        y = t * 0.
        stretch = 1.63 if duration > .75 else .873 if shell == "glass" else .759
        for f, at, amp in notes:
            add(y, contact(t, f, amp, stretch, shell), at)
        y += texture(t, 421, 2900) * d.env(t, .002, .005, .026) * .135
        put(name, y, level)
    t = d.wave(.233)
    y = texture(t, 124, 1600) * d.env(t, .0017, .003, .034) * .641
    add(y, contact(t, 762, .43, .33, "shell"), .002)
    add(y, impact(.079, 181, width=.011), .002, .229)
    add(y, texture(t, 982, 3407) * d.env(t, .001, .004, .022), .071, .41)
    add(y, contact(t, 414, .336, .62, "shell"), .081)
    put("shutter", y, -22.)


LAND = ("grass", "leaf", "silt", "sand", "stone", "frost", "wade", "swim")
LIMBS = ("hoof", "nail", "pad", "scute", "quill")
LEAVES = [1.04, 2.06, 3.24, 4.53, 5.57, 6.7, 7.8, 8.89]
HITS = [10.49, 11.57, 12.64, 13.75, 14.93, 16.03, 17.22, 18.36, 19.47, 20.56, 21.72, 22.92]


def source_hit(steps, peak, span, pitch, band):
    """The first tactile contact needs to sound in the first audio buffer."""
    s = steps[round((peak-.19)*sr):round((peak+.12)*sr)]
    smooth = np.sqrt(np.convolve(s*s, np.ones(96)/96., mode="same"))
    onset = np.argmax(smooth > smooth.max() * .173)
    return chop(steps, peak-.192 + onset/sr, span, pitch,
                attack=.0012, release=.092, lo=band[0], hi=band[1])


def granules(t, count, lo, hi, split=0., width=.054, pull=1.):
    """Sliding grains after a rock impact, or water shearing through reeds."""
    y = t * 0.
    for _ in range(count):
        dur = rand(.007, .035)
        ts = d.wave(dur)
        f = rand(lo, hi)
        length = (1. + rand(-.138, .138)) + pull * rand(-.1, .198)
        bend = 1. + (length - 1.) * ts / dur
        p = sine(f * bend, ts) + .71 * rng.standard_normal(len(ts))
        p *= d.env(ts, .0014, dur * .2, dur)
        at = rand(.002, split) + min(.6, rng.exponential(width))
        add(y, p, at, rand(.3, 1.3) * exp(-.35 * at / width))
    return normalize(d.band(y, max(88., lo * .74), min(9900., hi * 1.84)))


def bubbles(t, n, start=.018, stop=.3, low=176., high=1980., lift=1.):
    y = t * 0.
    for _ in range(n):
        ts = d.wave(rand(.019, .133))
        f = exp(rand(np.log(low), np.log(high)))
        k = rand(3., 14.)
        p = sine(f * (1. + k * ts * lift), ts)
        tap = .34 * rng.standard_normal(len(ts))
        p = (p + tap) * d.env(ts, .002, .004, ts[-1]) * np.exp(-rand(11., 47.) * ts)
        at = rand(start, stop)
        add(y, p, at, (.38 + rand(.0, 1.2)) * exp(-2.7 * at))
    return normalize(d.band(y, low * .858, min(9900., high * 2.11)))


def steps():
    gait = source("footfalls")
    water = source("delta")
    for j, kind in enumerate(LAND):
        for i in range(6):
            swish = kind in ("wade", "swim")
            span = rand(.455, .637) if swish else rand(.274, .365)
            t = d.wave(span)
            p = rand(.87, 1.137)
            hit = source_hit(gait, HITS[(i+3*j) % len(HITS)], span, p, (49., 1421.))
            dry = source_hit(gait, LEAVES[(i+j) % len(LEAVES)], span, rand(.811, 1.174), (239., 8974.))
            sole = t * 0.
            add(sole, hit, .0009)
            add(sole, impact(.154, rand(64., 102.), width=rand(.023, .036)), .001, .68)
            sole = normalize(d.band(sole, 52., 1387.))
            leaf = t * 0.
            add(leaf, dry, .001)
            touch = rand(.002, .016)
            end = rand(.091, .162)
            grit = texture(t, 412, 3234, 53) * d.env(t, .006, .018, end)
            slip = texture(t, 110, 821, 37) * d.env(t, .024, .061, .24)
            bed = t * 0.
            if kind == "grass":
                add(bed, sole, .0, .89)
                add(bed, leaf, touch, .381)
                add(bed, normalize(grit), touch, .26)
                add(bed, normalize(slip), .026, .44)
                blade = texture(t, 998, 6126, 58, .84)
                add(bed, blade * d.env(t, .034, .054, .224), .047, .36)
            elif kind == "leaf":
                add(bed, sole, .0, .54)
                add(bed, leaf, touch, .87)
                add(bed, normalize(slip), .017, .231)
                add(bed, granules(t, 34, 650, 5331, .021, .045), .029, .207)
                add(bed, contact(t, rand(368., 687.), .721, .5, "shell"), rand(.05, .14), .814)
            elif kind == "silt":
                add(bed, sole, .0, .71)
                add(bed, d.butter(leaf, 1417), touch, .61)
                add(bed, normalize(slip), .024, .642)
                add(bed, bubbles(t, 14, .022, .226, 197., 787., .72), .0, .254)
                add(bed, texture(t, 213, 2630, 83) * d.env(t, .019, .042, .151), .01, .76)
                add(bed, impact(.079, rand(91., 169.), width=.024), rand(.105,.164), .31)
            elif kind == "sand":
                add(bed, sole, .0, .586)
                add(bed, d.butter(leaf, 2280.), .002, .267)
                add(bed, normalize(grit), .001, .43)
                add(bed, normalize(slip), .022, .863)
                shift = texture(t, 1824, 5661, 23) * d.env(t, .024, .053, .201)
                add(bed, shift, .032, .811)
                add(bed, granules(t, 72, 310, 2967, .019, .054), .0, .111)
            elif kind == "stone":
                add(bed, sole, .0, .789)
                add(bed, d.butter(leaf, 2814.), .003, .194)
                add(bed, contact(t, rand(317., 541.), .643, .862, "stone"), .001, .841)
                add(bed, granules(t, 19, 478, 2335, .013, .029), touch, .36)
                # Two chips tumbling away under weight, with separate decays.
                for step in [1,2]:
                    click = contact(t, rand(1103., 2391.), 1., rand(.487, 1.131), "shell")
                    add(bed, click, rand(.027, .079) * step, .428 / step)
            elif kind == "frost":
                add(bed, sole, .0, .71)
                add(bed, leaf, touch, .33)
                add(bed, granules(t, 82, 148, 1713, .031, .044), .024, .547)
                add(bed, normalize(slip), .008, .713)
                frost = sine(rand(473., 764.) * (1.+.227*np.sin(56*t)), t)
                frost *= (texture(t, 215, 813, 34) + .3) * d.env(t, .017, .036, .17)
                add(bed, frost, .013, .536)
            else:
                swim = kind == "swim"
                add(bed, sole, .0, .086 if swim else .632)
                add(bed, bubbles(t, 47 if swim else 28, .023, .433, 157., 2141., 1.319), .0, .137)
                add(bed, normalize(slip), .018, .42)
                spray = texture(t, 247, 5961, 71) * d.env(t, .018, .057, .189)
                flap = texture(t, 121, 711, 31) * d.env(t, .012, .047, .286)
                flow = chop(water, i*2.21 + .011, span + .04, .951)[:len(t)]
                flow *= d.env(t, .013, .056 if swim else .026, span * .97)
                add(bed, spray, .002, .694 if swim else .994)
                add(bed, flap, .003, 1.137)
                add(bed, flow, .008, 1.517 if swim else 1.063)
            put(kind + str(i), bed, -20.9 if not swish else -22.2)
    for j, kind in enumerate(LIMBS):
        for i in range(4):
            t = d.wave(.194 + .015 * i)
            bed = t * 0.
            if kind == "pad":
                add(bed, source_hit(gait, HITS[i+4], .284, rand(.711,.917), (36., 357.)))
                add(bed, impact(.139, rand(68., 116.), width=.043), .003, .61)
            elif kind == "hoof":
                root = rand(246., 486.)
                add(bed, contact(t, root, stretch=.438), .0)
                add(bed, contact(t, root*1.37, stretch=.418, material="shell"), rand(.011,.026))
                add(bed, impact(.106, rand(128., 224.), width=.026), .0, .237)
                add(bed, texture(t, 752., 3018.)*d.env(t,.001,.004,.029), .0, .481)
            elif kind == "nail":
                for j in range(3):
                    k = contact(t, rand(527., 1351.), stretch=rand(.33, .68), material="shell")
                    add(bed, k, j * rand(.012,.033), .641 ** j)
                add(bed, texture(t,1748.,4821.,37)*d.env(t,.002,.004,.064), .0, .398)
                add(bed, granules(t, 31, 741, 1867, .009,.051), .004, .16)
            elif kind == "scute":
                snap = source_hit(gait, LEAVES[i], .217, .694, (265., 3908.))
                add(bed, snap, .0, .142)
                for j in range(3):
                    k = contact(t, rand(273., 572.), stretch=rand(.5,.83), material="shell")
                    add(bed, k, j * rand(.019,.057))
            else:
                wing = texture(t, 571., 4701., 38) * d.env(t,.038,.067,.206)
                add(bed, wing, .0)
                add(bed, granules(t, 29, 470, 3217, .021, .078), .0, .197)
            put(kind+str(i), bed, -23.5 if kind in ("nail","quill") else -21.7)


# Each row gives a short section of the animal's own register, a formant
# pair, spectral tilt, voiced texture and vibrato. The three answer pitches,
# contours and durations always mean the same gesture, even across species.
VOICES = {
    "stone": (.314, 620., 1234., .761, .594, 5.7),
    "hollow": (.447, 567., 917., 1.36, .524, 6.7),
    "horn": (.844, 811., 1264., .673, .46, 7.6),
    "reed": (.125, 1379., 2331., 1.177, .51, 7.8),
    "hawk": (.364, 1381., 3687., .913, .712, 8.3),
    "tide": (.357, 771., 1814., .871, .739, 4.6),
    "click": (.168, 1971., 3788., .91, .863, 9.3),
    "snarl": (.724, 837., 1645., .794, .871, 5.3),
    "trumpet": (.248, 1089., 2214., .558, .671, 6.4),
    "titan": (.568, 421., 893., .64, .862, 4.7),
    "air": (.173, 937., 2548., 1.063, .752, 8.1),
    "rattle": (.326, 1721., 3271., 1.179, .985, 7.7),
    "purr": (.267, 688., 1483., .96, .642, 5.3)
}


def pipe(t, f, formant, tilt, richness=1.):
    # An excitation passing through a pair of resonant cavities.
    y = t * 0.
    for i in range(1, 13):
        frequency = f * i
        m = np.exp(-.5 * ((frequency - formant[0]) / (.24 * formant[0]))**2)
        n = np.exp(-.5 * ((frequency - formant[1]) / (.136 * formant[1]))**2)
        breath = 1 + .029 * np.sin((75 + .7*i)*t + .16*i)
        component = sine(frequency * (1 + 4e-5*i*i), t) * breath
        y += component * (1.11 if i == 1 else (m + .71*n + .019) / i**tilt * richness)
    return normalize(y)


# Chirp, Trill, Hum. Each pair is a source offset and starting speed
# within the species recording. Keep the physical throat of a large
# animal and the quick bill of a small one while matching the lead key.
SYLLABLES={
    "stone":   ((.743,1.248),(.898,.981),(.362,.825)),
    "hollow":  ((.945,1.314),(.931,1.014),(.162,1.234)),
    "horn":    ((.632,1.432),(.664,1.087),(1.123,.88)),
    "reed":    ((.527,1.043),(.631,.816),(.703,.741)),
    "hawk":    ((.168,.902),(.384,.684),(.621,.721)),
    "tide":    ((.222,.734),(.538,.834),(.582,1.093)),
    "click":   ((.25,.877),(.116,.781),(.571,.824)),
    "snarl":   ((.74,1.294),(.896,.982),(.217,.867)),
    "trumpet": ((.144,1.338),(.328,1.032),(.721,1.147)),
    "titan":   ((.428,1.203),(.506,.974),(1.183,.881)),
    "air":     ((.223,1.281),(.222,.921),(.17,.81)),
    "rattle":  ((.093,1.071),(.267,1.043),(.621,.852)),
    "purr":    ((.593,1.211),(.174,.929),(.927,1.182)),
}


def phonation(original, k, key, t, bend, weight, core, lower, level, wind):
    # Shorten and bend recorded calls as the neck moves. Local pressure
    # transients survive this resampling. In particular, keep the dry
    # click ahead of a reed whistle, and the aspiration in a chest growl.
    offset, rate = SYLLABLES[k][key]
    n = rate*(.37+.63*bend)
    u = t/t[-1]
    n *= 1.024-.052*d.smooth(u,.035,.84)
    cursor = offset*sr+np.cumsum(n)
    assert cursor[-1]<len(original)
    animal = np.interp(cursor,np.arange(len(original)),original)
    large = k in ("titan","stone","snarl","purr")
    thin = k in ("reed","hawk","air")
    brittle = k in ("click","rattle","tide")
    animal = d.band(animal,72. if large else 124.,8967. if brittle else 6481.)
    pressure = np.sqrt(np.maximum(.00001,d.butter(animal*animal,23.)))
    animal = normalize(animal/np.maximum(.41*np.mean(pressure),pressure)**.547)
    flicker = (.911+.243*np.sin(TAU*(19.+3.*key)*t+.64*np.sin(TAU*t*11.1))) if large else 1.
    if large: lower=lower*flicker
    if brittle: wind=wind*.66
    air = normalize(d.band(animal,1397,7177))
    color = 1.18*weight*(.914 if large else .923 if thin else .746 if brittle else .947)
    if thin:
        animal=d.butter(animal,4531.)
        color*=.941
    # Inhale first. The player can hear the animal before it settles
    # onto the note. Let the last few grains trail off through the mouth.
    a = d.env(u,.041,.277,.973)
    grain = animal*color*(.91+.28*np.sin(2*np.pi*u+.81))
    # The chest supports the pitched core. Pressure in the actual call
    # varies its colour and breaks up straight, electronic-sounding notes.
    swell=np.interp(u,[0.,.073,.19,.516,.791,1.],[.034,.766,1.,.911,.624,.179])
    power=pressure/np.percentile(pressure,89.)
    pressure=np.clip(.653+.325*power,.56,1.28)
    acoustic = (core*.823+lower*.917)*pressure
    if thin:acoustic=acoustic+.147*d.butter(core,1443.)
    if large:acoustic+=.132*d.butter(lower,597.)
    acoustic*=swell**.25
    voiced = acoustic*(.683+.321*d.smooth(t,.011,.064))
    y=(voiced+.796*grain+1.184*wind)*level
    y+=(.112*grain+.083*air)*a
    if large:y*=.947
    chest=normalize(d.butter(animal,1813.))
    y+=.253*chest*d.env(t,.004,.019,.107)
    # Breath emerges from either a bill, a wide lung, or damp cartilage.
    airbed=d.band(animal,657. if thin else 217.,2741. if brittle else 2163.)
    shush=.456*normalize(airbed)+normalize(wind)
    y+=shush*(.211*d.env(t,.011,.027,.11)+.071*d.env(u,.61,.77,.981))
    # A narrow harmonic following the natural contour of the leading
    # whistle underpins a rough or unvoiced mouth (clicks and rattles).
    if brittle or k in ("titan","snarl","air"):
        y+=.579*normalize(d.butter(core,1243.))*level
    if k in ("reed","rattle","click"):
        cut = .109 if k=="reed" else .187
        percussive=chop(original,cut,.105,1.+.062*key,.002,.062,263,6483)
        add(y,percussive,.003,.241 if key==0 else .154)
    return y


def songs():
    for k, (_, form1, form2, tilt, grain, tremolo) in VOICES.items():
        rate0, x = wavfile.read(root.parent / "Godot" / "sound" / "effects" / ("v_" + k + ".wav"))
        assert rate0 == sr and x.ndim == 1
        original = x.astype(float) / 32768.
        for key in [0, 1, 2]:
            t = d.wave([.39, .414, .431][key])
            a = t / t[-1]
            pitch = [2*D, A, D][key]
            vibrato = .022 * np.sin(TAU*t*tremolo) * d.smooth(t, .057, .203)
            breath = texture(t, 387., 6100., 41.) * (.073 + .13*np.exp(-31*t))
            if key == 0:
                articulation = 1 + .096*np.exp(-((t-.117)/.067)**2) - .225*d.smooth(a,.493,.986)
                level = d.env(a,.066,.364,.972) * (.91 + .087*np.sin(79*t))
                level *= 1. - .246*np.exp(-((t-.221)/.046)**2)
                power = .26
            elif key == 1:
                articulation = 1. + .029*np.sin(TAU*(14.8*t+3.1*t*t)+.231*np.sin(TAU*8.3*t)) - .041*d.smooth(a,.774,.981)
                level = d.env(a,.041,.716,.967) * (.824 + .166*np.sin(TAU*(14.3*t+3.1*t*t)))
                power = .38
            else:
                articulation = .793 + .236*d.smooth(a,.011,.29) - .122*d.smooth(a,.563,.947)
                level = d.env(a,.154,.647,1.) * (.94 + .06*np.sin(TAU*6*t))
                power = .58
            f = pitch * (articulation - .177*np.exp(-45*t) + vibrato)
            note = pipe(t, f, (form1,form2), tilt, 1.164)
            throat = pipe(t, .501*f, (form1*.839,form2), tilt, .721)
            if k in ("click", "rattle"):
                onset = granules(t, 17, 1000, 4727, .129,.058)
                breath += .2 * onset
            if k in ("tide","trumpet"):
                breath += .22 * bubbles(t, 13, .021, .302, 149.,1613.,1.)
            if k in ("stone", "purr", "snarl", "titan"):
                power *= 1.382
                throat *= .86 + .171*np.sin(TAU*(15.2 + 2*tremolo)*t)
            if k in ("reed","hawk","air"):
                power *= .54
            y = phonation(original,k,key,t,f/pitch,grain,note,throat*power,level,breath)
            tail = zero(.617)
            add(tail, y)
            add(tail, d.butter(y, 3481), .042, .137)
            for sec,g in ((.073,.139),(.098,.108),(.138,.087),(.15,.076),(.194,.041)):
                add(tail,d.butter(y,1907.),sec,g)
            put("song_" + k + str(key), tail, -20.249)
    # The memorial bloom in the grove has no animal throat.
    for key in range(3):
        t = d.wave(.484)
        freq = [2*D, A, D][key]
        voice = contact(t, freq, .831, 1.28, "glass")
        add(voice, contact(t, freq/2, .68, 1.47, "wood"), .037)
        if key == 1:
            voice *= .64 + .36*np.sin(TAU*17*t)
        if key == 0:
            add(voice, contact(t,freq*1.127,.34,.79,"shell"), .105)
        put("song_grove"+str(key), voice, -18.7)


def animal_motion():
    # No song notes in these layers. Only air, body and short exhalations.
    ash = source("voice_ash")
    hunter = source("ravager")
    granite = source("voice_granite")
    chitin = source("voice_chitin")
    sea = source("voice_tide")
    flight = source("voice_wing")
    steps = source("footfalls")
    for i in range(4):
        span = rand(.461,.639)
        t = d.wave(span)
        air = texture(t, 189, 2753, 33, .34) * d.env(t, .053,.084,span)
        thick = texture(t, 118, 752, 19) * d.env(t, .041,.137,span*.94)
        throat = chop(ash, 6.738+.127*i, span, rand(.886,1.177), .036,.122,63,3180)
        husky = chop(granite, 1.141+.106*i, span, 1.126, .031,.169,80,1982)
        add(air, throat, .061,.337)
        add(air, husky, .0,.172)
        put("exhale"+str(i), air + .61*thick, -20.1)
        t = d.wave(rand(.427,.578))
        air = texture(t, 211,1504,17) * d.env(t, .117, .174, t[-1]*.93)
        air += .477 * texture(t, 919, 3817, 29) * d.env(t, .057, .092,t[-1]*.853)
        add(air, chop(hunter, 16.467+i*.203, .589, 1.173, .127,.191), .009, .239)
        put("inhale"+str(i), air, -21.2)
        t = d.wave(.287)
        air = texture(t, 132,1234,61) * d.env(t, .003, .027, .139)
        air += .264*texture(t, 1013, 4841) * d.env(t,.006,.069, t[-1])
        add(air, impact(.148, rand(71.,141.), width=.039), .011, .581)
        add(air, impact(.041, rand(257.,511.), width=.013), .0, .413)
        add(air, source_hit(steps, HITS[2*i], .337, 1.093, (111.,691.)), .02, .381)
        add(air, granules(t, 13, 780, 2727,.018, .037), .014,.217)
        put("strike"+str(i), air, -18.4)
        t = d.wave(.433)
        for kind in ("beak","clamp","slice","tear","slurp"):
            air = texture(t, 243, 2676, 76) * d.env(t, .013, .067, .339)
            if kind == "beak":
                add(air, contact(t,rand(581.,1177.),1.31,1.17,"shell"))
                add(air, chop(chitin,.468+.369*i,.174,1.1,lo=467),.034,.417)
            elif kind == "clamp":
                add(air, chop(chitin,.101+.476*i,.337,.843,lo=228),.0,.68)
                add(air, impact(.086,rand(103.,186.)),.007,.476)
                add(air, granules(t,14,713,3111,.024,.053),.017,.389)
            elif kind == "slice":
                add(air, chop(hunter,.034+.103*i,.512,1.173,.003,.086),.006,.792)
                add(air, chop(ash,6.87+.15*i,.278,1.143,lo=190),.019,.448)
                add(air, impact(.152,rand(96.,198.)),.0,.421)
            elif kind == "tear":
                add(air, granules(t,32,376,3417,.016,.063),.007,.48)
                add(air, chop(ash,6.721+.078*i,.414,.848,lo=71),.006,.533)
                add(air, bubbles(t,29,.025,.311,130.,671.,.647),.009,.336)
            elif kind == "slurp":
                add(air, chop(sea,.284+.209*i,.568,1.37),.0,.774)
                add(air, bubbles(t,14,.033,.304,173.,764.,.714),.021,.377)
            put(kind+str(i),air,-20.8)
        t = d.wave(.661)
        wing = texture(t,48,169,23) * d.env(t,.088,.112,.277)
        wing += texture(t,188,881,33) * d.env(t,.061,.144,.524)
        wing += .374*texture(t,1136,5917,31)*d.env(t,.019,.064,.484)
        add(wing, chop(hunter,7.56+.092*i,.69,1.343,lo=67,hi=2104),.027,.334)
        add(wing, granules(t,31,630,3417,.076,.114),.0,.159)
        put("wing"+str(i),wing,-20.6)
        t = d.wave(.588)
        fruit = texture(t,165.,1171.,63)*d.env(t,.005,.013,.139)
        fruit += .571*texture(t,987.,7134.,108)*d.env(t,.005,.027,.168)
        for j in range(3):
            f = rand(90.,266.)
            add(fruit, impact(.087,f),j*.127,.48/(j+1))
            add(fruit, granules(t,17,344,2947,.007,.047),j*.127,.32/(j+1))
        add(fruit,bubbles(t,19,.024,.313,296.,1181.),.058,.249)
        put("fruit"+str(i),fruit,-21.2)
    # A double beat, much softer than an incoming attack.
    t = d.wave(.693)
    pulse = impact(.139,71,width=.032) + .4*impact(.139,149,width=.013)
    bed = texture(t, 68, 190)*d.env(t,.041,.059,.362)*.137
    add(bed,pulse,0.,1.)
    add(bed,rate_change(pulse,1.124),.169,.64)
    put("pulse",bed,-20.1)


def loop_pair(name, seconds, channel):
    t = d.wave(seconds + 1.216)
    pair = np.stack([channel(t, i) for i in range(2)], axis=1)
    put(name, pair, -21.6, loop=1.216)


def biomes():
    raw = source("delta")
    def coast(t, i):
        # Long breaking waves and a lighter shoal scattering on the return.
        breaking = np.maximum(0., np.sin(t*.917 + i*.273) + .357*np.sin(t*1.674+i*.741))**1.67
        tide = .641 + .256*np.sin(t*1.421 - .645 + i*.279) + .166*np.sin(3.117*t+.486)
        surge = texture(t, 47, 442, 7) * (.43 + .39*tide + .476*breaking)
        surge += texture(t, 471, 1994, 17, .451)*(.15 + .641*breaking)
        surge += texture(t, 1724, 8216, 31, .281)*(.19 + .526*tide)
        tidewater = chop(raw, 1.45+i*7.139, t[-1], 1., .121, .394, 167,8304)
        add(surge, tidewater, .0, .786)
        return surge
    loop_pair("surf", 11.437, coast)
    def crown(t, i):
        canopy = (.63 + .313*np.sin(t*1.18+.324*i)+.163*np.sin(t*1.931+i*.163))**2
        wind = texture(t,79,381,7,.28)*(.526+.219*canopy)
        leaves = texture(t,943,5184,20,.316)*(.21+.681*canopy)
        for _ in range(34):
            ts = d.wave(rand(.182,.873))
            swirl = texture(ts,1371,7763,28,.564) * d.env(ts,ts[-1]*.32,ts[-1]*.49,ts[-1])
            add(wind, swirl, rand(.0,t[-1]),rand(.118,.533))
        return wind + leaves + .333 * texture(t,316,1451,18)
    loop_pair("boughs", 9.247, crown)
    def rush(t,i):
        bend = .594 + .21*np.sin(1.217*t+.328*i)+.17*np.sin(2.652*t-.671*i)
        movement = texture(t,113,557,23,.39) * bend
        movement += texture(t,632,2614,16,.39)*(.15 + .663*bend)
        gust = texture(t,84,236,7,.33)*(.63 + .34*np.sin(1.186*t))
        for f in [341.,541.,636.]:
            air = texture(t,f,f+22,41,.237)
            gust += air*(.584+.416*np.sin(t*(.754+.63*f/441.)+i))*.113
        return .636*gust + movement
    loop_pair("slipstream", 7.339, rush)
    t = d.wave(9.663)
    gas = texture(t,59,237,14)*(.73+.26*np.sin(2.21*t))
    gas += .588*texture(t,881,2314,21)
    gas += .264*texture(t,129,2121,18)
    for j in range(29):
        ts = d.wave(rand(.075, .461))
        hiss = texture(ts, 2181, 7312, 57)*d.env(ts,.011,.062,ts[-1])
        add(gas,hiss,rand(.0,t[-1]),rand(.357,1.174))
        add(gas,impact(.216,rand(54.,173.),width=rand(.024,.091)),rand(.0,t[-1]),rand(.036,.43))
    put("vent",gas,-20.4,loop=1.329)


def spots():
    birds = source("songbirds")
    pine = source("voice_forest")
    tide = source("voice_tide")
    crown = source("voice_wing")
    bill = source("voice_reed")
    water = source("delta")
    wood = source("footfalls")
    wing = source("voice_chitin")
    for i in range(4):
        # Small passing details appear independently of the stereo beds.
        low = i % 2
        distant = zero(rand(1.683, 2.711))
        y = chop(birds, [1., 13.401, 19.51, 14.984][i], rand(.761,1.391),
                 [.786,.983,.758,1.179][i], .012,.089)
        add(distant,y,.0)
        add(distant,rate_change(y,rand(.846,1.182)),rand(.271,.911),.448)
        put("meadow"+str(i), distant, -21.2)
        y = chop(pine, [1.141, .351, 2.16, .804][i], [.37, .93, .74, .61][i],
                 [.713,.673,.819,.926][i],.019,.134)
        v = chop(bill,.246+i*.332,.556,1.06,.024,.119)
        woodwind = zero(rand(1.729,2.897))
        add(woodwind, y)
        add(woodwind, rate_change(y,rand(.861,1.164)),.303,.319)
        add(woodwind, v, rand(.891,1.774),.446)
        put("forest"+str(i), woodwind, -21.)
        y = chop(tide, [.473,.737,2.934,3.171][i], .517,rand(.624,1.24),.037,.123)
        swamp = zero(rand(1.67,2.404))
        for j in range(3):
            add(swamp, rate_change(y,rand(.94,1.06)), j*rand(.171,.63),.631**j)
        add(swamp, bubbles(d.wave(1.411),27,.016,1.21,136.,1474.),.023,.179)
        put("marsh"+str(i),swamp,-20.8)
        distant = zero(rand(1.793,2.973))
        y = chop(crown, [.426,.843,1.294,2.427][i],.991,rand(.68,1.223),.057,.209,452,7390)
        add(distant,y)
        add(distant, rate_change(d.butter(y,3710),.79),rand(.332,.93),.519)
        put("gull"+str(i),distant,-22.3)
        t = d.wave(rand(1.819,3.121))
        insects = t*0.
        # Modulate against the same pressure front so nearby colonies
        # sound like a chorus even if a rhythm has no repeating period.
        for j in range(3):
            f = rand(1013.,2961.)
            mod = texture(t, f-133, f+273)
            buzz = sine(f + 61*np.sin(218*t) + 91*np.sin(17.59*t),t)
            pulse = np.maximum(0.,np.sin(t*rand(39.,83.)+j*.318))**1.77
            chorus = (.61+.39*np.sin(t*rand(7.,14.)+j*.377))**1.76
            insects += (buzz*.52+mod*.69)*pulse*chorus
        add(insects,chop(wing,.643+i*.411,.567,1.39,lo=1178),.146,.133)
        put("insects"+str(i),insects*d.env(t,.11,t[-1]-.51,t[-1]),-24.6)
        t = d.wave(rand(1.389,2.526))
        creak = texture(t,117,316,34)*.343
        f = rand(139.,268.)
        bend = f + 26*np.sin(5.617*t) + 7*np.sin(29.631*t) + 5*np.sin(117.817*t)
        body = sine(bend,t)+.337*sine(2.01*bend,t)
        creak += body * texture(t,61,131,11)*(.412+.295*np.sin(11*t))
        for j in range(9):
            snap = source_hit(wood,LEAVES[(i+j)%len(LEAVES)], .29, rand(.491,.87), (111.,2993.))
            add(creak, snap, rand(.047,t[-1]), rand(.074,.313))
        put("creak"+str(i),creak*d.env(t,.236,t[-1]-.427,t[-1]),-21.7)
        t = d.wave(rand(1.412,2.337))
        slide = t*0.
        for j in range(17):
            snap = contact(t,rand(151.,1367.),rand(.41,1.05),rand(.43,1.63),"stone")
            add(slide,snap,rand(.006,t[-1]*.84))
        add(slide, granules(t,87,214,2147,.239,.419), .044, .084)
        add(slide, texture(t,38,216,19)*d.env(t,.133,.271,t[-1]),.0,.191)
        put("scree"+str(i),slide,-21.3)
        t = d.wave(rand(2.5,3.171))
        rush = texture(t,73,332,9)*.677
        for z in [216.,383.,519.]:
            rush += .327*texture(t,z,z+11.,33,.276)
        rush += .127*texture(t,1051,5319)
        put("howl"+str(i),rush*d.env(t,.731,t[-1]*.45,t[-1]),-21.8)
        t = d.wave(rand(1.32,1.79))
        drops = bubbles(t,19,.013,1.2,417.,1374.,1.171)
        add(drops,chop(water,i*2.31,1.74,1.08),.003,.761)
        put("drops"+str(i),drops*d.env(t,.036,t[-1]-.351,t[-1]),-22.2)
        t = d.wave(rand(.781,1.216))
        frond = texture(t,418.,6616.,37) * d.env(t,.137,.222,t[-1])
        for j in range(4):
            snap = source_hit(wood,LEAVES[(i+j)%len(LEAVES)], .39, rand(.869,1.211), (314.,7391.))
            add(frond, snap, rand(.047,t[-1]-.183),rand(.098,.536))
        put("brush"+str(i),frond,-22.6)


def confrontation():
    earth = source("footfalls")
    clatter = source("voice_chitin")
    swell = source("voice_ash")
    shore = source("delta")
    beast = source("voice_colossus")
    # A charge starts with a paw scraping stone. A shockwave starts with a
    # sharp inhale. Both end just before the visible commitment to a strike.
    t = d.wave(.749)
    drag = t*0.
    for j in range(4):
        add(drag,source_hit(earth,LEAVES[j],.278,rand(.47,.83),(226,3961)),.158*j,.81**j)
    add(drag, granules(t,61,382,3861,.071,.148),.021,.311)
    add(drag, source_hit(earth,HITS[5],.45,.731,(68,368)),.037,1.23)
    put("scrape",drag,-18.9)
    t = d.wave(.817)
    pressure = texture(t,144.,358.,23)*d.env(t,.12,.377,.773)
    pressure += .618*texture(t,295.,1821.,31)*d.env(t,.317,.617,.794)
    add(pressure, chop(swell,6.773, .836,1.17),.133,.73)
    add(pressure, chop(clatter,.69,.537,.934),.003,.288)
    put("intake",pressure,-19.1)
    t = d.wave(1.761)
    roll = texture(t,41.,116.,14,.46)*d.env(t,.044,.179,1.592)
    roll += .447*texture(t,117.,417.,33,.284)*d.env(t,.014,.054,.971)
    for j, f in enumerate((51.,67.,106.)):
        add(roll,impact(.743,f,width=.299),j*.076,.389)
    add(roll,source_hit(earth,HITS[3],.62,.531,(41,1104)),0.,.437)
    add(roll,granules(t,137,131.,2217.,.273,.223),0.,.137)
    put("crush",roll,-17.8)
    t = d.wave(2.287)
    water = texture(t,71.,273.,9)*d.env(t,.029,.128,1.632)
    water += texture(t,237.,4217.,59)*d.env(t,.076,.177,.824)
    add(water,bubbles(t,176,.119,1.854,128.,1764.),.021,.251)
    add(water,chop(shore,7.931,1.713,.659,.019,.621),.086,.613)
    put("breaker",water,-19.2)
    # Long calls need a fast contact layer, otherwise they miss the on-screen
    # attack. Keep sub-bass above 40 Hz so the cue also reads on laptop speakers.
    t = d.wave(1.387)
    bark = texture(t,82.,591.,17)*d.env(t,.047,.271,1.158)
    add(bark, chop(beast, .213,1.719,1.431,.003,.181), .0,.943)
    put("boss",bark,-18.1)
    t = d.wave(.299)
    left = texture(t,59.,497.,21)*d.env(t,.037,.053,.236)
    left += .417*texture(t,491.,2714.,.0)*d.env(t,.025,.063,t[-1])
    put("rush",left,-20.2)
    t = d.wave(.511)
    stones = granules(t,117,341.,3771.,.191,.149)
    add(stones, source_hit(earth,HITS[8],.531,.813,(61.,683.)),.006,.787)
    put("ready",stones,-20.7)
    for i in range(3):
        t = d.wave(rand(3.471,5.371))
        storm = texture(t,34.,127.,5)*d.env(t,.351,.577,t[-1]-.24)
        storm += .131*texture(t,221.,1426.,11)*d.env(t,.131,.314,1.18)
        for j in range(7):
            burst = texture(t,43.,224.,8)*d.env(t,.027,.096,rand(.461,1.873))
            add(storm,burst,rand(.071,2.19),rand(.257,1.271))
        add(storm, texture(t,436.,4574.,14)*d.env(t,.008,.029,.341),.0,.27)
        put("distant"+str(i),storm,-20.3)



def phrases():
    """A family melody gains a phrase on every rank. Pitched percussion and
    breathed overtones leave the midrange available for the orchestral cue."""
    g, b = 391.995, 493.883
    family = {
        "adapt":   ([D, A, D*2],                  .109,.673),
        "discover":([A, E],                       .104,.578),
        "burrow":  ([A*.5, D, E],                 .117,.614),
        "nest":    ([D, E, D, A],                 .144,.806),
        "travel":  ([A*.5,D,A],                   .163,.853),
        "clear":   ([A*.5,D,E,A],                 .161,.863),
        "rank2":   ([D,A,D*2],                    .174,1.186),
        "rank3":   ([D,A,D*2,E],                  .171,1.216),
        "rank4":   ([D,A,D*2,E,A*2],              .165,1.254),
        "rank5":   ([D,A,D*2,E,A*2,b*2],          .156,1.368),
        "rank6":   ([D,A,D*2,E,A*2,b*2,D*4],      .154,1.658),
        "kin":     ([E,D*2,A,E],                  .141,.931),
        "dawn":    ([A,D*2,E],                    .253,1.137),
        "hunt":    ([A*.5,D,A],                   .124,.784),
    }
    for name,(phrase,beat,tail) in family.items():
        rank=name.startswith("rank")
        n=int(name[-1]) if rank else 1
        length=tail+beat*(len(phrase)-1)
        stereo=np.zeros((round(sr*length),2))
        for chan in (0,1):
            out=stereo[:,chan]
            for j,freq in enumerate(phrase):
                t=d.wave(tail)
                freq*=1+(.0014 if chan==0 else -.0014)
                position=beat*j+(0 if not chan else .002+rand(.001,.011))
                spread=.84+.16*np.cos(j*2.17+chan*pi)
                # Hammered reed, quiet resonating air and pitchless mallet.
                strike=contact(t,freq,.81,1.28,"wood")
                body=contact(t,freq*.5,.441,2.19,"glass")
                tine=contact(t,freq,.398,1.51,"glass")
                noise=texture(t,1254.,5181.,.0)*d.env(t,.002,.005,.039)*.052
                pluck=(strike+body+tine+noise)*spread
                add(out,pluck,position,.855**j)
                add(out,d.butter(pluck,3410.),position+.064+chan*.018,.079)
            if rank or name in ("kin","dawn","travel","clear","nest"):
                t=d.wave(length)
                for i,note in enumerate([D*.5,A*.5,E*.5][:min(3,n)]):
                    f=note*(1.+rand(-.002,.002)+.0023*np.sin(t*21.+chan*.611))
                    harmonic=sine(f,t)+.35*sine(2.013*f,t)+.171*sine(3.001*f,t)
                    body=d.env(t,.37+.061*i,.46+.056*i,t[-1])
                    body*=.89+.051*np.sin(32*t+chan*1.724)
                    out+=harmonic*body*(.092 if rank else .057)*(.844**i)
                if rank:
                    air=texture(t,156.,1137.,14,.37)*d.env(t,.163,.237,.681)
                    out+=air*.031
                    add(out,impact(.367,73.4,width=.075),.006,.067)
        put(name,stereo,-22.42 if rank else -23.59)
    # A race alternates colours but climbs musically instead of adding a
    # fixed percentage to the pitch of each successive ring.
    for i,freq in enumerate((D,E/2,g,A,D*2,E,g*2,A*2,D*4)):
        t=d.wave(.487)
        tine=contact(t,freq,.88,.81,"glass")+contact(t,freq*.5,.641,1.14,"wood")
        gust=texture(t,214,1281,23)*d.env(t,.026,.048,.193)*.132
        put("gate"+str(i),tine+gust,-21.1)
    for i in range(3):
        t=d.wave(.278)
        f=(A*.5,D,A)[i]
        mallet=contact(t,f,.684,1.32,"wood")+contact(t,D*.5,.593,1.27,"shell")
        add(mallet,impact(.161,96.+11.*i,width=.048),.01,.111)
        put("count"+str(i),mallet,-21.44)
    t=d.wave(.741)
    rush=texture(t,107.,741.,17)*d.env(t,.067,.103,.373)
    for i,f in enumerate((A,D*2,A*2)):
        add(rush,contact(t,f,1.271,1.37,"glass"),.042*i)
    put("go",rush,-21.3)
    # UI and progression have separate clocks. The result of applying a
    # change should still read if it is the last sound to arrive that frame.
    t=d.wave(.293)
    latch=contact(t,A*.5,.63,1.43,"shell")
    add(latch,contact(t,D,.521,.95,"wood"),.083)
    add(latch,texture(t,671,2989)*d.env(t,.007,.011,.041),.0,.211)
    put("part_latch",latch,-22.8)
    t=d.wave(.661)
    # A narrow stereo ping doubles as the mapped destination earcon.
    dry=contact(t,A,.733,1.03,"glass")
    add(dry,contact(t,E,.472,1.08,"glass"),.123)
    put("map_ping",dry,-23.6)



def workshop():
    """Short, contiguous friction textures. The game spaces these by the
    actual distance travelled with the pointer. A quiet hand is silent."""
    skin=source("voice_granite")
    scales=source("voice_chitin")
    feet=source("footfalls")
    for j in range(4):
        t=d.wave(.122+.008*j)
        press=texture(t,191.,1433.,61.)*d.env(t,.003,.011,.083)
        press+=.136*texture(t,1397.,4119.)*d.env(t,.001,.003,.018)
        add(press,impact(.081,173.+9*j,width=.023),.0,.341)
        add(press,contact(t,362.+36*j,.221,.651,"wood"),.007)
        put("finger"+str(j),press,-23.8)
        t=d.wave(.239+.026*j)
        grain=texture(t,897.,4772.,41.,.41)*.341
        grain+=texture(t,324.,1421.,23.,.37)*.247
        grain+=texture(t,3886.,7114.,73.,.47)*.116
        # Hair against parchment. Finer, sparser grains at the end.
        grain+=.091*granules(t,86,1153.,6192.,.129,.031)
        grain*=d.env(t,.021,.066,t[-1])
        put("bristle"+str(j),grain,-23.8)
        t=d.wave(.261+.019*j)
        feel=texture(t,181.,536.,22.,.41)
        feel+=.41*texture(t,814.,1367.,37.,.28)
        feel+=.12*texture(t,1016.,3512.,67.,.37)
        feel*=d.env(t,.017,.061,t[-1])
        add(feel,chop(skin,1.34+.129*j,.258,rand(.711,.932),.015,.112,119.,1083.),.023,.132)
        for k in range(4):
            f=257.+rand(-37,93)+k*13
            add(feel,contact(t,f,rand(.071,.277),.29,"shell"),rand(.009,.139))
        put("bend"+str(j),feel,-22.7)
        t=d.wave(.358+.018*j)
        grow=texture(t,97.,278.,17.,.47)
        grow+=.246*texture(t,419.,1634.,27.,.4)
        grow*=d.env(t,.044,.139,t[-1])
        add(grow,chop(scales,.611+j*.197,.342,.931,.064,.22,179.,1821.),.012,.136)
        for k in range(3):
            add(grow,contact(t,(147.,196.,220.)[k],.172,.38,"wood"),.024+.036*k)
        put("mature"+str(j),grow,-23.1)
        # Contacts in the gait viewer have no grass, grit or leaf layer.
        t=d.wave(.247+.009*j)
        leather=texture(t,174.,671.,47.,.288)*d.env(t,.003,.014,.127)
        leather+=.336*texture(t,961.,2134.,61.,.217)*d.env(t,.008,.014,.089)
        add(leather,source_hit(feet,HITS[4+j],.216,rand(.761,.912),(72,892)),.001,.47)
        add(leather,impact(.16,92.+j*8,width=.029),.0,.477)
        add(leather,granules(t,32,224.,1291.,.026,.019),.018,.022)
        put("platform"+str(j),leather,-21.3)
    t=d.wave(.613)
    fold=.871*texture(t,137.,461.,13.,.21)+.19*texture(t,673.,2136.,21.,.29)
    fold+=.141*texture(t,2313.,5013.,47.,.26)
    fold*=d.env(t,.057,.116,t[-1])
    add(fold,contact(t,147.,.259,.612,"wood"),.191)
    put("fold",fold,-22.8)


def reactions():
    """Retain the animal's recorded throat, even in short action sounds.
    Every head has an alarm, an acknowledgement and a strained exhalation.
    Keep these more percussive than the long, jaw-driven contact calls."""
    ash=source("voice_ash")
    warn=source("ravager")
    chitin=source("voice_chitin")
    for k,(point,_,_,_,_,wobble) in VOICES.items():
        hz,stem=wavfile.read(root.parent/"Godot"/"sound"/"effects"/("v_"+k+".wav"))
        assert hz==sr and stem.ndim==1
        stem=stem.astype(float)/32768.
        high=k in ("reed","hawk","click","rattle")
        broad=k in ("titan","horn","stone","snarl")
        rasp=k in ("snarl","air","titan","stone","purr")
        for j,(label,length) in enumerate((("alert",.423),("agree",.482),("wince",.361))):
            t=d.wave(length+.047*int(broad))
            u=t/t[-1]
            offset=point+(-.047,.107,.063)[j]
            reed=chop(stem,max(.003,offset),.854,1.,.011,.151,81.,6210. if high else 8576.)
            pitch=(1.04,1.09,1.19)[j]
            drift=(.073,-.084,-.168)[j]
            shift=pitch+drift*d.smooth(u,.214,.857)
            shift+=.038*np.sin(wobble*TAU*t+.161)
            shift+=.11*np.sin(np.pi*u)*np.exp(-2.7*u)
            throat=np.interp(np.cumsum(shift)-shift[0],np.arange(len(reed)),reed)
            mouth=.761+.226*np.sin(t*wobble*TAU)
            if j==0:mouth+=.233*np.exp(-((u-.346)/.17)**2)
            if j==1:mouth*=1.-.641*np.exp(-((u-.423)/.129)**2)
            if j==2:mouth*=1.2-.42*u
            breath=texture(t,133. if broad else 286.,2214.,23,.441)
            breath*=d.env(u,.021,.107,.77)
            motion=normalize(throat*mouth*d.env(u,.033,.157,.921))
            if j==0:
                underneath=chop(warn,3.681,.817,1.28 if high else .962,.012,.184,128,3258)
                add(motion,underneath[:len(t)]*d.env(u,.028,.248,.81),.023,.513 if rasp else .316)
                add(motion,breath,.011,.41)
            elif j==1:
                add(motion,breath,.034,.136)
                body=chop(ash,6.66,.787,1.13,.049,.191,72.,1491.)[:len(t)]
                add(motion,body*d.env(u,.069,.177,.863),.041,.364)
            else:
                underneath=chop(warn,3.771,.691,1.336,.013,.116,138,4971.)[:len(t)]
                add(motion,underneath*d.env(u,.011,.137,.761),.007,.612)
                add(motion,breath,.0,.611)
            if high:
                plate=chop(chitin,.34+.08*j,.414,1.117,.017,.177,237.,4539.)
                add(motion,plate,.041,.117)
            put(label+"_"+k,motion*d.env(u,.021,.397,.964),-22.3 if high else -20.93)
    for j in range(3):
        t=d.wave(.474+.037*j)
        u=t/t[-1]
        spray=texture(t,457.,5849.,41.)*d.env(t,.017,.069,.251)
        add(spray,texture(t,241.,1369.,29.)*d.env(t,.013,.089,.206),.004,.71)
        add(spray,bubbles(t,21,.011,.267,219.,2471.,1.241),.013,.263)
        add(spray,impact(.083,158.,width=.023),.011,.123)
        put("venom"+str(j),spray,-21.4)
        t=d.wave(.476+.019*j)
        grain=texture(t,151.,819.,42.)*d.env(t,.003,.014,.103)
        add(grain,impact(.26,74.+11.*j,width=.049),.0,.691)
        add(grain,contact(t,191.+33.*j,1.17,.847,"shell"),.011)
        add(grain,contact(t,315.+17.*j,.741,.681,"stone"),.029)
        add(grain,contact(t,897.+38.*j,.319,.901,"shell"),.051)
        add(grain,chop(chitin,.351+j*.161,.423,.693,.002,.177,138.,2861.),.013,.349)
        put("brace"+str(j),grain,-21.1)
    t=d.wave(.681)
    # Contrasting pitch contours distinguish a spent attack, a deflection
    # and a short opening without competing with the next vocal gesture.
    shiver=texture(t,138.,714.,22.)*d.env(t,.061,.177,.421)
    for hz,time in ((D*.5,.023),(A*.5,.083),(D,.183)):
        add(shiver,contact(t,hz,.579,1.48,"wood"),time)
    put("counter",shiver,-21.9)
    t=d.wave(.319)
    burst=texture(t,117.,1881.,26.)*d.env(t,.006,.012,.229)
    add(burst,texture(t,1083.,5218.)*d.env(t,.012,.047,.248),.021,.342)
    add(burst,impact(.171,129.,width=.041),.0,.344)
    put("evade",burst,-20.97)
    t=d.wave(.836)
    sweep=texture(t,87.,553.,21.,.27)*d.env(t,.024,.119,.773)
    add(sweep,texture(t,481.,2791.,23.,.37)*d.env(t,.074,.142,.641),.025,.37)
    add(sweep,impact(.397,84.,.009,.017,.08),.008,.527)
    add(sweep,impact(.523,56.,.006,.031,.136),.051,.366)
    put("wave",sweep,-19.3)
    t=d.wave(.522)
    perk=texture(t,157.,1127.,27.)*d.env(t,.034,.087,.284)*.237
    for hz,time in ((A,.0),(D*2,.103)):
        add(perk,contact(t,hz,.831,1.16,"shell"),time)
        add(perk,contact(t,hz*.5,.619,1.22,"wood"),time+.026)
    put("learn",perk,-22.7)


def handoff():
    """The change of singer is a little breath, never a fourth note.
    A matched answer lights only that voice's natural upper partials."""
    t=d.wave(.187)
    u=t/t[-1]
    gasp=texture(t,367.,1901.,17.,.236)*d.env(u,.241,.321,.849)
    gasp+=.246*texture(t,1597.,4693.,27.,.224)*d.env(u,.043,.119,.564)
    gasp+=.173*texture(t,146.,497.,37.,.233)*d.env(u,.324,.391,.98)
    add(gasp,impact(.084,158.,width=.022),.032,.167)
    add(gasp,contact(t,493.,.257,.421,"shell"),.04)
    put("turn",gasp,-22.6)
    for i,f in enumerate((D*2,A,D)):
        t=d.wave(.311)
        u=t/t[-1]
        if i==0:
            arc=1.+.119*np.exp(-((t-.106)/.058)**2)-.11*d.smooth(t,.198,.321)
        elif i==1:
            arc=1.+.042*np.sin(19*TAU*t)-.034*d.smooth(t,.187,.313)
        else:
            arc=.937+.064*d.smooth(t,.004,.127)-.061*d.smooth(t,.287,.417)
        a=arc-.117*np.exp(-52*t)
        air=texture(t,1674.,4867.,21.,.14)*d.env(u,.11,.219,.751)*.077
        for partial,weight,stretch in ((2.,.841,1.),(3.002,.769,.817),(5.011,.231,.611),(8.03,.183,.544)):
            factor=f*partial*a
            level=d.env(u,.071,.139,.961)*np.exp(-4.372*u/stretch)
            air+=weight*sine(factor,t)*level
        put("overtone"+str(i),air,-23.1)
    t=d.wave(.359)
    air=texture(t,481.,2613.,23.)*d.env(t,.012,.039,.211)*.227
    for f,offset in ((A,.003),(D*2,.083)):
        add(air,contact(t,f,.724,.757,"wood"),offset)
        add(air,contact(t,2*f,.611,.392,"glass"),offset+.008)
    put("phrase",air,-22.5)


def waterline():
    """Water heard through the skull, plus a quicker stroke of displaced
    water beside the swimmer. Cross-fade by depth, speed and wake."""
    water=source("delta")
    def column(t,i):
        low = texture(t,46.,169.,6.,.17)
        pulse = .761+.114*np.sin(t*2.369+i*.121)+.186*np.sin(t*.816-.74+i*.367)
        waterbody = chop(water,.781+2.31*i,t[-1],.712,.081,.477,112.,539.)
        y = low*pulse+.531*texture(t,164.,334.,11.,.23)
        add(y,waterbody,.0,.717)
        # Clusters of air peel away at several depths. Small bubbles
        # ring higher and lose energy faster than a displaced pocket.
        for j in range(24):
            duration=rand(.253,1.047)
            age=d.wave(duration)
            hz=rand(137.,671.)
            cloud=bubbles(age,int(rand(6,27)),.01,duration*.846,hz*.653,hz*1.31,.45)
            cloud=d.butter(cloud,1468.)*d.env(age,.041,.093,duration)
            add(y,cloud,rand(.05,t[-1]-.243),rand(.043,.353))
        return d.butter(y,1471.)
    loop_pair("submerged",11.791,column)
    def froth(t,i):
        bubble = texture(t,78.,266.,23.,.189)
        foam = texture(t,617.,2731.,21.,.173)
        drag = chop(water,6.1*i+.213,t[-1],.813,.043,.128,243.,4138.)
        y = (.79+.23*np.sin(t*7.4+i*.34))*bubble+.292*foam
        add(y,drag,.0,.679)
        for _ in range(11):
            t2=d.wave(rand(.311,.884))
            y2=texture(t2,231.,779.,17.,.22)*d.env(t2,.029,.089,t2[-1])
            add(y,y2,rand(.0,t[-1]),rand(.146,.571))
        return y
    loop_pair("wake",6.841,froth)
    for j in range(4):
        t=d.wave(.667+.051*j)
        air=bubbles(t,32,.003,.511,129.,886.,.79)
        s=texture(t,67.,341.,14.,.367)*d.env(t,.017,.062,.427)
        add(s,d.butter(air,1434.),.003,.343)
        add(s,chop(water,.55+1.41*j,.691,.773,.043,.157,79.,1173.),.023,.357)
        put("eddy"+str(j),s,-21.6)
    t=d.wave(1.121)
    push=texture(t,74.,601.,11.,.349)*d.env(t,.131,.263,.969)
    spray=texture(t,524.,4783.,21.,.246)*d.env(t,.057,.119,.781)
    add(push,spray,.084,.562)
    add(push,bubbles(t,58,.013,.712,243.,1304.,.624),.056,.127)
    add(push,chop(water,4.687,1.214,1.052,.079,.517,173.,7392.),.028,.391)
    put("surface",push,-21.64)


def tracks():
    """Near-field weight for a giant, then timed details of the four
    feeding displays. The spoken signature still comes from its throat."""
    trail=source("footfalls")
    tidal=source("delta")
    flint=source("voice_chitin")
    for i in range(4):
        t=d.wave(.883+i*.041)
        a=source_hit(trail,HITS[i*2],.579,.562-.014*i,(42.,1732.))
        b=source_hit(trail,LEAVES[i],.49,.674-.019*i,(141.,4228.))
        y=texture(t,47.,136.,9.,.231)*d.env(t,.019,.057,.551)
        add(y,impact(.363,63.-1.31*i,.003,.014,.087),.004,.881)
        add(y,impact(.194,117.+11.*i,.003,.011,.046),.021,.511)
        add(y,a,.002,.824)
        add(y,b,.014,.29)
        add(y,d.butter(a,243.),.164,.209)
        add(y,granules(t,46,118.,1387.,.091,.104),.046,.157)
        put("tread"+str(i),y,-18.9)
        t=d.wave(.726+.044*i)
        y=texture(t,139.,671.,22.,.21)*d.env(t,.009,.053,.496)
        y+=.573*texture(t,1141.,3621.,31.,.287)*d.env(t,.032,.081,.531)
        add(y,bubbles(t,133,.021,.558,113.,1423.,.48),.011,.235)
        add(y,chop(tidal,2.51*i+.429,.81,.761,.036,.147,153.,3318.),.047,.644)
        put("rake"+str(i),y,-20.96)
    t=d.wave(1.073)
    chew=texture(t,753.,5633.,37.,.43)*d.env(t,.046,.099,.617)
    for i in range(4):
        bite=source_hit(trail,LEAVES[i+1],.541,rand(.66,1.077),(767.,8604.))
        add(chew,bite,.137*i,.393)
        add(chew,contact(t,rand(174.,417.),.616,rand(.51,.89),"shell"),.141*i+.053)
    add(chew,chop(flint,.389,.351,.652,.031,.134,538.,5391.),.033,.481)
    put("browse",chew,-20.4)
    t=d.wave(.684)
    drop=texture(t,123.,473.,26.,.331)*d.env(t,.013,.034,.174)
    add(drop,impact(.137,137.,.001,.005,.028),.0,.513)
    add(drop,impact(.112,181.,.003,.014,.026),.174,.294)
    add(drop,source_hit(trail,LEAVES[1],.41,.827,(425.,4963.)),.012,.357)
    put("windfall",drop,-21.7)
    t=d.wave(1.464)
    spray=texture(t,62.,373.,18.,.284)*d.env(t,.023,.067,1.09)
    spray+=.86*texture(t,337.,1431.,23.,.311)*d.env(t,.046,.237,1.144)
    spray+=.37*texture(t,1597.,6711.,29.,.271)*d.env(t,.061,.149,1.334)
    add(spray,bubbles(t,281,.048,1.129,231.,1694.,.661),.014,.256)
    add(spray,chop(tidal,3.71,1.57,.671,.033,.621,133.,7116.),.066,.573)
    put("sift",spray,-19.8)
    t=d.wave(.539)
    shell=texture(t,426.,3271.,21.,.231)*d.env(t,.003,.012,.169)
    for delay,force in ((.0,.873),(.073,.571),(.173,.381),(.233,.141)):
        for frequency in (356.,789.,1213.):
            add(shell,contact(t,frequency,force,.46,"shell"),delay)
    put("scallop",shell,-22.3)
    t=d.wave(.934)
    grit=texture(t,138.,638.,19.,.418)*d.env(t,.047,.133,.477)
    add(grit,granules(t,131,237.,3183.,.066,.087),.081,.494)
    add(grit,source_hit(trail,HITS[3],.679,.817,(147.,3161.)),.021,.711)
    add(grit,chop(flint,1.317,.65,.67,.051,.267,136.,2460.),.157,.293)
    put("unearth",grit,-20.7)
    t=d.wave(.637)
    y=texture(t,171.,612.,22.,.483)*d.env(t,.011,.041,.283)
    add(y,source_hit(trail,HITS[5],.393,.764,(61.,786.)),.003,.683)
    add(y,granules(t,33,417.,1377.,.067,.073),.013,.254)
    put("cache",y,-22.4)
    t=d.wave(.786)
    rush=texture(t,69.,371.,14.,.311)*d.env(t,.039,.107,.552)
    rush+=.476*texture(t,743.,3541.,17.,.231)*d.env(t,.043,.161,.604)
    for j in range(13):
        duration=rand(.092,.232)
        t2=d.wave(duration)
        f=rand(519.,871.)
        air=sine(f*(1.-.291*t2/duration),t2)*d.env(t2,.051,.061,duration)
        add(rush,air,rand(.058,.167),rand(.011,.069))
    add(rush,source_hit(trail,LEAVES[3],.417,.731,(761.,6614.)),.115,.251)
    put("mantle",rush,-20.49)


def stamps():
    t=d.wave(.353)
    f=texture(t,771.,5161.,17.,.211)*d.env(t,.005,.008,.037)
    add(f,impact(.069,139.,width=.017),.004,.107)
    for freq,delay,amp in [(D,.012,.37),(A,.077,.417),(D*2.,.118,.123)]:
        add(f,contact(t,freq,amp,.956,"wood"),delay)
    put("seal",f,-23.9)



def previews():
    """A short, recognisable audition for each level control. The
    audio engine routes these to the same channels as gameplay."""
    t=d.wave(.648)
    air=texture(t,521.,3917.,41.,.263)
    f=D*(1.-.031*np.exp(-51*t)+.0041*np.sin(2*pi*4.36*t))
    flute=pipe(t,f,(829.,1793.),1.31,.942)
    flute+=.044*air+.156*air*np.exp(-50.*t)
    flute*=d.env(t,.033,.21,.565)
    tail=flute.copy()
    add(flute,d.butter(tail,2321.),.061,.182)
    add(flute,d.butter(tail,1764.),.103,.083)
    put("sample_music",flute,-21.7)
    birds=source("songbirds")
    finch=chop(birds,13.637,.751,.819,.027,.133,416.,5231.)
    put("sample_ambience",finch,-25.9)
    t=d.wave(.214)
    knock=texture(t,254.,1261.,17.)*d.env(t,.001,.004,.019)
    add(knock,contact(t,A,.571,1.046,"wood"),.0)
    add(knock,impact(.156,141.,width=.041),.013,.419)
    add(knock,contact(t,D,.427,1.137,"shell"),.022)
    put("sample_effects",knock,-22.4)


def envelopes(path):
    """Speech envelopes in mouth space. Smooth over the opening and
    closing times of a small jaw without averaging away a trill."""
    gestures = {}
    frames = rate // 60
    for key, (x, loop) in bank.items():
        if not key.startswith("song_") or key.startswith("song_grove"):
            continue
        source = x.astype(np.float64) / 32768.
        padded = np.pad(source, (frames//2, (-len(source)-frames//2)%frames+frames))
        power = np.sqrt(np.mean(padded.reshape(-1,frames)**2, axis=1))
        level = np.convolve(power, [.065,.189,.361,.246,.139], mode="same")
        level = np.clip(level/max(.01,np.percentile(level,92.)),.0,1.)**.787
        # Exclude the reflection in the open-air tail of the note.
        t=np.arange(len(level))/60.
        stop=(.39,.414,.431)[int(key[-1])]
        level *= 1.-d.smooth(t,stop-.052,stop+.05)
        level[0]=level[-1]=0.
        gestures[key]={"seconds":round(len(x)/rate,6),"level":np.rint(level*255).astype(int).tolist()}
    assert len(gestures)==len(VOICES)*3
    destination=path.with_name("phrasing.json")
    temporary=destination.with_suffix(".tmp")
    temporary.write_text(json.dumps(gestures,separators=(",",":"))+"\n","utf-8")
    temporary.replace(destination)


def leeward():
    """The mountain pass and the rain it leaves on the downhill canopy.
    Mix a single dry source at the actual point of each moving emitter.
    Trim the individual splashes around the two distinct pairs of drops.
    """
    tape = source("leeward")
    # Name, in-point, duration on tape, playback speed, attack, tail,
    # high pass, low pass, integrated level.
    cells = [
        ("crosswind0", .884, 3.418, 1.307, .459, .624, 67., 8811., -22.),
        ("crosswind1", 6.274, 3.196, 1.267, .327, .658, 83., 7316., -21.7),
        ("eaves0", 13.514, 1.523, 1.214, .139, .317, 264., 9444., -22.1),
        ("eaves1", 16.457, 1.638, 1.236, .16, .283, 163., 9867., -21.7),
        ("pools0", 21.873, 1.44, 1.253, .106, .214, 186., 9512., -22.3),
        ("pools1", 23.697, 1.387, 1.279, .069, .214, 114., 9467., -22.9),
        ("lift0", 1.478, 1.612, 1.374, .071, .551, 86., 8632., -20.9),
        ("lift1", 6.609, 1.436, 1.263, .073, .516, 98., 7321., -21.1),
    ]
    for name,at,length,pitch,attack,release,lo,hi,level in cells:
        voice = chop(tape,at,length,pitch,attack,release,lo,hi)
        if name.startswith(("eaves","pools")):
            # Leave intersample headroom when tiny, sharp water contacts
            # are resampled at different speeds by the spatial player.
            voice=d.butter(voice,7263.)
            put(name,voice,level,ceiling=.637)
        else:put(name,voice,level)


def midden():
    """A shell hinge gives, the stone splinters, and small pearls spill out.
    Three different fractures share the same three ringing overtones.
    """
    tape=source("nacre")
    for j,(clip,pitch) in enumerate(((2.194,.912),(4.412,1.118),(2.191,1.142))):
        t=d.wave(1.343+.036*j)
        # Close, brief leading edge, with enough body to read on a laptop.
        y=np.zeros_like(t)
        add(y,chop(tape,clip,.339,pitch,.002,.06,87.,8092.),.0,.643)
        add(y,chop(tape,.416,.423,1.16-.186*j,.003,.027,342.,8634.),.037,.553)
        add(y,impact(.241,157.-13.*j,.002,.009,.026),.042,.294)
        # The rainstick opens late and carries the tail. Individual chips
        # on stone continue beneath it, with a very different time scale.
        s=chop(tape,7.593,1.371,1.433-.169*j,.071,.238,271.,9820.)
        add(y,d.butter(s,7014.),.217-.036*j,.347)
        g=chop(tape,[4.708,5.326,4.949][j],1.317,1.37-.118*j,.036,.223,183.,7911.)
        add(y,g,.083,.484)
        add(y,chop(tape,4.475,.521,1.359,.002,.087,151.,6112.),.053+.016*j,.243)
        for k,note in enumerate((D,A,D*2)):
            core=contact(t,note,.969,1.89,"glass")
            core+=contact(t,note*2,.46,1.174,"shell")
            add(y,core,.138+k*(.178+.022*j),.663+.093*k)
        add(y,bubbles(t,49,.166,1.073,1261.,3441.,.48),.01,.042)
        t2=t/t[-1]
        put("nacre"+str(j),y*d.smooth(t2,1.,.774),-20.6,ceiling=.643)
    # As the shells part, the lip catches against a second shell.
    # The two dry contacts precede the player's answer by a fraction
    # of a second. Keep them entirely clear of the first sung vowel.
    for j,(at,second) in enumerate(((.741,5.457),(2.253,.603),(4.595,6.157))):
        t=d.wave(.126)
        y=contact(t,A*1.5,.932,.969,"shell")
        add(y,contact(t,A*3,.614,.881,"glass"),.007)
        add(y,chop(tape,at,.083,1.217,.001,.039,237.,7980.),.0,.453)
        add(y,chop(tape,second,.066,1.379,.001,.029,614.,9134.),.029+.007*j,.216)
        add(y,impact(.107,355.+17*j,.001,.007,.019),.004,.183)
        put("pearl"+str(j),y*d.smooth(t,.123,.079),-22.6)


def tidepool():
    """A Veilray replies in soft descending pulses. Side fin pressure
    arrives first. The elastic pocket above the gill slits pinches closed
    between whistles, dropping the pitch as each bubble leaves the slit."""
    rng_local = np.random.default_rng(78235)
    for j in range(4):
        end = [.974, 1.182, .913, 1.011][j]
        t = d.wave(end)
        wet = texture(t, 71., 327., 21., .449)
        hiss = texture(t, 718., 2911., 35., .311)
        y = .26 * d.env(t, .031, .067, end*.53) * wet
        for slot, at in enumerate([.047, .317+.024*j]):
            dur = (.321 if slot==0 else .48) * (.893 if j==2 else 1.)
            r = np.clip((t-at)/dur, 0., 1.)
            center = (D if slot==0 else A*.5)*[.993, 1.024, .972, 1.006][j]
            bend = .69 + .487*np.exp(-((r-.384)/.319)**2)
            bend += .039*np.sin(TAU*(4.698*r-.44*r*r))*np.sin(pi*r)
            phase = (TAU/sr) * np.cumsum(center * bend)
            modulation = np.sin(TAU*(11.+j*1.26)*t)
            gill = np.sin(phase + .09*modulation) + .283*np.sin(phase*2.003+.48)
            gill += .143*np.sin(phase*3.077 + .18*modulation)
            throat = np.sin(pi*r)**1.644 * (.876+.139*modulation)
            y += throat * (gill + .081*wet + .029*hiss) * (1. if slot==0 else .701)
        for i in range(j+7):
            at = .223+float(rng_local.uniform(.0, end-.32))
            length = float(rng_local.uniform(.032,.119))
            u = d.wave(length)
            root = float(rng_local.uniform(389., 1157.))
            bubble = sine(root*(1.-.193*np.exp(-123.*u)+.774*u), u)
            bubble *= d.env(u,.002,.009,length)*np.exp(-u/.037)
            add(y,bubble,at,float(rng_local.uniform(.096,.197)))
        y += .117*d.env(t, .317,.368,end)*texture(t,154.,644.,9.,.48)
        put("brine"+str(j),y,-19.71)


def encode(path):
    catalog = {}
    pos = 0
    for name, (sample, loop) in bank.items():
        fmt = 2 if sample.ndim == 2 else 1
        catalog[name] = (pos, sample.nbytes, fmt, int(loop))
        pos += sample.nbytes
    header = json.dumps(catalog, separators=(",", ":")).encode("ascii")
    target = path.with_suffix(".tmp")
    with target.open("wb") as f:
        f.write(b"FOL3")
        f.write(struct.pack("<III", len(header), rate, pos))
        f.write(header)
        for sample, loop in bank.values():
            f.write(sample.tobytes())
    target.replace(path)
    print(f"{len(bank)} voices, {pos/1048576:.2f} MiB, {rate} Hz")


def review(path):
    tags = ["sample_music","sample_ambience","sample_effects","tap0","toggle_on","toggle_off","attach1","success","shutter","turn","phrase"]
    tags += ["seal","tread0","rake2","windfall","browse","sift","scallop","unearth","cache","mantle","surface","eddy1"]
    tags += [kind+str(i) for kind in LAND for i in range(2)]
    tags += [kind+"0" for kind in ("exhale","wing","clamp","slice","tear","slurp")]
    tags += ["song_"+k+str(key) for k in ("hollow","hawk","click","titan","grove") for key in (0,1,2)]
    tags += ["meadow0","marsh1","creak2","forest3","gull2","scree3","howl0","brush1","intake","crush"]
    tags += ["brine0","brine1","brine2","brine3"]
    tags += ["pearl0","pearl1","pearl2","nacre0","nacre1","nacre2"]
    tags += [k+str(i) for k in ("crosswind","lift","eaves","pools") for i in (0,1)]
    wavfile.write(path,rate,np.concatenate([
        np.r_[bank[k][0],np.zeros(round(rate*.116),np.int16)] for k in tags]))


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--preview", type=Path)
    parser.add_argument("--bank", type=Path, default=out)
    opt = parser.parse_args()
    for section in [interface,steps,songs,animal_motion,biomes,spots,confrontation,phrases,workshop,reactions,handoff,waterline,tracks,stamps,previews,leeward,midden,tidepool]:
        section()
        print(section.__name__,len(bank),flush=True)
    encode(opt.bank)
    # Softer paws replace the drafts from steps(), which still runs first so
    # that every later section draws the same random numbers.
    import footsteps
    footsteps.install(opt.bank)
    envelopes(opt.bank)
    if opt.preview:
        review(opt.preview)

