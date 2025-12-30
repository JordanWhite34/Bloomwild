"""Create the voices of the drowned reefs for Bloomwild.

    python3 Audio/deepsound.py
    python3 Audio/deepsound.py --preview work/deep.wav

Regenerates the independent FOL3 bank in sound/landscape/. The two original
tapes used here are sessions/delta.wav and sessions/voice_tide.wav. Requires
the same NumPy and SciPy environment used for foley.py. The synthetic parts
are performed in stereo at 48 kHz and printed at 24 kHz. No import needed.
"""
import argparse
from pathlib import Path

import numpy as np
from scipy import signal
from scipy.io import wavfile

import design as d
import foley as f

ROOT = Path(__file__).resolve().parent
TARGET = ROOT.parent / "Godot" / "sound" / "landscape" / "downcurrent.dat"
rng = np.random.default_rng(370451)


def uniform(*args):
    return rng.uniform(*args)


sr = d.sr
D, F, A, C, E = f.D, f.F, f.A, f.C, f.E
TAU = 2 * np.pi
water = f.source("delta")
tide = f.source("voice_tide")


def focus(x, width):
    """Preserve the first arrival in the centre. Panning is performed by
    the listener in Godot, so an early reflection must never supply the
    bearing independently. Keep a soft, diffuse stereo tail."""
    return d.norm(x.mean(axis=1)[:, None] * (1. - width) + width * x)


def pair(seconds):
    return np.zeros((round(seconds * sr), 2))


def place(y, x, start=0., gain=1., angle=0.):
    """Equal-power placement. angle -1 to +1, scalar or a path over time."""
    a = (angle + 1.) * np.pi * .25
    d.attach(y[:, 0], x * np.cos(a), start, gain)
    d.attach(y[:, 1], x * np.sin(a), start, gain)


def cavity(y, amount=.23, time=.74, color=2670, predelay=.029):
    """The walls return a dark, wide cloud after the direct sound.

    Two early specular reflections have distinct paths to each ear.
    Below that, increase scatter density over distance and attenuate
    the upper partials earlier. Keep the attack and bass in phase.
    """
    src = d.band(y.mean(axis=1), 113., color)
    t = d.wave(time)
    for ear in (0, 1):
        ir = rng.standard_normal(len(t))
        ir *= np.sqrt(d.smooth(t, 0., .049)) * np.exp(-5.8 * t / time)
        ir = d.butter(ir, color) + d.butter(ir, 684.) * 1.71
        ir /= np.linalg.norm(ir)
        echo = signal.fftconvolve(src, ir)
        d.attach(y[:, ear], echo, predelay + .023, amount * .32)
        d.attach(y[:, ear], src, predelay + (.003 if ear else .014), amount * .636)
        d.attach(y[:, ear], src, predelay + (.063 if ear else .051), amount * .414)
    return y


def vapor(y, start, span, count, low, high, power, drift=0., width=.72, crest=.0):
    """Collapsing pockets of gas shed smaller, shorter-lived bubbles.

    The fundamental follows the Minnaert radius relation. A rapid chirp
    and an independent noisy attack soften the exact modal frequency.
    Keep related beads close in angle but let the cluster rise past us.
    """
    for n in range(count):
        u = uniform() ** (1. + crest)
        pos = start + span * u
        hz = np.exp(uniform(np.log(low), np.log(high))) * (.91 + .22 * u)
        tau = np.clip(.013 * (460. / hz) ** .67 * uniform(.48, 1.59), .0027, .042)
        t = d.wave(6.1 * tau)
        bend = uniform(.027, .19)
        phase = hz * (1. + bend * (1. - np.exp(-t / tau)) + .29 * t)
        x = f.sine(phase, t) + .19 * f.sine(phase * 2.037, t)
        x += .27 * rng.standard_normal(len(t)) * np.exp(-2.7 * t / tau)
        x *= d.smooth(t, 0., min(.00127, tau * .16)) * np.exp(-t / tau)
        pan = np.clip(drift * (.31 + .69 * u) + uniform(-width, width), -.96, .96)
        level = (.24 + uniform() ** 1.4) * (1. - .69 * u) * power
        place(y, x, pos, level, pan)


def field_noise(y, lo, hi, level, pulse, texture=.2, modulation=7.):
    """Preserve some shared pressure at both ears for small speakers."""
    t = d.wave(len(y) / sr)
    center = f.texture(t, lo, hi, modulation, texture)
    for i in (0, 1):
        side = f.texture(t, lo, hi, modulation, texture)
        y[:, i] += level * pulse * (.71 * center + .72 * side)


def turbulence():
    t = d.wave(1.69)
    x = pair(t[-1] + 1. / sr)
    splash = f.chop(water, 4.79, .951, .84, .004, .411, 146, 7743)
    place(x, splash * np.exp(-d.wave(len(splash) / sr) * 7.4), .0, 1.33)
    field_noise(x, 1042, 6140, .44, d.env(t, .024, .057, .278), .49, 38.)
    field_noise(x, 69, 298, 1., d.env(t, .056, .118, .873), .18, 13.)
    field_noise(x, 39, 107, .74, d.env(t, .146, .246, 1.375))
    # Coincides with the camera crossing the surface. Entrained air rises
    # to the sides, leaving a low resonant column dead ahead.
    vapor(x, .019, .407, 193, 231, 2397, 1.05, crest=.31)
    for sign in (-1, 1):
        vapor(x, .075, .81, 71, 91, 632, .96, sign * .71, .37)
    vapor(x, .728, .63, 24, 156, 807, .36, .419)
    place(x, f.sine(58. + 69. * np.exp(-t * 11.), t) * d.env(t, .019, .086, .597), 0., 1.376)
    f.put("plunge", cavity(d.fade(x, .015, .046), .214), -21.36, .742)

    t = d.wave(1.74)
    y = pair(1.74)
    field_noise(y, 69., 219., .574, d.env(t, .071, .147, .459))
    field_noise(y, 153., 773., .476, d.env(t, .061, .116, .621))
    vapor(y, .017, .314, 164, 171, 1467, .534, crest=.313)
    for sign in (-1, 1):
        spray = f.chop(water, 3.64 + 1.19 * sign, 1.87, .902, .053, .71, 346., 7421.)
        place(y, spray * np.exp(-d.wave(len(spray) / sr) * 1.72), .091, .758, sign * .731)
        vapor(y, .129, .821, 134, 681, 4731, .436, sign * .79, .171)
        vapor(y, .591, .91, 74, 813, 5171, .244, sign * .79, .246)
    # A relieved inhalation catches on the spray as the head clears.
    field_noise(y, 381., 1772., .219, d.env(t, .31, .414, .947), .317, 17.)
    inhale = f.chop(tide, 1.39, .647, .816, .141, .326, 243, 1371)
    place(y, inhale, .223, .297)
    f.put("surface", cavity(y, .13, .51), -21.35, .714)

    for k in range(5):
        span = uniform(.481, .727)
        t = d.wave(span)
        y = pair(span)
        field_noise(y, 97, 474, .397, d.env(t, .042, .109, span * .856), .26, 21.)
        side = (-1 if k % 2 else 1) * uniform(.341, .731)
        vapor(y, .011, span * .86, 59 + k * 4, 233, 1971, .611, side, .477, crest=.364)
        vapor(y, .024, .281, 14, 127, 431, .714, -.61 * side, .397)
        field_noise(y, 822, 2478, .102, d.env(t, .049, .066, span * .63), .48, 39.)
        f.put("exhale" + str(k), cavity(y, .182, .335), -22.19, .591)

    for k in range(3):
        t = d.wave(.812)
        y = pair(.812)
        sweep = f.texture(t, 80, 518, 19., .26) * d.env(t, .038, .081, .608)
        place(y, sweep, .0, 1.26, (-1) ** k * .73 * np.cos(t * 8.57))
        field_noise(y, 119, 918, .48, d.env(t, .092, .137, .488), .23, 13.)
        vapor(y, .018, .48, 83, 117, 1371, .91, .21, .87)
        field_noise(y, 691, 2618, .219, d.env(t, .013, .084, .376), .314, 43.)
        f.put("wash" + str(k), cavity(y, .237, .48), -20.48, .699)

    # An enclosed blood pulse and the muted second beat are still
    # legible on speakers that cannot reproduce the lowest octave.
    y = pair(1.203)
    for pos, hz, gain in [(0., 67., 1.), (.164, 109., .46), (.607, 82., .873), (.784, 104., .442)]:
        t = d.wave(.364)
        tone = f.sine(hz * (.913 + .093 * np.exp(-41. * t)), t)
        tone += .347 * f.sine(hz * 2.147, t)
        tone *= d.env(t, .009, .019, .097)
        knock = f.texture(t, 62., 157., 21., .13) * d.env(t, .013, .039, .164)
        knock += .423 * f.texture(t, 179., 571., 13., .11) * d.env(t, .006, .019, .086)
        place(y, tone * .83 + knock, pos, gain)
        vapor(y, pos + .026, .107, 12, 216., 917., .191, .0, .63)
    t = d.wave(1.203)
    field_noise(y, 111., 527., .071, d.env(t, .117, .627, 1.198), .43, 13.)
    f.put("pressure", focus(cavity(y, .227, .42, 1411), .74), -19.83, .661)

    # Alternate muted pulls beside each shoulder. The animation phase
    # triggers one stroke per side during each complete swim cycle.
    for k in range(4):
        t = d.wave(.416)
        y = pair(.416)
        side = -1. if k < 2 else 1.
        push = f.texture(t, 75., 452., 9., .14) * d.env(t, .071, .114, .371)
        place(y, push, .0, .941, side * .63)
        water_cut = f.chop(water, 6.21 + .516 * k, .45, .841, .087, .24, 172., 1126.)
        place(y, water_cut, .023, .334, side * .473)
        vapor(y, .063, .246, 17, 174, 624, .396, side * .77, .187)
        key = ("left" if k < 2 else "right") + str(k % 2)
        f.put(key, cavity(y, .163, .328), -22.35, .625)


def whistle(hz, span, pitch, air=.13, wobble=.019, attack=.021):
    """A voiced cartilage whistle. Shape it as a call rather than a sine.

    Break the pitch contour into inflected segments. Air and a restrained
    secondary membrane create a filament of roughness around the partials.
    """
    t = d.wave(span)
    u = np.linspace(0., 1., len(pitch))
    f0 = hz * np.interp(t / span, u, pitch)
    f0 *= 1. + wobble * np.sin(t * 37.13 + .47) + .0047 * np.sin(t * 107.)
    f0 *= 1. + .0034 * d.norm(d.butter(rng.standard_normal(len(t)), 73.))
    reed = f.sine(f0, t) + .303 * f.sine(f0 * 1.997, t) + .115 * f.sine(f0 * 3.041, t)
    pressure = .781 + .13 * np.sin(t * 28.) + .089 * np.sin(t * 61.)
    breath = f.texture(t, hz * .571, hz * 3.14, 18., .53)
    return (reed * pressure + air * breath) * d.env(t, attack, .43 * span, span)


def signalers():
    # The low, rounded vowel leaves the answering register empty.
    # Changing the lip attack breaks mechanical repetition when searching.
    for k in range(3):
        y = pair(.936)
        t = d.wave(.58)
        hz = (D + .6 * k) * (.846 + .213 * np.sin(10.84 * t) +
                              .064 * np.sin(18.71 * t) + .016 * np.sin(43.1 * t))
        lead = f.sine(hz, t) + .154 * f.sine(hz * 2.012, t)
        x = lead * d.env(t, .136, .216, .511)
        x += .251 * f.contact(t, .5 * D, 1., 1.374, "glass")
        place(y, x, .0, .769)
        vapor(y, .018, .273, 57, 242, 1117, .357, -.191)
        f.put("ping" + str(k), focus(cavity(y, .473, .849, 2281, .057), .611), -23.81, .632)

    # Each juvenile plays a single grain of the call. Two groups answer
    # in quick succession with matching contours at different pitches.
    for k, root in enumerate([.967 * E, 2 * A, 2 * F]):
        y = pair(.797)
        for j in range(6):
            delay = .003 + .042 * j + .113 * (j // 3) + .017 * k * (j % 3)
            span = .164 + .053 * (j % 3)
            t = d.wave(span)
            u = t / span
            hz = root * (.819 + .061 * j + .37 * np.sin(u * 3.1 + .919 * j) + .093 * np.cos(22. * u))
            note = f.sine(hz, t) + .24 * f.sine(hz * 2.164, t)
            note *= np.sin(np.pi * u) ** 1.57 * (.648 + .24 * np.cos(32.14 * u))
            note += .073 * f.contact(t, root * .91, 1., .73, "shell")
            angle = np.sin(1.421 * j)
            place(y, note, delay, .832 - .058 * j, .741 * angle)
            vapor(y, delay, .117, 18, 567, 2301, .219, .123, .53)
        f.put("fry" + str(k), focus(cavity(y, .526, .66, 2667), .494), -22.87, .668)

        # A small chorus also swims past at close range between replies.
        y = pair(.573)
        t = d.wave(.573)
        field_noise(y, 243, 1271, .318, d.env(t, .063, .127, .483), .46, 23.)
        for a in (.021, .133, .266):
            place(y, f.contact(t, root * uniform(.81, 1.54), .49, .39, "shell"), a)
        vapor(y, .012, .411, 37, 324, 2870, .43, uniform(-.34, .34))
        f.put("fins" + str(k), cavity(y, .214, .243), -22.91, .596)

    y = pair(1.413)
    t = d.wave(.952)
    # Two long, falling notes ring in the stone. Completely different
    # timing, onset and register from the living fry even at the far wall.
    for hz, pos, strength in [(2 * D, .0, .764), (A, .254, .733), (D, .324, .681)]:
        note = f.contact(t, hz, 1., 1.369, "glass")
        note += .247 * f.contact(t, hz * 1.008, 1., 1.173, "glass")
        place(y, note, pos, strength)
    vapor(y, .067, .618, 39, 729, 1907, .119, .0)
    f.put("reef_chime", focus(cavity(y, .611, 1.06, 3927), .281), -22.11, .681)

    # Gather, parting, and the quick flick as the young reach shelter.
    for k in range(2):
        y = pair(1.061)
        place(y, whistle(A * .5, .371, [.861, 1.03, 1., 1.17, 1.257]), .0, .761)
        place(y, whistle(2. * D, .289, [.847, .996, 1.014, .954]), .167, .591)
        for sign in (1., -1.):
            place(y, whistle(A * 2.017, .227, [1., .94, .83], .219), .359 + .033 * sign, .184, .61 * sign)
            vapor(y, .087, .464, 41, 226, 1234, .293, sign * .81, .33)
        f.put("shoal" + str(k), focus(cavity(y, .479, .791), .714), -22.69, .691)
    for k in range(3):
        y = pair(.731)
        for i, ratio in enumerate((1., 1.5, 2.)):
            place(y, whistle(D * ratio, .223, [.93, 1.12, 1.216], .172), .061 * i, .771 - .096 * i)
        vapor(y, .013, .312, 53, 341, 2007, .44, -.21)
        f.put("harbor" + str(k), cavity(y, .498, .565), -22.52, .591)
    y = pair(1.107)
    for hz, pos in [(C, .0), (F, .203), (.5 * A, .413)]:
        place(y, whistle(hz, .352, [1.14, 1.019, .97, .78], .184, .041), pos, .778)
    vapor(y, .147, .413, 31, 181, 861, .24)
    f.put("lost_fin", focus(cavity(y, .476, .712), .49), -21.13, .679)


def bowed(hz, span, intensity=.5):
    t = d.wave(span)
    scratch = f.texture(t, 97., 861., 19., .43)
    y = .073 * scratch
    for detune, pressure in ((.9956, .47), (1.0032, .53)):
        clock = t * uniform(29.1, 34.2) + uniform(0., TAU)
        freq = hz * detune * (1. + np.sin(clock) * .0047 + .0031 * np.sin(t * 5.5))
        for j, gain in enumerate((1., .673, .391, .211, .184, .103, .071)):
            voice = f.sine(freq * (j + 1), t)
            y += pressure * gain * voice * (1. + .12 * np.sin(clock * .519 - j))
    return y * d.env(t, span * intensity, span * .57, span)


def strings():
    # Return motif, D minor with an open ninth. A resonant pluck on
    # each step and a bowed answer that hangs in the water after it.
    y = pair(3.914)
    for hz, start, side, gain in [
            (D / 2, .0, .0, .827), (A, .079, -.357, .51), (2 * D, .193, .418, .634),
            (E, .354, -.413, .46), (2 * A, .568, .19, .373),
            (2 * F, .986, -.181, .539), (2 * D, 1.472, .062, .461)]:
        t = d.wave(1.73)
        x = f.contact(t, hz, 1., 1.937, "glass") + .473 * f.contact(t, 2 * hz, .77, .619, "wood")
        place(y, x, start, gain, side)
        place(y, bowed(hz * .5, 2.38, .23), start, .169 * gain, -side)
    vapor(y, .057, 1.971, 142, 286, 1638, .131, .11)
    f.put("surge_chord", cavity(y, .643, 1.649, 3780), -23.21, .663)

    # "The Colour of Distance" — three breaths, spaced by the player.
    # Leave time between entrances to hear the field score recede.
    # Held notes in common let each new phrase find its neighbour.
    for k, notes in enumerate([
            [(D / 4, .0), (A / 4, .746), (E / 2, 1.651), (C / 2, 2.142), (A / 2, 3.331)],
            [(F / 4, .0), (C / 4, .618), (A / 2, 1.481), (D, 2.472), (F / 2, 3.142)],
            [(A / 4, .0), (E / 4, .371), (F / 2, 1.541), (E / 2, 2.393), (D, 3.06)]]):
        y = pair(6.18)
        for j, (hz, start) in enumerate(notes):
            angle = [-.09, .49, -.63, .347, -.159][j]
            dur = min(5.48 - start, 3.19 if j > 1 else 5.21)
            place(y, bowed(hz, dur), start, 1. - j * .093, angle)
            if j >= 2:
                t = d.wave(2.171)
                attack = f.contact(t, hz * 2, .83, 3.4, "glass")
                place(y, attack, start + .32, .207, -angle)
        f.put("distance" + str(k), cavity(y, .862, 2.23, 3470, .058), -22.84, .571)


def open_sea():
    """Long waves below the tide. Cold pressure in the centre, rolling
    lateral eddies, and a much thinner layer of suspended fine grit."""
    seam = 2.23
    span = 15.678 + seam
    t = d.wave(span)
    y = pair(span)
    field_noise(y, 42., 97., 1., .841 + .18 * np.sin(t * 1.093) + .14 * np.sin(t * .704))
    field_noise(y, 104., 286., .64, .731 + .187 * np.sin(t * 1.721 - .837), .21, 5.)
    field_noise(y, 346., 712., .214, .61 + .29 * np.cos(t * 2.317), .43, 13.)
    field_noise(y, 1726., 4376., .051, .64 + .16 * np.sin(t * 1.911), .317, 29.)
    for sign in (-1., 1.):
        swell = f.chop(water, .431 + .31 * sign, span, .627, .04, .31, 107., 451.)
        place(y, swell, .0, .51, .627 * sign)
    for _ in range(27):
        t0 = uniform(.031, span - .6)
        side = uniform(-.831, .831)
        vapor(y, t0, uniform(.23, .73), rng.integers(11, 38), 118, 861, uniform(.106, .491), side, .36)
    f.put("soundings", y, -22.91, .716, seam)

    # Two different materials in the reef. The mixer responds to passing
    # close to a shelter and changes their relative colour from site to site.
    seam = 1.371
    span = 11.743 + seam
    y = pair(span)
    t = d.wave(span)
    field_noise(y, 187, 647, .192, .82 + .31 * np.sin(t * 1.741))
    field_noise(y, 673, 2107, .092, .684 + .18 * np.sin(t * 1.89), .29, 16.)
    # Snapping crustaceans. A bright impulse, two short reflections and
    # a soft after-rattle. Different cluster sizes and turn intervals.
    for _ in range(43):
        side = uniform(-.92, .92)
        power = uniform(.106, .384)
        t0 = uniform(.0, span - .51)
        count = rng.integers(1, 5)
        for i in range(count):
            a = d.wave(.142)
            click = f.contact(a, uniform(717., 1927.), .717, .197, "shell")
            click += .237 * f.texture(a, 1611, 5676) * d.env(a, .0006, .002, .027)
            pos = t0 + uniform(.018, .079) * i
            place(y, click, pos, power, side)
            place(y, click, pos + .017, power * .267, -.317 * side)
    for _ in range(19):
        vapor(y, uniform(.0, span - .88), .49, 21, 506, 1417, .266, uniform(-.61, .61))
    f.put("coral", d.butter(y, 3337.), -22.34, .637, seam)

    span = 8.916 + seam
    y = pair(span)
    t = d.wave(span)
    field_noise(y, 104, 398, .417, .71 + .24 * np.sin(t * 1.84))
    for i in range(24):
        span0 = uniform(.283, 1.714)
        x = d.wave(span0)
        friction = f.texture(x, 302., uniform(727., 1744.), 17., .37)
        friction *= d.env(x, span0 * .428, span0 * .539, span0)
        side = (-1) ** i * np.sin(x * 1.731 + .831) * .814
        pos = uniform(.0, span - span0)
        place(y, friction, pos, uniform(.093, .417), side)
        vapor(y, pos + .023, .297, 13, 238., 712., .374, side[0], .213)
    f.put("forests", y, -22.57, .64, seam)


def calls():
    """An unseen animal opens two resonant air sacs in counterpoint.

    Align a partial from each sac briefly on the held vowel. Separate
    their glissandi on release. Throat noise from the original Tide
    recording catches the interruptions of pressure between notes.
    """
    for k, (hz, contour, contour2) in enumerate([
            (99., [1.591, 1.31, 1.029, 1., .962, .647], [.98, 1.3, 1., 1.01, 1.117, 1.33]),
            (137., [.78, .892, 1.16, 1.241, 1.127, .873], [.94, 1.297, 1.18, 1.24, .83, .72]),
            (86., [1.33, 1.182, .897, 1.064, .916, .749], [1.21, 1.318, .901, 1.063, 1.187, 1.211])]):
        t = d.wave(3.137)
        y = pair(4.034)
        for j, line in enumerate([contour, contour2]):
            drift = np.interp(t, np.linspace(.0, t[-1], len(line)), line)
            vibration = 1. + .016 * np.sin(t * 18.14 + .71 * j) + .019 * np.sin(t * 8.3)
            f0 = hz * drift * vibration * (2.003 if j else 1.)
            tone = f.sine(f0, t) * .64
            for harmonic, gain in [(2.017, .47), (3.009, .291), (4.004, .131), (6.023, .056)]:
                tone += gain * f.sine(f0 * harmonic, t)
            tone *= (.76 + .23 * np.sin(t * 6.53 + .61 * j) + .079 * np.sin(t * 13.17 + j))
            tone *= d.env(t, .539 + .127 * j, 1.52 + .19 * j, 3.12)
            place(y, tone, .13 * j, 1. - .59 * j, (-1.) ** j * .341)
        throat = f.chop(tide, .47 + .816 * k, 2.098, .69, .413, .781, 88, 493)
        place(y, throat, .217, .071, .23)
        f.put("pelagic" + str(k), focus(cavity(y, .984, 1.617, 1717, .113), .652), -22.45, .661)


def bell_voice(span, base, contour, calf=False):
    """A lateral membrane supplies the breath. A second stiff membrane
    sounds the upper partial only near the centre of the vowel."""
    t = d.wave(span)
    pos = t / span
    guide = np.interp(pos, np.linspace(.0, 1., len(contour)), contour)
    # Small differences in pressure between the two sacs make a slow
    # beat before the sustained fifth. Keep each animal slightly rough.
    vibrato = 1. + .016 * np.sin(t * (41.1 if calf else 26.7)) + .007 * np.sin(t * 61.16)
    drift = .007 * d.norm(d.butter(rng.standard_normal(len(t)), 29.))
    f0 = base * guide * (vibrato + drift)
    breath = f.texture(t, 74. if not calf else 181., 1226., 13., .421)
    throat = f.chop(tide, .631, span, .715 if calf else .514, .17 * span, .31 * span, 71., 818.)
    y = breath * (.039 if calf else .056)
    f.add(y, throat, .0, .073)
    for partial, gain in [(1., .893), (2.007, .571), (3.003, .327), (4.011, .214), (5.018, .111)]:
        activation = 1. - (partial - 1.) * .18 * np.abs(2. * pos - 1.)
        if calf and partial > 2.:activation *= .713
        tone = f.sine(f0 * partial, t)
        y += gain * tone * activation
    secondary = f.sine(base * guide * (1.003 + .006 * np.sin(t * 19.4)) * 1.5, t)
    y += .276 * secondary * np.sin(np.pi * pos) ** 2
    y *= .819 + .103 * np.sin(t * 13.8) + .068 * np.sin(t * 21.12)
    y *= d.env(t, span * .146, span * .556, span)
    return y


def bells():
    y = pair(4.4)
    # A low D rises through the fifth, within one breath. The rough
    # original Tide recording is resonant here, unlike the smooth
    # calls farther out to sea.
    place(y, bell_voice(2.43, D / 4, [.67, .927, 1.02, .992, .943, .811]), .0, 1.)
    place(y, bell_voice(2.716, A / 4, [.616, .854, 1.003, 1.018, 1., .918, .704]), 1.117, .876)
    place(y, bell_voice(1.869, D / 2, [.774, .996, .968, .933, .832]), 1.576, .254, -.21)
    vapor(y, .111, .713, 37, 133., 719., .123, .23, .619)
    f.put("deepbell", focus(cavity(y, .687, 1.743, 1741., .117), .436), -19.79, .738)

    for up in (True, False):
        key = "bellrise" if up else "belldive"
        y = pair(.97)
        shape = [.516, .691, .824, .937, 1.09, 1.147] if up else [1.13, 1.064, .891, .731, .617, .517]
        place(y, bell_voice(.747, A * .84, shape, True), .0, 1.)
        vapor(y, .011, .523, 41, 491., 1517., .137, .27, .437)
        f.put(key, focus(cavity(y, .413, .711, 2461., .057), .433), -20.97, .689)

    t = d.wave(1.54)
    y = pair(1.54)
    # A sharp first vent of air and a softer intake, with a separate
    # envelope for the drops falling back around the head.
    field_noise(y, 116., 411., .71, d.env(t, .044, .12, .714), .286, 21.)
    field_noise(y, 381., 1737., .617, d.env(t, .114, .269, .913), .197, 13.)
    field_noise(y, 1517., 5864., .23, d.env(t, .194, .284, .927), .46, 31.)
    field_noise(y, 216., 627., .261, d.env(t, .753, .923, 1.323), .37, 13.)
    place(y, bell_voice(.627, D / 4, [.74, 1.04, .789, .574]), .0, .317)
    for sign in (-1., 1.):
        vapor(y, .158, .891, 114, 674., 4181., .371, sign * .71, .261)
        vapor(y, .638, .771, 34, 627., 3571., .243, sign * .69, .286)
    f.put("bellwake", focus(cavity(y, .214, .641, 3761.), .683), -21.74, .667)

    # Two adult voices approach D and A from opposite directions.
    # One calf crosses the octave and resolves on their upper ninth.
    y = pair(3.35)
    place(y, bell_voice(2.636, D / 4, [.618, .976, 1., .984, 1.029, .867]), .0, .83, -.36)
    place(y, bell_voice(2.456, A / 4, [1.417, 1.076, 1.01, 1., .984, .76]), .491, .723, .36)
    place(y, bell_voice(1.23, D, [.571, .821, 1.009, 1.147, .976], True), .553, .489)
    place(y, bell_voice(1.458, E / 2, [.923, .956, 1.002, 1.047, .831], True), 1.443, .38)
    for pos, hz, angle in [(.071, D, -.31), (.649, A, .39), (1.214, 2 * D, .19), (1.621, E, -.27)]:
        t = d.wave(1.577)
        place(y, f.contact(t, hz, 1., 1.84, "glass"), pos, .213, angle)
    vapor(y, .291, 2.214, 91, 318., 1907., .122, .19, .61)
    f.put("bellclear", focus(cavity(y, .716, 1.173, 2957., .074), .741), -21.16, .687)


def breaker():
    # Snout, broadside, then the wake closing over the back. Keep the
    # main impact centred for 3D playback. The two skirts of fine spray
    # have their own timing and fall at slightly different distances.
    span = 1.563
    t = d.wave(span)
    y = pair(span)
    for start, gain, pitch, width in [
            (.0, .51, 98., .147), (.114, 1., 62., .295),
            (.228, .736, 53., .434), (.353, .42, 77., .276)]:
        u = d.wave(width * 1.8)
        q = pitch * (.775 + .859 * np.exp(-22. * u))
        hit = f.sine(q, u) + .43 * f.sine(q * 1.704, u)
        hit += .914 * f.texture(u, 51., 354., 29., .581)
        place(y, hit * d.env(u, .008, .032, width), start, gain)
    field_noise(y, 211., 1308., .841, d.env(t, .057, .174, .834), .407, 31.)
    field_noise(y, 606., 4332., .499, d.env(t, .083, .211, 1.146), .427, 47.)
    field_noise(y, 63., 495., .629, d.env(t, .143, .334, 1.47), .331, 14.)
    for direction in (-1., 1.):
        vapor(y, .141 + direction * .068, 1.14, 162, 147., 3116., .367, .457 * direction, .419)
        vapor(y, .444 + direction * .044, .956, 95, 97., 723., .251, .557 * direction, .35)
    f.put("breaker", focus(cavity(y, .493, .891, 2801., .113), .498), -17.82, .796)


def preview(path):
    """A short audition tape. Gameplay spatialisation is rendered in Godot."""
    tape = []
    for key in ("plunge", "exhale1", "ping0", "fry0", "fry1", "fry2", "shoal1",
                "wash2", "lost_fin", "fins0", "reef_chime", "harbor0", "surge_chord",
                "pressure", "surface", "distance0", "pelagic0", "pelagic1", "pelagic2",
                "deepbell", "bellwake", "bellrise", "belldive", "bellclear"):
        tape.extend([f.bank[key][0], np.zeros((round(f.rate * .223), 2), dtype=np.int16)])
    wavfile.write(path, f.rate, np.concatenate(tape))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bank", type=Path, default=TARGET)
    parser.add_argument("--preview", type=Path)
    opt = parser.parse_args()
    # Changing one family of sounds leaves the other takes intact.
    global rng
    for seed, family in enumerate((turbulence, signalers, strings, open_sea, calls, bells, breaker)):
        rng = np.random.default_rng(370451 + seed)
        f.rng = np.random.default_rng(39532 + seed)
        f.rand = f.rng.uniform
        family()
    for key, (x, loop) in f.bank.items():
        assert x.shape[1] == 2 and x.dtype == np.int16
        assert int(np.max(abs(x.astype(np.int32)))) < 27900, key
        if not loop:
            assert not x[0].any() and not x[-1].any(), key
    assert sum(x.nbytes for x, _ in f.bank.values()) < 10 * 1024 * 1024
    f.encode(opt.bank)
    if opt.preview:
        preview(opt.preview)


if __name__ == "__main__":
    main()
