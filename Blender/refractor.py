"""Bake the moving caustic field of the Opal Sea.

A band limited gravity-wave surface repeats over 9.6 m and 8 s. Parallel
sunbeams refract through its two slopes and converge on a horizontal
receiver. Folded caustics retain the energy of all branches. The game
projects the distribution into world space and traces the sun shaft up to
the moving surface without running a fluid solver in the render loop.

Run with Python 3, numpy, scipy and zstandard. No scene or network needed.
"""
from pathlib import Path
import numpy as np
from scipy import ndimage as ndi, fft
import zstandard
import argparse

N=384
STEPS=72
SCALE=9.6
LENGTH=8.
FAR=3.65
EXTENT=4.
OUT=Path(__file__).resolve().parents[1]/'Godot'/'art'/'focusing.dat'

def generate(scale=3):
    rng=np.random.default_rng(777912)
    tau=2*np.pi
    n=N*scale
    y,x=np.ogrid[:n,:n]
    z=(y.astype('f')+.5)/n
    w=(x.astype('f')+.5)/n
    kx=fft.fftfreq(n).astype('f')[None,:]*(n*tau/SCALE)
    kz=fft.fftfreq(n).astype('f')[:,None]*(n*tau/SCALE)
    k=np.maximum(.01,np.hypot(kx,kz))
    freq=np.rint(np.sqrt(k*9.81)*LENGTH/tau).astype('f')
    spectra=np.exp(-(.088*k)**2)*(1.-np.exp(-(.47*k)**4))/(k**3.3)
    spectra*=.27+.73*((kx*.647+kz*.763)/k)**2
    h=rng.standard_normal((n,n),dtype='f')+1j*rng.standard_normal((n,n),dtype='f')
    h*=np.sqrt(spectra)*n
    h[0,0]=0.
    def energy(a):
        return fft.ifft2(a).real.std()
    h*=.078/np.sqrt(energy(h*kx)**2+energy(h*kz)**2)
    print('rms displacement %.2f cm' % (energy(h)*100.),flush=True)
    frames=[]
    for t in np.arange(STEPS,dtype='f')/STEPS:
        v=h*np.exp(-1j*tau*freq*t)
        dx=fft.ifft2(1j*v*kx).real
        dz=fft.ifft2(1j*v*kz).real
        inv=1/np.sqrt(1.+dx**2+dz**2)
        a=np.float32(1/1.333)
        b=(np.sqrt(1.-a*a*(1.-inv*inv))-a*inv)*inv
        r=(FAR/SCALE)*b/(a+b)
        px=((w+dx*r)*N-.5).ravel()
        pz=((z+dz*r)*N-.5).ravel()
        x0=np.floor(px).astype('i')
        z0=np.floor(pz).astype('i')
        fx=px-x0
        fz=pz-z0
        bins=np.zeros(N*N)
        for i,u in enumerate([1.-fx,fx]):
            for j,q in enumerate([1.-fz,fz]):
                cell=((z0+j)%N)*N+(x0+i)%N
                bins+=np.bincount(cell,u*q,minlength=N*N)
        light=ndi.gaussian_filter(bins.reshape(N,N),sigma=.524,mode='wrap')/(scale*scale)
        ray=(np.sqrt(np.minimum(EXTENT,light)/EXTENT)*255.).round().astype('u1')
        if len(frames)%12==0:
            print(len(frames),np.round(np.quantile(light,[0,.1,.5,.9,.99,1]),3),flush=True)
        frames.append(ray)
    return np.array(frames)
if __name__=='__main__':
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--output',type=Path,default=OUT)
    ap.add_argument('--scale',type=int,default=3)
    args=ap.parse_args()
    f=generate(args.scale)
    args.output.write_bytes(zstandard.ZstdCompressor(level=5).compress(f.tobytes()))
    print(args.output,args.output.stat().st_size)

