"""Derived island geology and moving cloud density for the Godot materials.

Uses the game's surveyed DEM. Re-run after highlands.py or an elevation edit.
Humidity follows actual runoff and leeward catchments. Cast from the horizon
in several directions to measure how much sky reaches each talus field.
"""
import numpy as np
from scipy import ndimage as nd
from highlands import N, SEED, pack, unpack


def blurred(a,width):
    return nd.gaussian_filter(a,width,mode="nearest",truncate=2.8)


def unit(a):
    return np.clip(a,0.,1.)


def smooth(a,lo,hi):
    t=unit((a-lo)/(hi-lo))
    return t*t*(3.-2.*t)


def erosion():
    high=np.frombuffer(unpack('relief.dat'),'<f4').reshape((N,N))
    # The corrosion shader samples world coordinates with half-texel borders.
    h=blurred(high,.89)[::2,::2].copy()
    size=h.shape[0]
    dy,dx=np.gradient(h)
    grade=np.hypot(dx,dy)/2.
    lid=np.zeros_like(h)
    for a in np.linspace(0.,6.2831853,12,endpoint=False):
        skyline=np.zeros_like(h)
        for d in [1,3,6,11,17,24,36,54,91,154]:
            di,dj=round(d*np.sin(a)),round(d*np.cos(a))
            field=np.roll(h,(-di,-dj),axis=(0,1))
            skyline=np.maximum(skyline,(field-h)/(2.*d))
        tilt=(dy*np.sin(a)+dx*np.cos(a))*.5
        lid+=np.arctan(np.maximum(.0,skyline-tilt))*(1./12)
    sky=1.-.851*unit(lid/.916)
    # D8 flow accumulation, downhill by construction. Move equal grades
    # fractionally to reduce streaking, preserving the small divides.
    delta=np.zeros_like(h)
    direction=np.zeros_like(h,np.int32)
    for di,dj in [(1,0),(0,1),(-1,0),(0,-1),(1,-1),(1,1),(-1,1),(-1,-1)]:
        out=np.roll(h,(-di,-dj),axis=(0,1))
        slope=(h-out)/(di*di+dj*dj)**.5
        better=slope>delta
        direction[better]=di*size+dj
        delta[better]=slope[better]
    channel=(np.arange(h.size,dtype=np.int32)+direction.ravel())%h.size
    catch=np.ones(h.size,np.float32)
    ordered=np.argsort(h,axis=None)[::-1]
    for i in ordered:
        j=channel[i]
        if j!=i:catch[j]+=catch[i]
    area=catch.reshape(h.shape)
    runoff=np.log1p(area)
    veins=unit(.419*(runoff-blurred(runoff,2.1))+.116*runoff)
    stains=unit(.246*veins+.663*blurred(veins,.48)+.176*blurred(veins,1.97))
    shoulder=blurred(h,4.14)
    spur=(h-shoulder)/(1.39+.91*grade)
    exposure=unit(.416+.396*spur+.065*(shoulder-blurred(h,13.73)))
    cliff=unit(.736*smooth(grade,.184,.986)+.194*smooth(grade,.034,.392)+.18*(exposure-.614))
    slope_coarse=blurred(grade,2.17)
    basin=unit((.619-exposure)*.762+blurred(stains,2.37)*.57+.076+.261*smooth(slope_coarse-grade,.0,.637))
    weather=unit(stains*.643+basin*.698)
    cover=unit(.275+.66*cliff+.041*np.abs(spur)-.214*basin)
    data=np.stack((sky,weather,cover,exposure),axis=2)
    print('Shelter',h.shape,np.round(np.mean(data[h>.18],axis=0),3))
    pack('weathering.dat',np.uint8(unit(data)*255.+.5).tobytes())


def scud():
    rng=np.random.default_rng(SEED+23721)
    n=128
    # Repeat on all three axes. The two channels hold distinct octave
    # bands so illumination and curl are sampled at different wavelengths.
    def fractal(freq):
        a=np.zeros((n,n,n),np.float32)
        for i,weight in enumerate([.548,.277,.121,.054]):
            m=freq*(2**i)
            coarse=rng.normal(0.,1.,(m,m,m)).astype('f4')
            octave=nd.zoom(coarse,n/m,order=3,prefilter=True,mode="grid-wrap",grid_mode=True)
            a+=octave*weight
        return unit((a-a.mean())*(.185/a.std())+.5)
    low=fractal(5)
    high=fractal(11)
    pack('scud.dat',np.uint8(np.stack((low,high),axis=3)*255.+.5).tobytes())


if __name__=='__main__':
    erosion()
    scud()

