"""Bake the two cloud layers over Starfall.

Run after highlands.py and weathering.py. The inputs are the shipped metre
survey and the two-metre runoff and exposure map. No DEM downloads needed.
Output is one zstd-compressed, linear RGBA8 image. Each sample spans 16 m.
"""
import numpy as np
from scipy import ndimage as nd
from highlands import N, pack, unpack

STEP = 16
SIZE = 1 + (N - 1) // STEP


def ramp(x, lo, hi):
    t = np.clip((x - lo) / (hi - lo), 0., 1.)
    return t * t * (3. - 2. * t)


def mean(a, metres):
    return nd.gaussian_filter(a, metres / 4., mode="nearest", truncate=3.)


def atmosphere():
    # Work on a four-metre lattice. Water contributes to humidity at the
    # surface, regardless of what the seabed is doing below it.
    survey = np.frombuffer(unpack('relief.dat'), '<f4').reshape(N, N)
    h = np.maximum(0., survey[::4, ::4])
    del survey
    n = (N + 1) // 2
    landscape = np.frombuffer(unpack('weathering.dat'), 'u1').reshape(n, n, 4)
    sky = mean(landscape[::2, ::2, 0].astype('f4') / 255., 16.)
    drainage = mean(landscape[::2, ::2, 1].astype('f4') / 255., 13.)

    # Separate the relief of the catchment from the shape of individual
    # spurs. Cold air collects across the floor of a narrow gully.
    local = mean(h, 15.)
    shoulder = mean(h, 36.)
    basin = mean(h, 83.)
    relief = np.sqrt(np.maximum(0., mean(h*h, 83.) - basin*basin))
    hollow = shoulder - local
    trough = basin - local
    valley = ramp(trough + 1.18*hollow, -5., 18.)
    ridge = ramp(-trough - hollow, 3., 27.)
    upland = ramp(relief, 3., 26.)
    wet = ramp(drainage, .33, .66)
    shelter = 1. - ramp(sky, .57, .89)

    # The high cloud deck moves west and slightly south in the sky and
    # ground projection. Give the approaching air a windward lift. The
    # opposite slopes produce rain shadows and clear windows to summits.
    dz, dx = np.gradient(shoulder, 4.)
    lift = ramp(-.91*dx + .414*dz, -.22, .38)
    lee = 1. - ramp(-.91*dx + .414*dz, -.33, -.056)
    shelf = 13. + .424*shoulder + .379*basin + .276*relief + 5.7*lift
    # Catch shallow eddies just above the shoulders of high passes.
    shelf = np.minimum(147., np.maximum(shelf, local+5.))
    crest = (1. - .77*ridge) * (1. - .62*lee)
    bank = (.061 + .429*upland + .181*valley + .397*lift + .152*shelter) * crest
    # Keep a field held to a mountain face, broken around the spurs.
    rise = np.hypot(dx, dz)
    folds = ramp(hollow, -5., 6.)
    bank *= (.338 + .389*upland + .334*ramp(rise, .055, .36)) * (.686 + .483*folds)

    # Clear the plateau tops and the open ocean. Concentrate denser
    # ground mist in damp saddles and along connected stream corridors.
    pool = 7. + .84*local + .086*shoulder - .32*np.maximum(hollow, 0.)
    pool = np.clip(pool, 4., 147.)
    seep = (.041 + .32*wet + .24*shelter + .43*valley) * (1. - .91*ridge)
    seep *= (.39 + .394*upland + .283*shelter + .313*wet)
    fields = np.stack((pool, shelf, 255.*seep, 255.*bank), axis=2)
    stride = STEP//4
    pixels = np.clip(fields[::stride, ::stride], 0., 255.).round().astype('u1')
    assert pixels.shape == (SIZE, SIZE, 4)
    return pixels


if __name__ == '__main__':
    image = atmosphere()
    print('Valley floor, condensation height, pool strength, windward lift')
    print('Low, median and high', np.percentile(image, [5,50,95], axis=(0,1)))
    pack('stratus.dat', image.tobytes())
