"""Compile the coast and two bands of wind waves in world metres.

Run after any changes to the Highlands terrain or trees. The map covers
the same 3,200 metre square as the height survey. The game never traces
against an imported scene or depends on a runtime FFT.
"""
import json

import numpy as np
from scipy import ndimage as nd
from highlands import OUT, N, Z0, HALF, pack, unpack

SIZE = 1600
WIDTH = {"arch":6.2, "starTree":6.2, "ribbon":2.1, "mooncap":2.1,
         "rimepine":4.216, "reedfan":3.404, "sough":6.819, "windthorn":5.995}
RES = 512
LENGTH = 72.


def inlets():
    survey = np.frombuffer(unpack("relief.dat"), "<f4").reshape(N, N)
    # Sample centre heights and keep the near shore of narrow sand spits.
    base = nd.maximum_filter(survey, 2)[1::2, 1::2]
    coast = np.maximum(0., base)
    top = coast.copy()
    book = json.loads((OUT/"canopy.json").read_text())
    trees = np.frombuffer(unpack("canopy.dat"), "<f4", count=8*book["trees"]).reshape(-1,8)
    dx, dz = np.meshgrid(np.arange(-32,33), np.arange(-32,33))
    for kind,x,y,z,scale,angle,root,height in trees:
        k = book["kinds"][int(kind)]
        wide = WIDTH.get(k, max(.47, root*3.55/scale)) * scale
        # Tall landmarks have a knot of foliage high above open trunk.
        if height>55:wide = min(59., height*.237)
        a = min(32, max(1, int(np.ceil(wide*.5))))
        ix, iz = int((x+HALF)/2), int((z+Z0)/2)

        if ix-a<0 or iz-a<0 or ix+a>=SIZE or iz+a>=SIZE:continue
        grid = np.s_[32-a:33+a,32-a:33+a]
        xx = (ix+dx[grid])*2-HALF+1-x
        zz = (iz+dz[grid])*2-Z0+1-z
        r = (xx**2+zz**2)/max(.78, wide)**2
        h = y+height*(1.-.17*np.minimum(r,1.)**1.74)
        dest = top[iz-a:iz+a+1,ix-a:ix+a+1]
        np.maximum(dest,np.where(r<=1.,h,0.),out=dest)
    shore = nd.distance_transform_edt(base<=.12)*2.
    # Fetch is the distance to the first obstacle upwind. Cover from
    # nearby trees and surrounding ridges reduces the local chop further.
    u = np.arange(SIZE, dtype="f4")
    reach = np.full_like(top,165.)
    cover = np.zeros_like(top)
    for m in [3.,6.,10.,15.,22.,32.,46.,64.,89.,123.,161.]:
        a = np.clip(np.rint(u-m*.319).astype(int),0,SIZE-1)
        b = np.clip(np.rint(u-m*.385).astype(int),0,SIZE-1)
        up = top[np.ix_(b,a)]
        np.minimum(reach, np.where(up>.28, m, 180.), out=reach)
        np.maximum(cover, up/(m+4.), out=cover)
    def average(x,n):return nd.gaussian_filter(x,n,mode="nearest")
    fetch = .64*np.sqrt(average(reach,3.)/165.)+.36*np.clip(shore/29.,0.,1.)
    fetch *= .57+.43*np.exp(-average(cover,2.))
    fetch = np.clip(average(fetch,1.11),.0,1.)

    # Square root coding gives sub-decimetre precision at the waterline.
    r = np.sqrt(top / 384.)
    g = 1.-np.exp(-np.maximum(.0,top-coast)*.188)
    coast_range = np.sqrt(np.minimum(1.,shore/224.))
    chart = np.stack([r,g,fetch,coast_range],axis=-1)
    assert np.isfinite(chart).all() and chart.max() <= 1.01, top.max()
    print("Water", np.count_nonzero(shore>0.), "sheltered", (fetch[shore>0.]<.55).sum(), "high",top.max())
    return np.round(np.clip(chart,0.,1.)*255.).astype("u1")


def wind_sea(seed):
    # A periodic directional gravity-wave spectrum, evaluated analytically
    # for both partial derivatives. The short band breaks up long ridges.
    gen = np.random.default_rng(seed)
    kx,kz = np.meshgrid(np.fft.fftfreq(RES,LENGTH/RES)*np.pi*2,
                        np.fft.fftfreq(RES,LENGTH/RES)*np.pi*2)
    k = np.hypot(kx,kz)
    k[0,0]=1.e-4
    def slopes(c,spread,width,weight):
        mag = np.log(k/(np.pi*2/c))
        window = np.exp(-.5*(mag/width)**2)
        envelope = window*(spread+(1.-spread)*np.abs(kz/k)**weight)
        # The radial density of grid frequencies grows linearly with k.
        phasor = np.fft.fft2(gen.standard_normal((RES,RES)))
        h = phasor*envelope/(k*k)
        return np.stack([np.fft.ifft2(1j*q*h).real for q in (kx,kz)],axis=-1)
    low = slopes(6.93,.077,.643,8)
    high = slopes(1.42,.126,.596,4)

    waves = np.concatenate([low,high],axis=2)
    waves /= waves.std(axis=(0,1),keepdims=True)
    assert np.isfinite(waves).all() and np.max(np.abs(waves.mean(axis=(0,1)))) < .001
    return np.uint8(np.clip(127.5+waves*34.,0.,255.).round())


if __name__=="__main__":
    ocean = inlets()
    pack("windwater.dat",ocean.tobytes()+wind_sea(671197).tobytes())

