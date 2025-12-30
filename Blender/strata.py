"""Plane intersections and irregular surface erosion shared by stream
ledges and the free-standing rocks. This module has no Blender dependency
so Blender/streams.py can still write the game binaries on its own.
"""
from functools import lru_cache
from math import tau, sin, cos
from random import Random
import numpy as np

gold=2.399963

@lru_cache(maxsize=80)
def grid(a,b,c):
    """The same vertex indices join every panel of a block, including
    the beveled shoulders and crown. The position index fields are
    cached. All deformation is applied to a per-rock copy.
    """
    pts=[]
    tris=[]
    lookup={}
    count=(a,b,c)
    for axis in (0,1,2):
        u=(axis+1)%3
        v=(axis+2)%3
        for s in (-1,1):
            start=[]
            for i in range(count[u]+1):
                for j in range(count[v]+1):
                    item=[0,0,0]
                    item[axis]=count[axis] if s>0 else 0
                    item[u]=i
                    item[v]=j
                    key=tuple(item)
                    if key not in lookup:
                        lookup[key]=len(pts)
                        pts.append(item)
                    start.append(lookup[key])
                    if i==0 or j==0:continue
                    e,f,g,h=start[-count[v]-3],start[-2],start[-1],start[-count[v]-2]
                    if s<0:f,h=h,f
                    if (i+j+s)%2:
                        tris.extend(((e,f,g),(g,h,e)))
                    else:
                        tris.extend(((e,f,h),(f,g,h)))
    return np.asarray(pts)*2./count-1.,np.asarray(tris,dtype=np.int32)


def weather(pts,layer,seed,form,wear,cut):
    """Work along rays from the heart of a jointed stone to its surface.
    Oblique plane intersections make chipped corners and differing joint
    angles. The ribs are cut after the main planes. A layer's exposed
    tip erodes faster on the windward face than under an overhang.
    """
    r=Random(seed)
    f=r.uniform
    phase=f(0.,tau)
    # Side fractures. Two neighboring faces never have the same lean.
    planes=[]
    pillar=form in ('basalt','vents')
    if pillar:
        count=6 if form=='basalt' else 5
        for i in range(count):
            az=phase+tau*(i+f(-.061,.061))/count
            planes.append((cos(az),f(-.091,.073),sin(az)))
    else:
        for s in (-1.,1.):
            planes.append((s,f(-.217,.11),f(-.26,.24)))
            planes.append((f(-.211,.22),f(-.218,.15),s))
            for q in (-1.,1.):
                theta=f(.423,1.117)
                trim=f(.827,1.047)
                planes.append((s*cos(theta)*trim,f(-.161,.214),q*sin(theta)*trim))
    planes.extend(((f(-.233,.167),1.,f(-.121,.19)),(f(-.091,.16),-1.,f(-.134,.13))))
    for i in range(4 if pillar else 9):
        theta=phase+gold*i
        elevation=f(.354,1.182)
        k=f(.752,.847) if pillar else f(.791,1.221)
        if form in ('flint','shingle'):k+=.067
        planes.append((cos(theta)*cos(elevation)*k,(-1 if i%4==3 else 1)*sin(elevation)*k,
                       sin(theta)*cos(elevation)*k))
    # A narrow pale edge indicates a facet meeting a second nearby face.
    project=pts@np.transpose(planes)
    scale=project.max(axis=1)
    gap=scale-np.partition(project,-2,axis=1)[:,-2]
    edge=np.exp(-19.*gap)
    corner=np.exp(-34.*gap)
    scale=np.maximum(.581,scale+.021*corner)
    pos=pts/scale[:,None]
    x,y,z=pos.T.copy()
    t=phase+2.57*x-1.054*z+1.17*y
    ripple=np.sin(7.219*x-5.46*z+1.817*y+phase)*np.cos(2.57*x+3.77*y+phase)
    fold=np.sin(t+1.714*z-.68*x)*np.sin(x*2.13-1.739*z+.744*phase)
    grade=(y+.116*x-.133*z+.107*fold)/layer+phase
    crest=.5+.5*np.sin(grade*tau+.477*ripple)
    die=(crest**4)*(.71+.269*np.sin(t*1.658+z))
    wane=.81+.247*np.cos(2.61*z+phase+1.12*x)
    chip=np.sin(9.27*x+3.511*y+6.842*z+phase)*np.cos(3.11*z-12.37*y+.168*x)
    loss=(.24*chip+.381*ripple+.447*fold-.767*die)*wear
    amp=1.+wane*loss
    # The softened ironstone of a hoodoo has a neck beneath the harder cap.
    if cut=='waist':amp*=.798+.436*y*y+.096*np.sin(y*6.26+t*.47)
    if cut=='tip':amp*=1.-.536*y+.065*np.cos(3.76*y)
    if cut=='heel':amp*=1.-.34*y+.086*np.sin(3.47*y+phase)
    if cut=='plinth':amp*=1.+.173*y
    if form=='tufa':
        # Small protected cups retain rain and lime deposits.
        cups=.5+.5*np.cos(5.38*z+5.173*x-4.36*y+phase)*np.cos(6.62*x+8.33*y-.814*z)
        loss=.14*cups**5
        amp-=loss
        die+=4.*loss
    pos[:,0]*=amp
    pos[:,2]*=amp
    pos[:,1]+=wear*(.384*ripple+.164*chip+.231*fold)*(.524+.476*np.abs(y))
    mask=np.clip(.461+.37*fold+.114*ripple+.251*die-.148*y-.17*z,.0,1.)
    light=.968+.067*edge+.083*fold+.064*ripple+.047*chip-.139*die+.097*y
    light*=np.clip(.887+.232*y,.627,1.)
    if form=='flint':
        light+=.337*np.clip(.7*x+.48*y+.3*ripple+.125*fold-.146,.0,1.)
    # The geometry and contact shading use the same field.
    return pos,np.clip(light,.396,1.388),mask
