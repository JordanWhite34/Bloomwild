"""Sculpt Longwater, the broad lowland reach above Reed Bay.

Run after generating the island. Only the source rectangle is needed to
repeat the sculpt. The 50 cm height grid drives both rendering and physics.
"""
from pathlib import Path
import json
import numpy as np

ROOT=Path(__file__).resolve().parents[1]/'Godot'
PATH=ROOT/'assets/terrain/island.map'
OUT=ROOT/'art/highlands'
CACHE=OUT/'glen_source.dat'
N=801
Z0,Z1,X0,X1=421,551,311,410
def smooth(a,b,t):
    w=np.clip((t-a)/(b-a),0.,1.)
    return w*w*(3.-2.*w)

def trace(z):
    # A cut bank on the outside of each bend, an exposed gravel shelf inside.
    x=-18.73-1.62*np.sin((z-4.5)*.220)-1.01*np.sin((z+1.3)*.127)
    width=2.872+.58*np.sin(z*.577-.25)+.625*np.cos(z*.271+1.82)+.262*np.cos(z*.819)
    width+=.712*np.exp(-np.square((z-3.)/5.7))-.839*smooth(28.,41.,z)
    width*=1.-.882*smooth(38.4,43.23,z)
    top=.31+.0117*z+.17*np.tanh((z+3.28)/2.281)+.154*np.tanh((z-14.02)/1.7)+.093*np.tanh((z-27.06)/1.64)
    top+=.197*smooth(39.,43.,z)
    top+=.131*(1.-smooth(9.,21.,z))+.078*(1.-smooth(-3.,2.,z))
    return np.stack([x,z,width,top],axis=-1)
def build():
    OUT.mkdir(exist_ok=True,parents=True)
    data=bytearray(PATH.read_bytes())
    tiles=np.frombuffer(data,dtype='<f4',count=N*N).reshape((N,N))
    field=tiles[Z0:Z1,X0:X1]
    if not CACHE.exists(): CACHE.write_bytes(field.tobytes())
    field[:]=np.fromfile(CACHE,'<f4').reshape(field.shape)
    pre=field.copy()
    z,x=np.mgrid[Z0:Z1,X0:X1]*.5
    x-=200.
    z-=224.
    track=trace(np.linspace(43.,-6.81,507))
    d=np.full_like(z,99.)
    water=np.zeros_like(z)
    half=np.zeros_like(z)
    for xx,zz,r,y in track:
        side=np.hypot(x-xx,z-zz)
        closer=side<d
        water[closer]=y
        half[closer]=r
        d=np.minimum(d,side)
    margin=d-half
    ragged=.233*np.sin(z*1.81+x*.623)+.219*np.sin(x*4.8-z*1.11)+.133*np.cos(x*4.+z*5.2)
    margin+=ragged*.51
    bed=water-.362*(1.-smooth(-2.12,.0,margin))-.138*(1.-smooth(-.81,.08,margin))
    bed+=.107*np.sin(x*1.173+z*.293)*(1.-smooth(-1.36,-.03,margin))
    bed+=.077*ragged
    shoal=.216*smooth(-.25,1.17,margin)+.124*smooth(.12,2.69,margin)
    # Grade eroded banks into the surrounding grass. Vary the width of
    # exposed mud, then stitch the outlet into the original ocean floor.
    field[:]=np.minimum(pre+.68,bed+shoal)
    oldweight=smooth(.34,3.7+.54*np.sin(z*.813),margin)
    field+=oldweight*(pre-field)
    edge=smooth(-7.28,-4.57,z)
    field[:]=np.minimum(field,pre)*(1.-edge)+field*edge
    field+=(pre-field)*smooth(42.391,43.518,z)
    # Broken shoulders on either side, clear footing through the centre.
    for cx,cz,h,wx,wz in [(-4.4,15.,1.55,3.13,6.2),(-2.1,30.,2.18,7.21,5.58),(-31.7,25.,1.822,5.71,8.23),(-8.83,2.76,.91,2.41,3.91),(-29.,-4.5,1.027,2.9,4.65)]:
        l=np.square((x-cx)/wx)+np.square((z-cz)/wz)
        field+=h*(1.-smooth(.0,2.83,l))*(.71+.134*np.sin(z*1.22+.87*x)+.074*np.cos(x*2.06+z*.394)+.151*ragged)
    fade=smooth(-42.,-37.,x)*(1.-smooth(-3.04,2.,x))*smooth(-11.,-7.,z)*(1.-smooth(45.,49.,z))
    field[:]=pre+(field-pre)*fade
    PATH.write_bytes(data)
    runs=trace(np.linspace(43.,-6.81,76))
    (OUT/'longwater.json').write_text(json.dumps(np.round(runs,6).tolist(),indent=1)+'\n')
    print('Longwater',runs.shape,'height range',runs[:,3].min(),runs[:,3].max(),'changed soundings',np.count_nonzero(field!=pre))
if __name__=='__main__':build()
