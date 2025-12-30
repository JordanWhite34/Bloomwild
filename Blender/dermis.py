"""Bake overlapping folds, lamellae and individual scale boundaries into RGBA.

Only used offline. Supply a folder of 1K CC0 displacement jpegs downloaded
from Poly Haven, named <id>.Displacement.1k.jpg. Details and credits in
Godot/assets/materials/Poly Haven.txt. Needs NumPy, SciPy and Pillow.
"""
from pathlib import Path
import sys
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as blur, map_coordinates as uv
SRC=Path(sys.argv[-1])
DST=Path(__file__).resolve().parents[1]/'Godot/assets/materials/dermis.png'
N=1024
shape=(N,N)
y,x=np.mgrid[0:N,0:N].astype('f')
rng=np.random.default_rng(591734)
def scale(a):
    a=a-np.mean(a)
    return a/np.std(a)
def disp(asset):
    return scale(np.array(Image.open(SRC/(asset+'.Displacement.1k.jpg')).convert('L'),'f'))
def light(a,r):
    return blur(a,r,mode='wrap')
def field(r):
    return scale(light(rng.normal(size=shape).astype('f'),r))
def read(a,v,u):
    return uv(a,[v,u],order=1,mode='grid-wrap')
def tonal(a):
    return np.clip(130.+scale(a)*41.,3.,253.).astype('uint8')
grain=disp('brown_leather')
pores=disp('leather_red_02')
sheet=disp('bark_willow_02')
bone=disp('cracked_red_ground')
plates=disp('mud_cracked_dry_03')
noise=field(18.)
swing=field(35.)*19.+field(4.)*1.33
# Concentric standing folds compress into fine wrinkles near a joint.
base=(x+6.*np.sin(y*.006135923*8.)+swing)*2.*np.pi/N
crease=np.abs(np.sin(base*15.+2.44*noise+.11*sheet))**.54
rib=read(sheet,y*.0+x,(y+7.*noise))
rumple=grain-light(grain,9.)
folds=.66*rumple+.59*grain+.71*crease-.29*noise+.19*field(6.)
folds+=.45*(rib-.6*light(rib,4.))
# A larger pattern of pores over the granular hide. Break up the seams
# between scales so the cell wall changes depth with local pressure.
cells=read(plates,y+1.29*field(6.),x+1.09*field(3.))
cells=.74*(cells-light(cells,6.))+.24*cells+.33*pores+.223*rumple
# Elongated mineral grain of keratin and the random ochre inclusions.
scute=.65*sheet+.212*rumple+.421*bone+.129*field(9.)
pigment=.38*field(7.)+.347*field(1.3)+.31*bone+.236*field(27.)+.12*grain+.184*pores
out=np.stack([tonal(a) for a in [folds,cells,scute,pigment]],axis=-1)
Image.fromarray(out).save(DST,compress_level=6)
