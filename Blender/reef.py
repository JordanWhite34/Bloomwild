"""Starfall reef library. Generate from the Bloomwild source root with

    blender -b --factory-startup --python-exit-code 1 --python Blender/reef.py

Use Blender/export_assets.py to export edited meshes alone. The two detail
levels are sampled from the same growth curves. All distances are metres.
Positive Y is up in the construction functions. The plates, toothed margins
and individual pinnae are real geometry. Tissue relief, pores, scars and
smaller tears are drawn below in the local coordinates of each organ.
"""
from pathlib import Path
from math import pi, tau, cos, sin, sqrt, exp
from random import Random
import json
import sys
import numpy as np
try:
    import bpy
except ImportError:
    bpy = None

BASE = Path(__file__).resolve().parent
OUT = BASE.parent/'Godot'/'art'/'reef'
OUT.mkdir(exist_ok=True, parents=True)
UP = np.array((0., 1., 0.))
X = np.array((1., 0., 0.))
Z = np.array((0., 0., 1.))
ZERO = np.zeros(3)
CHARTS = ['Ribbon', 'Bladder', 'Eelgrass', 'Feather', 'Calices',
          'Sponge', 'Palps', 'Pecten']


def unit(p):
    return p / np.maximum(1.e-11, np.linalg.norm(p, axis=-1, keepdims=True))


def mix(a, b, q):
    return a+(b-a)*q


def smooth(a, b, x):
    u = np.clip((x-a)/(b-a), 0., 1.)
    return u*u*(3.-2.*u)


def ray(angle):
    return np.array((cos(angle), 0., sin(angle)))


def rgb(c):
    return np.array(bytes_from_hex(c), dtype=float)/255.


def bytes_from_hex(c):
    return list(bytes.fromhex(c))


def tissue_chart(cell):
    """Four channels of relief, reflected light, mineral deposits and cutout.

    Each organ has an eight pixel gutter to survive grazing views. Tile
    horizontally for tubes so pores and growth rings meet at their seams.
    A channel's mean value is neutral at 0.5 except the cutout coverage.
    """
    rng = np.random.default_rng(39173+cell*3911)
    y,x = np.indices((512,256),dtype='f')
    u = (x-7.5)/240.
    v = (y-7.5)/496.
    t = np.clip(v,0.,1.)
    s = 2.*u-1.
    a = np.abs(s)
    vals = np.pi*2.

    def noise(h,w,sh=0.,sv=0.):
        f = (u+sh)*w
        g = (v+sv)*h
        cx,cy = np.floor(f).astype('i'), np.floor(g).astype('i')
        dx,dy = smooth(.0,1.,f-cx), smooth(.0,1.,g-cy)
        table = rng.standard_normal((h,w)).astype('f')
        return mix(mix(table[cy%h,cx%w],table[cy%h,(cx+1)%w],dx),
                   mix(table[(cy+1)%h,cx%w],table[(cy+1)%h,(cx+1)%w],dx),dy)

    def pits(ny,nx,jitter=.68,warp=.01):
        # Local cell distance, including neighbours, for irregular mouths.
        q = (u+warp*wash)*nx
        r = (v+warp*.63*broad)*ny
        ix,iy = np.floor(q).astype('i'), np.floor(r).astype('i')
        tab = rng.uniform(.5-.5*jitter,.5+.5*jitter,(ny,nx,3)).astype('f')
        sq = np.full(u.shape,32.,dtype='f')
        for dx in [-1,0,1]:
            for dy in [-1,0,1]:
                xx,yy,scale = np.moveaxis(tab[(iy+dy)%ny,(ix+dx)%nx],-1,0)
                d = ((q-(ix+dx+xx))**2+(r-(iy+dy+yy))**2)*(.71+.66*scale)
                sq = np.minimum(sq,d)
        return np.sqrt(sq)

    wash = noise(6,5)
    broad = noise(12,7)
    speck = noise(63,37)
    cellnoise = noise(171,94)
    grain = rng.standard_normal(u.shape).astype('f')
    relief = .421+.033*broad+.039*speck+.024*cellnoise+.019*grain
    value = .489+.041*wash+.046*broad+.048*speck+.045*cellnoise+.036*grain
    deposit = .39+.11*wash+.047*speck+.056*cellnoise
    cut = np.ones_like(u)

    if cell in (0,2,3):
        # Meristematic folds run to the edges along the blade's fibres.
        chord = a+.018*broad+.011*speck
        midrib = 1.-smooth(.013,.099,chord)
        ridges = u+.013*wash+.003*broad+.013*np.cos(7.*v)
        cord = noise(7,37,ridges-u)
        seam = .5+.5*np.cos(vals*(ridges*15.+.04*speck))
        edge = smooth(.82,1.,chord)
        lozenge = v*33.-np.abs(chord)**1.4*1.44+.29*wash+.117*broad
        ribs = smooth(.68,.98,np.cos(vals*lozenge))*smooth(.08,.39,a)
        freckles = smooth(.87,1.67,cellnoise+.39*speck)
        relief += .21*midrib+.083*seam+.048*cord+.036*ribs-.087*freckles
        value += .036*seam+.124*midrib+.056*cord-.073*freckles+.094*edge-.095*ribs
        deposit += .492*freckles+.21*edge-.19*midrib
        if cell==0:
            # Ragged bites grow along a vein. Small perforations become
            # oblong as the distal tissue stretches.
            damage = np.zeros_like(t)
            for _ in range(25):
                side = rng.choice([-1.,1.])
                height = rng.uniform(.14,.975)
                width = rng.uniform(.075,.29)
                axis = rng.uniform(.006,.021)
                d = (s-side)/width
                e = (v-height-.033*(a-.9)-.0017*speck)/axis
                damage = np.maximum(damage,1.-smooth(.86,1.04,d*d+e*e))
            for _ in range(18):
                side = rng.choice([-1.,1.])
                height = rng.uniform(.39,.972)
                d = (s-side*rng.uniform(.34,.91))/rng.uniform(.012,.079)
                e = (v-height-.011*(a-.9))/rng.uniform(.004,.012)
                damage = np.maximum(damage,1.-smooth(.81,1.11,d*d+e*e+.213*cellnoise))
            cut = np.minimum(cut,1.-damage)
            deposit += .21*(damage>.08)
        if cell==3:
            # A cleft at the leading edge of the pinnule leaves both barbs.
            beards = np.cos(vals*(42.*v-1.33*a+.051*broad))
            cut = 1.-smooth(.93,1.004,a-.166*beards+.047*speck)
    elif cell==1:
        # Longitudinal stipe fibres and raised seams on the gas bladder.
        grooves = noise(8,41, .019*wash)
        seam = .5+.5*np.cos(vals*(13.*u+.077*wash+.026*broad))
        relief += .063*grooves+.12*seam
        value += .077*grooves+.026*seam
        deposit += .26*smooth(.66,1.6,cellnoise)
    elif cell in (4,5):
        pores = pits(16,11,.62,.011) if cell==4 else pits(37,18,.85,.019)
        rim = np.exp(-((pores-.298)/.096)**2)
        hole = 1.-smooth(.132,.257,pores)
        dent = 1.-smooth(.142,.392,pores)
        relief += .274*rim-.356*hole-.095*dent
        value += .107*rim-.316*hole-.087*dent
        deposit += .25*rim+.337*hole
        if cell==5:
            # Smaller inhalant pores perforate the connective spongin.
            dots = 1.-smooth(.04,.28,pits(86,52,.79,.004))
            scar = 1.-smooth(.001,.114,np.abs(speck+.48*broad-.091))
            relief += .049*scar-.153*dots
            value += .053*scar-.097*dots
        else:
            ring = smooth(.62,.966,np.cos(9.*vals*v+wash))
            value += .084*ring
            # The fourth chart carries a second, much finer living tissue
            # in alpha. Interlocking fans grow across the larger gorgonian
            # forks. Their openings elongate in the direction of growth.
            # A normal calyx samples only RGB from the same chart.
            a=(u+.012*wash+.003*speck+.019*np.sin(8.3*v))*34.
            b=(v+.009*broad+.002*cellnoise+.017*np.cos(11.2*u))*24.
            i=np.floor(a).astype('i')
            j=np.floor(b).astype('i')
            seeds=rng.uniform(.07,.93,(24,34,2))
            first=second=np.full(a.shape,37.)
            for dx in (-1,0,1):
                for dy in (-1,0,1):
                    du,dv=np.moveaxis(seeds[(j+dy)%24,(i+dx)%34],-1,0)
                    gap=np.hypot(a-i-dx-du,b-j-dy-dv)
                    second=np.minimum(second,np.maximum(first,gap))
                    first=np.minimum(first,gap)
            girth=.175+.017*speck+.025*wash+.021*cellnoise
            edge=second-first
            cut=1.-smooth(girth-.065,girth+.066,edge)
            # Thin the proximal runner and erode ragged growing tips.
            cut*=smooth(.113,.231,t+.024*wash+.012*speck)
            cut*=1.-smooth(.898,.988,t+.023*broad+.013*speck)
            ledge=1.-smooth(.046,.242,edge)
            relief+=.186*ledge
            value+=.059*ledge
            deposit+=.124*(1.-smooth(.08,.197,edge))
    elif cell==6:
        spot = smooth(.76,1.56,speck+.39*cellnoise)
        neck = np.sin(vals*(v*8.7+.47*wash))
        relief += .067*neck+.11*spot
        value += .054*neck+.154*spot
        deposit += .22*spot+.084*neck
    else:
        folds = .5+.5*np.sin(vals*(19.*u+.231*v+.053*broad))
        shells = .5+.5*np.sin(vals*(24.*v+.096*speck+.344*wash))
        relief += .257*folds+.053*shells
        value += .138*folds-.077*shells
        deposit += .27*shells-.029*folds
    return np.clip(255.*np.stack([relief,value,deposit,cut],axis=-1),0.,255.).astype('uint8')


def store_mipmaps(path,plate):
    """Godot RGBA8 concatenated mip chain. Lowpass before decimation so
    small radial filaments, chromatic shifts and tears recede cleanly."""
    with path.open('wb') as target:
        target.write(plate.tobytes())
        m=plate.astype('uint16')
        fan=plate[512:,:256,3]
        q=np.mean(fan<126)
        while len(m)>1:
            m=(m[::2,::2]+m[1::2,::2]+m[::2,1::2]+m[1::2,1::2]+2)//4
            mip=m.astype('uint8')
            # Preserve the fraction covered by gorgonian tissue at
            # minification. Average the unconstrained levels, adjusting
            # only the final alpha written for each local chart.
            if len(m)>=32:
                lace=mip[len(m)//2:,:len(m)//4,3]
                factor=126./max(58.,np.quantile(lace,q))
                lace[:]=np.minimum(255.,lace*factor).astype('uint8')
            target.write(mip.tobytes())


def atlas():
    plate = np.zeros((1024,1024,4),np.uint8)
    for i in range(8):
        y,x=divmod(i,4)
        plate[512*y:512*y+512,256*x:256*x+256]=tissue_chart(i)
    path = OUT/'tissue.dat'
    store_mipmaps(path,plate)
    return plate


class Colony:
    def __init__(self, name, low=False):
        self.name = name
        self.low = low
        self.patch = []
        self.volumes = []

    def add(self, points, faces, uv, tile, flex, color, light=.0):
        shape = points.shape[:-1]
        coords = np.broadcast_to(uv,shape+(2,))
        fixed = np.broadcast_to(color,shape+(3,))
        data = np.stack([coords[...,0],np.broadcast_to(tile,shape),
                         np.broadcast_to(flex,shape),coords[...,1],np.broadcast_to(light,shape)],axis=-1)
        self.patch.append((points.reshape(-1,3),faces.reshape(-1,3),
                           fixed.reshape(-1,3),data.reshape(-1,5)))

    def grid(self,p,uv,tile,flex,color,light=.0,reverse=False,wrap=False):
        n,m = p.shape[:2]
        raw = np.arange(n*m).reshape(n,m)
        if wrap:
            raw = np.column_stack((raw,raw[:,:1]))
        a=raw[:-1,:-1]
        b=raw[:-1,1:]
        c=raw[1:,:-1]
        d=raw[1:,1:]
        # Columns run around each section. Row indices advance along
        # its axis. This gives an outward normal from u cross v.
        f = np.stack([a,b,c,b,d,c],-1).reshape(-1,3)
        self.add(p,f[:,::-1] if reverse else f,uv,tile,flex,color,light)

    def buffers(self):
        offsets=np.cumsum([0]+[len(p) for p,_,_,_ in self.patch[:-1]])
        xyz=np.vstack([p for p,_,_,_ in self.patch])
        faces=np.vstack([f+offset for offset,(_,f,_,_) in zip(offsets,self.patch)])
        fixed=np.vstack([c for _,_,c,_ in self.patch])
        extra=np.vstack([d for _,_,_,d in self.patch])
        assert np.isfinite(xyz).all() and np.isfinite(fixed).all() and np.isfinite(extra).all(),self.name
        edges=xyz[faces[:,1:]]-xyz[faces[:,:1]]
        area=np.linalg.norm(np.cross(edges[:,0],edges[:,1]),axis=1)
        if (area<1.e-10).any():
            raise ValueError((self.name,'zero area triangles',np.count_nonzero(area<1.e-10)))
        return xyz,faces,np.clip(fixed,.0,1.),extra

def path_frame(points,first=X):
    # Parallel transport an approximately circular profile, including
    # through hooks approaching or crossing a vertical tangent.
    tangents=unit(np.gradient(points,axis=0))
    u = first if abs(np.dot(first,tangents[0]))<.94 else Z
    side = []
    for t in tangents:
        u = unit(u-t*(u@t))
        side.append(u)
    a=np.array(side)
    return a,np.cross(tangents,a)


def tube(ob,centres,radii,n,ca,cb,tile=1,joint=.0,emission=.0,phase=.0,
         ridges=.0,axis=X,turn=.0,bulge=1.,colours=None,fractions=None):
    points=np.array(centres)
    a,b=path_frame(points,axis)
    t=np.linspace(.0,1.,len(points)) if fractions is None else np.array(fractions)
    q=np.arange(n+1)/n
    angles=tau*q[None,:]+turn*t[:,None]
    p=np.cos(angles)[...,None]*a[:,None,:]+np.sin(angles)[...,None]*b[:,None,:]*bulge
    r=np.array(radii).reshape(-1,1)*(1.+ridges*np.sin(4.*angles+3.*t[:,None]+phase))
    g=points[:,None,:]+p*r[...,None]
    c=mix(ca,cb,t[:,None]) if colours is None else np.array(colours)
    shade=1.+.052*np.cos(angles*3.+phase+.54*t[:,None])
    uv=np.stack(np.broadcast_arrays(q,t[:,None]),-1)
    ob.grid(g,uv,tile, np.asarray(joint).reshape(-1,1),c[:,None,:]*shade[...,None],
            np.asarray(emission).reshape(-1,1))


def flex(y):
    return np.maximum(.0,y)**1.21*.089


def tendril(ob,base,tip,bow,r0,r1,a,b,steps=5,sides=6,**kw):
    t=np.linspace(.0,1.,steps)
    p=mix(base,tip,t[:,None])+bow*(np.sin(pi*t)[:,None])
    tube(ob,p,mix(r0,r1,t),sides,a,b,**kw)
    return p


def stalk_foot(ob,rng,radius,col,number=7):
    if ob.low:return
    for i in range(number):
        az=ray((i+rng.random()*.448)*tau/number)
        length=radius*rng.uniform(.75,1.45)
        root=az*length-UP*.147
        deflect=ray(i*1.473)*radius*.231
        curve=np.array([UP*.19,.7*UP*.147+az*.12*length,
                        (az*.364+UP*.13)*length+deflect,az*.89*length+UP*.029,root])
        tube(ob,curve,[.042,.032,.027,.015,.004],5,col*.791,col*.557,ridges=.062)


def ribbon(ob,base,away,length,width,lift,droop,twist,phase,ca,cb,chart,
           sections,columns,weight=1.,split=False,fold=.15,lum=.0,root_flex=.0):
    """A cupped lamina on a torsioned midrib. The lee and exposed margins
    have different notches. Each tooth moves with the underlying rib.
    """
    t=np.linspace(.0,1.,sections)
    q=np.linspace(-1.,1.,columns)
    tangent=unit(np.cross(UP,away))
    yaw=phase+.619
    if chart==0:
        curve=.664*t+.157*t*t+.104*np.sin(1.22*pi*t)
        height=t*lift+.121*np.sin(1.812*pi*t)-droop*t**2.43
        height+=.049*t*np.sin(10.347*t+phase)
        half=.124+.711*np.sin(pi*t**.817)**.539+.104*t
    elif chart==2:
        curve=.153*t+.735*t**2.41
        height=t*lift-droop*t**2
        half=.086+.891*(1.-t**3)**.55
    else:
        curve=.818*t+.166*t**2
        height=t*lift+.138*np.sin(pi*t)-droop*t*t
        half=.051+.954*np.sin(pi*t**.93)**.721
    arc=base+length*(curve[:,None]*away+height[:,None]*UP)
    bend=(np.sin(4.68*t+yaw)-sin(yaw))*t*.093
    curl=t*np.sin(7.73*t+yaw)*(.047 if chart==0 else .017)
    arc+=length*(bend[:,None]*tangent+curl[:,None]*UP)
    d=unit(np.gradient(arc,axis=0))
    # Remove a potential reversal where a broad kelp blade turns down.
    side=unit(tangent[None,:]-d*(d@tangent)[:,None])
    across=np.cross(d,side)
    phi=phase*.15+t*twist+np.sin(5.31*t+phase)*.347
    l=side*np.cos(phi[:,None])+across*np.sin(phi[:,None])
    h=np.cross(d,l)
    sides=t[:,None]*0.+q
    along=t[:,None]+q*0.
    irregular=.4*np.sin(7.24*along+1.34*np.sign(sides)+phase)+.29*np.sin(21.*along+phase)
    if chart==0:
        saw=.5+.5*np.cos(61.24*along+2.73*np.sign(sides)+phase)
        shred=.0 if not split else .48*(np.cos(17.31*along+phase+np.sign(sides))>.874)
        margin=1.+.147*irregular-(saw*.173+shred)*(sides**4)
    else:
        margin=1.+.094*irregular
    lengthwise=sides*half[:,None]*margin
    corrugation=fold*(.671+np.sin(9.682*along+phase))
    pleat=(corrugation+.112*np.cos(3.*sides+phase))*sides**2
    pleat+=.137*np.sin(19.13*along+phase+3.11*sides)*sides**2
    pleat+=.062*(1.-np.abs(sides))
    p=arc[:,None,:]+width*(l[:,None,:]*lengthwise[...,None]+
                            h[:,None,:]*(half[:,None]*pleat)[...,None])
    tone=mix(ca,cb,smooth(.0,1.,t)[:,None])[:,None,:]
    tone=tone*(.946+.113*sides*sides+.073*irregular)[...,None]
    uv=np.stack([sides*.5+.5,along],axis=-1)
    sway=flex(p[...,1])*weight+length*along**1.44*(.063 if chart==0 else .103)*weight
    sway+=root_flex*(1.-along)**2
    ob.grid(p,uv,chart,sway,tone,lum*along**2)


def kelp(ob,kind):
    """Three buoyant crowns growing from a common holdfast. Young
    blades follow the stipe and older ones loop over into the current.
    Sample the same axes on both sides of each detail transition.
    """
    rng=Random(4529+kind*39)
    base,tip=[
        ('493620','c69e41'),('3b3820','a9a449'),('56291e','b87139')
    ][kind]
    root=rgb(base)
    yellow=rgb(tip)
    phase=rng.uniform(.0,tau)
    count=[(12,8,6),(15,10,7),(11,7,7)][kind]
    metre=[3.46,4.56,2.514][kind]
    size=[(1.,.742,.523),(1.,.783,.692),(1.,.794,.72)][kind]
    for j in range(3):
        height=metre*size[j]
        azimuth=phase+(2.363+.243*kind)*j
        outer=ray(azimuth)
        lateral=ray(azimuth+pi*.5)
        stretch=[.131,.644,.734][j]
        pigment=[1.,1.137,.823][j]
        living=yellow*pigment
        stem=root*(1.-.093*j)
        count_here=count[j]
        def axis(t):
            roll=.139*sin(7.123*t+azimuth)*t+.11*sin(3.74*t+phase*.7)*t
            spread=stretch*(1.-exp(-2.68*max(.0,t)))+.188*sin(6.04*t+phase)*t
            return UP*height*t+outer*spread+lateral*roll+X*(.21*t*t)
        points=9 if j==0 else 6
        t=np.linspace(-.041,1.,points if ob.low else points*2+5)
        g=np.array([axis(u) for u in t])
        radius=(.01+.024*np.maximum(0.,1.-t)**1.08)*[1.29,.991,.87][j]
        tube(ob,g,radius,3 if ob.low else 7 if not j else 5,stem*.5,living*.861,
             joint=flex(g[:,1]),phase=azimuth,ridges=.093,turn=1.37)
        for i in range(count_here+2):
            spear=i>=count_here
            v=.974 if spear else .043+.924*((i+.761)/count_here)
            start=axis(v)
            yaw=i*(2.394+.219*kind)+azimuth+rng.uniform(-.431,.431)
            yaw+=sin(yaw-azimuth)*(-.193 if j else .0)
            az=ray(yaw)
            vigour=.613+.387*sin(pi*(v*.91+.012))
            length=vigour*[1.327,1.536,1.214][kind]*rng.uniform(.817,1.131)
            length*=1.-.071*j
            span=rng.uniform(.111,.197)*[1.,.893,1.19][kind]*(1.-.039*j)
            loft=rng.uniform(.73,1.173)+.24*v
            shed=rng.uniform(.447,1.139)*(1.-.67*v)
            twist=rng.uniform(-2.93,2.78)
            wave=rng.uniform(-pi,pi)
            pale=rng.uniform(.727,1.203)
            if ob.low and not spear and (i+2*j)%3==1 and j:continue
            if ob.low and spear and i==count_here:continue
            if spear:
                length=.624+.193*(i-count_here)+.069*kind
                span*=.829
                loft=1.344
                shed=.061
            bladder=(.022+.026*vigour)*(1.-.152*j)
            boot=start
            if not ob.low and not spear:
                # The bladder flares into the blade's pleated rib. The
                # older cool stipe gives way to amber at the growing edge.
                sleeve=unit(az*.783+UP*.993)
                boot=start+sleeve*bladder*1.957
                f=np.array([.0,.16,.471,.81,1.])
                width=np.array([.37,.723,.897,.761,.291])*bladder
                tube(ob,start+sleeve*bladder*(2.36*f[:,None]),width,
                     5 if not j else 4,stem*.962,living*.98,joint=flex(start[1]),phase=wave,bulge=.834)
            sections=(5 if not j else 4) if ob.low else (13 if not j else 10)
            columns=2 if ob.low else 5
            ribbon(ob,boot,az,length,span,loft,shed,twist,wave,stem*1.147,
                   living*pale,0,sections,columns,split=not spear and i%3==2,fold=.333)
    stalk_foot(ob,rng,.347,root,7)
    if not ob.low:
        for i in range(11):
            az=i*2.399+phase
            basal=ray(az)*rng.uniform(.017,.124)-UP*.063
            ribbon(ob,basal,ray(az),rng.uniform(.213,.39),rng.uniform(.036,.068),
                   1.447,.617,sin(az),cos(az),root*.79,yellow*.814,0,6,3)


def eelgrass(ob,kind):
    rng=Random(16531+kind*278)
    base=rgb(['3f4223','304a38'][kind])
    tip=rgb(['b3a646','86a96a'][kind])
    for i in range([31,22][kind]):
        a=2.389*i+rng.random()*.416
        az=ray(a)
        spread=(rng.random()**.69)
        origin=az*.317*spread-UP*rng.uniform(.069,.123)
        h=(1.-spread*.56)*rng.uniform(.669,1.184)*[1.,.85][kind]
        f=unit(az*.723+X*(.53+.13*rng.random()))
        length=h*rng.uniform(.227,.52)
        rise=h/length
        width=rng.uniform(.009,.025)*[1.,1.401][kind]
        y=rng.uniform(.39,1.25)
        twist=rng.uniform(-1.57,.72)
        wave=rng.uniform(-pi,pi)
        bleach=rng.uniform(.701,1.182)
        if ob.low and i%2:continue
        ribbon(ob,origin,f,length,width,rise,y,twist,wave,base*.593,tip*bleach,2,
               4 if ob.low else 7,2 if ob.low else 3,weight=1.71,fold=.247)


def feather(ob,kind):
    rng=Random(45342+kind*19)
    base=rgb(['523029','48362f'][kind])
    tip=rgb(['d9794d','b5ab69'][kind])
    for i in range([5,4][kind]):
        az=i*2.46+.154*kind
        side=ray(az)
        span=rng.uniform(.174,.318)
        rise=rng.uniform(.745,1.412)*(1.-.069*i)
        pull=rng.uniform(.335,.786)
        paler=tip*rng.uniform(.77,1.21)
        rows=13-int(i*.67)
        def spine(t):
            return side*(.048+pull*max(0.,t)**1.41)+UP*(rise*t-.233*t**2-.074)+X*.093*sin(t*2.38)*t
        forks=np.linspace(-.044,1.,6 if ob.low else 12)
        p=np.array([spine(t) for t in forks])
        tube(ob,p,mix(.023,.004,forks),3 if ob.low else 5,base,paler*.82,
             joint=flex(p[:,1])*1.47,phase=az)
        if ob.low:
            # The far plume keeps the foliated silhouette, including gaps
            # between the barbs cut by its independent feather chart.
            y=np.linspace(.184,1.,9)
            w=np.linspace(-1.,1.,3)
            c=np.array([spine(t) for t in y])
            s=span*np.sin(pi*(y-.149)/.851)**.72*.943
            s[-1]=.007
            offset=ray(az+pi*.5)
            limbs=c[:,None,:]+offset*s[:,None,None]*w[None,:,None]+UP*.065*np.abs(w[None,:,None])
            ud,v=np.meshgrid((w+1.)*.5,np.linspace(.0,1.,len(y)))
            ob.grid(limbs,np.stack([ud,v],-1),3,flex(limbs[...,1])*1.47,
                    mix(base,paler,v[...,None]))
            continue
        for j in range(rows):
            for k in (-1,1):
                t=.183+.802*((j+.32+.14*k)/rows)
                start=spine(t)
                length=span*(.156+.857*sin(pi*(t-.152)/.848)**.718)
                f=ray(az+k*(1.264-.312*t))
                ribbon(ob,start,f,length,.021+.016*(1.-t),.448+.391*t,.154,
                       k*(.826-t),az*.75,mix(base,paler,.384+t*.434),paler,3,4,3,
                       weight=1.47,fold=.21,lum=.096 if kind==0 else .0)
    stalk_foot(ob,rng,.204,base,5)


def polyp(ob,base,direction,size,ca,cb,feelers=False,joint=.0):
    direction=unit(direction)
    t=np.array([-.219,.492,.873,1.,.856,.61])
    r=np.array([.31,.351,.527,.462,.313,.113])
    pigment=[ca,ca*.863,mix(ca,cb,.65),cb,cb*.785,ca*.242]
    p=base+size*t[:,None]*direction
    # A returned rim is always oriented with the calyx's opening.
    axis=X if abs(direction[0])<.91 else Z
    side=unit(np.cross(direction,axis))
    other=np.cross(direction,side)
    n=7 if feelers else 4 if size<.036 else 5
    phase=np.arange(n)/n*tau
    lobes=np.cos(phase*3.)*.084+1.
    ray_dirs=np.cos(phase[:,None])*side+np.sin(phase[:,None])*other
    shell=p[:,None,:]+size*ray_dirs*(r[:,None]*lobes[None,:])[...,None]
    uv=np.stack(np.meshgrid(phase/tau,np.linspace(.0,1.,len(t))),axis=-1)
    ob.grid(shell,uv,6,joint,np.asarray(pigment)[:,None,:],
            np.array([.0,.02,.211,.485,.243,.045])[:,None],wrap=True)
    if feelers:
        for j in range(5):
            br=ray_dirs[j]
            origin=shell[2,j]
            tip=origin+size*(direction*.627+br*.519)
            middle=mix(origin,tip,.523)+size*(br*.096+direction*.16)
            tube(ob,[origin,middle,tip],size*np.array([.115,.082,.014]),3,cb*.826,cb,6,
                 joint=joint,emission=[.088,.313,.56])


def fan(ob,kind):
    """Planar gorgonian, including a web of fused reticulating branchlets.
    Current-canted forks cup a sheet of passing water. Polyps cluster
    toward the sparser outer arches, away from the old proximal holdfast.
    """
    rng=Random(29231+kind*151)
    base=rgb(['6b2929','6e5037'][kind])
    branch=rgb(['be4739','bf8633'][kind])
    bud=rgb(['f6aa83','eac982'][kind])
    phase=rng.uniform(.0,tau)
    tall=[1.72,1.386][kind]
    spread=[1.34,.93][kind]
    stem=np.array([-UP*.137,UP*.031,UP*.164-X*.059,UP*.31-X*.056,UP*.397])
    tube(ob,stem,[.153,.128,.079,.063,.041],6 if ob.low else 9,base*.326,base,4,
         phase=phase,ridges=.113,bulge=.715)
    rows=[8,6][kind]
    count=[12,10][kind]
    hub=stem[-1]
    nodes=np.empty((rows+1,count+1,3))
    for j in range(count+1):
        x=(j-.5*count)/(.5*count)
        yaw=x*1.341+rng.uniform(-.014,.027)
        reach=rng.uniform(.897,1.013)*(1.-.133*abs(x))*(1.+.088*sin(2.874*x+phase))
        da=rng.uniform(-.093,.118)
        for i in range(rows+1):
            v=i/rows
            # Crooked fingers converge at a basal runner and interconnect.
            r=reach*v
            angle=yaw+.041*sin(v*8.62+1.87*j)+.011*sin(v*11.73+.27*j)
            dx=spread*r*sin(angle)+.117*v*v+.079*x
            dy=tall*r*(.484+.547*cos(angle))+.027*cos(j*4.13)*v-.071*abs(x)
            dz=.196*dx*dx-.143*v+.099*v*v+.046*sin(v*6.147+j*.823)*v+da*v
            if i>0:
                dx+=rng.uniform(-.028,.028)
                dy+=rng.uniform(-.031,.031)
            nodes[i,j]=hub+np.array([dx,dy,dz])
    tube(ob,nodes[0],[.045]*(count+1),4 if ob.low else 7,base*.76,base,4)
    for j in range(count+1):
        v=np.linspace(.0,1.,rows+1)
        radii=mix(.032,.0057,v**.519)+.0034*np.abs(np.cos(v*7.642+j*.816))
        p=nodes[:,j]
        if j<count:
            # The distal lace stretches between branching fingers. A
            # gorgonian is never a single unbent cutout. Curl each strip
            # from the same two paths that support its feeding polyps.
            n=nodes[:,j+1]
            cuts=np.r_[np.arange(1,rows,2),rows] if ob.low else np.arange(1,rows+1)
            uvx=np.linspace(j/count,(j+1)/count,2 if ob.low else 4)
            u,vv=np.meshgrid(uvx,cuts/rows)
            across=u*count-j
            cupping=.011*np.sin(across*pi)*np.sin(8.14*vv+j*2.91)
            web=mix(p[cuts,None,:],n[cuts,None,:],across[...,None])+Z*cupping[...,None]
            tone=mix(base*.823,branch*1.263,(vv**.936)[...,None])
            tone*=.953+.067*sin(2.19*j)
            ob.grid(web,np.stack([u,vv],-1),12,flex(web[...,1])*.137,tone,.017+.041*vv)
        pick=np.r_[np.arange(0,rows,2),rows] if ob.low else np.arange(rows+1)
        tone=mix(base,branch,.711+.247*cos(j*1.44))
        tube(ob,p[pick],radii[pick],3 if ob.low else 5,base*.71,tone*1.39,4,
             joint=flex(p[pick,1])*.137,ridges=.071,phase=j*.32,turn=.231)
        # Each terminal branch follows the tangent then forks asymmetrically.
        fork=p[rows-1]
        delta=unit(p[-1]-fork)
        for k in (-1.,1.):
            side=unit(np.cross(delta,Z))*k
            tip=p[-1]+(delta*1.217+side*.769)*(.076+.039*cos(1.77*j+k))
            start=mix(fork,p[-1],.571)
            middle=.57*start+.43*tip+.031*side
            if ob.low:continue
            tube(ob,[start,middle,tip],[.0091,.0073,.0031],3,tone,bud*.814,4,
                 joint=flex(start[1])*.137)
            polyp(ob,tip,delta+.127*side,.029+.006*sin(j*1.47),tone,bud,
                  j%4==1 and k>0.,joint=flex(tip[1])*.137)
            # Fine whorls curve away from the primary terminal fork.
            for i in range(2):
                foot=mix(middle,start,.291+.22*i)
                end=foot+.074*(side*(.771+.39*sin(j*1.87+i))+delta*.746+Z*(i-.51))
                tube(ob,[foot,end],[.0057,.0026],3,tone,bud*.943,4,joint=flex(foot[1])*.137)
        if j==count:continue
        for i in range(1,rows):
            if i==1 or ((i*3+j*5+kind)%7==2) or (i+j)%2==1 and i<rows-3:continue
            if ob.low:continue
            # Joined transverse branches alternately anastomose one growth
            # increment ahead and behind. Avoid an even rectangular lattice.
            a,b=p[i],nodes[i+((j+i)%2),j+1]
            hop=(.013+.032*(i/rows))*sin(4.384*i+1.845*j)
            center=mix(a,b,.579)+UP*hop-Z*.027
            r=.0057+.0081*(1.-i/rows)
            tube(ob,[a,center,b],[r*1.214,r*.764,r*1.137],3,tone,tone*1.092,
                 4,joint=flex(center[1])*.137)
            if i<rows-3 or (j+i)%2==1:continue
            direction=unit(mix(unit(a-hub),unit(b-hub),.37)+Z*(-.627 if i%2 else .91))
            tip=center+direction*(.057+.034*cos(j*.27))
            tube(ob,[center,tip],[.012,.0061],4,tone,branch,4,joint=flex(center[1])*.137)
            polyp(ob,tip,direction,.031,tone,bud,joint=flex(tip[1])*.137)
    if not ob.low:
        for j in range(5):
            side=ray(j*2.382)
            root=UP*(.057+.037*j)
            polyp(ob,root+.053*side,side+UP*.66,.069,base,bud)
    stalk_foot(ob,rng,.327,base,10)


def vase(ob,base,axis,h,r,ca,cb,phase,light):
    """Hollow vase sponge with a crenellated osculum and inward return."""
    nt=6 if ob.low else 17
    if ob.low:
        t=np.array([-.144,.37,.901,1.,.761])
        r0=np.array([.479,.942,.916,.86,.426])
    else:
        t=np.array([-.141,.019,.143,.326,.49,.724,.837,.924,.986,1.,.976,.905,.734,.39,.29])
        r0=np.array([.467,.653,.796,.964,.923,.937,.873,.846,.89,.84,.726,.697,.639,.34,.044])
    q=np.linspace(.0,1.,nt+1)
    t0=np.clip(t,.0,1.)
    # A short, rounded radial lip and an open lumen read from above.
    a=q[None,:]*tau
    y=t[:,None]
    stem=base+axis*t[:,None]*h
    bow=unit(np.cross(axis,X))
    lean=unit(np.cross(axis,bow))
    stem+=r*(.231*np.sin(4.22*t+phase)[:,None]*bow+.169*np.cos(5.41*t+.7*phase)[:,None]*lean)
    ridge=1.+.044*np.cos(5.*a+1.412*y+phase)+.031*np.sin(3.*a+phase)
    flutes=1.+.018*np.cos(8.*a-.83*y)+.058*np.sin(2.*a-2.3*phase)
    radius=r*r0[:,None]*ridge*flutes
    g=stem[:,None,:]+radius[...,None]*(np.cos(a)[...,None]*bow+np.sin(a)[...,None]*lean)
    lips=np.exp(-((t-.952)/.183)**2)[:,None]
    g+=axis*r*lips[...,None]*(.133*np.cos(3.*a+phase)+.077*np.sin(a+phase))[...,None]
    heart=np.ones_like(t)
    inside=(np.arange(len(t))>t.argmax())
    heart[inside]=.157+.781*smooth(.697,.982,t[inside])
    tone=mix(ca*.53,cb,t0[:,None]**1.47)
    tone*=heart[:,None]
    uv=np.stack(np.broadcast_arrays(q,y),-1)
    ob.grid(g,uv,5,.0,tone[:,None,:]*(.911+.179*(ridge*flutes-1.))[...,None],
            lips*light*heart[:,None])


def pipes(ob,kind):
    rng=Random(2163+kind*131)
    root=rgb(['764020','694353'][kind])
    lips=rgb(['eda947','c67d81'][kind])
    for i in range([7,5][kind]):
        az=i*2.381+kind*1.06
        side=ray(az)
        offset=side*(.169*sqrt(i))
        h=rng.uniform(.715,.996)*(1.-.083*i)
        h*=[1.,.78][kind]
        r=h*rng.uniform(.111,.185)
        normal=unit(UP+side*(.424*i/5.)+Z*.117)
        value=rng.uniform(.791,1.104)
        vase(ob,offset-UP*.057,normal,h,r,root*value,lips*value,az,[.157,.329][kind])


def anemone(ob,kind):
    """Recurved tentacles, glandular tips and a radially folded oral disc.
    The subtle skew and unequal lobes follow a single current direction.
    """
    base=rgb(['633d3e','3d5453'][kind])
    mouth=rgb(['d87165','488f89'][kind])
    tips=rgb(['f5cf9e','9fd4b5'][kind])
    n=7 if ob.low else 28
    a=np.linspace(.0,tau,n+1)[None,:]
    v=np.array([-.117,-.012,.044,.079,.112,.178,.214,.223,.209,.191,.193,.21,.188,.079])
    r=np.array([.167,.213,.207,.179,.203,.273,.302,.293,.244,.163,.071,.054,.04,.013])
    if ob.low:
        parts=[0,1,3,6,9,11,13]
        v,r=v[parts],r[parts]
    radial=np.cos(a)[...,None]*X-np.sin(a)[...,None]*Z
    brim=smooth(.186,.224,v)[:,None]
    ripple=np.sin(4.*a+.216)*.019+np.cos(9.*a)*.012
    g=(v[:,None]+ripple*brim)[...,None]*UP
    flutes=1.+.083*np.sin(a*5.+v[:,None]*3.61)+.058*np.cos(7.*a-1.347)
    g=g+radial*(r[:,None]*flutes)[...,None]
    uv=np.stack(np.broadcast_arrays(a/tau,np.arange(len(v))[:,None]/(len(v)-1)),-1)
    c=mix(base,mouth,smooth(.0,.218,v)[:,None])*.894
    c[-3:]*=.47
    turn=1.+.137*np.sin(18.*a+1.61*v[:,None])+.071*np.cos(11.*a)
    ob.grid(g,uv,6,.0,c[:,None,:]*turn[...,None],brim*.084)
    rng=Random(493+kind*127)
    for i in range(62):
        t=(i+.5)/62.
        yaw=i*2.399+.198*sin(i*3.681)
        length=rng.uniform(.176,.349)*(.862+.274*t)
        side=ray(yaw)
        tang=ray(yaw+.5*pi)
        edge=sin(4.*yaw-.216)*(-.019)+cos(9.*yaw)*.012
        pivot=side*mix(.077,.274,t)+UP*(.16+.032*t+t*t*edge)
        f=np.linspace(.0,1.,5 if ob.low else 9)
        wave=rng.uniform(-pi,pi)
        stream=X*.421+Z*.134+side*(.878*t-.217)
        k=.641+.397*rng.random()
        if ob.low and i%3:continue
        g=(f-.113*f**3+.064*np.sin(f*5.274+wave)*f)[:,None]*UP
        g+=f[:,None]**1.37*stream
        g+=np.sin(yaw+5.214*f)[:,None]*(.084*f)[:,None]*side
        g+=np.sin(wave+7.044*f)[:,None]*(.099*f)[:,None]*tang
        positions=pivot+length*g
        size=(.0157-.0093*f+.0046*smooth(.647,.879,f))*(1.-.736*smooth(.881,1.,f))
        c=mix(mouth*k,tips,smooth(.293,.936,f)[:,None])
        glow=.017+.493*smooth(.747,1.,f)
        flow=.047*f**1.493
        if ob.low:
            pt=positions[:,None,:]+tang*(size[:,None]*np.array([-1.21,1.21]))[...,None]
            uv=np.stack(np.meshgrid([.0,1.],f),-1)
            ob.grid(pt,uv,6,flow[:,None],c[:,None,:],glow[:,None])
        else:
            tube(ob,positions,size,4,base,tips,6,joint=flow,phase=yaw,ridges=.061,
                 emission=glow,colours=c)


sys.path.insert(0,str(BASE))
from strata import grid,weather

# A unit of plate is split into marine limestone, blue shale, rose marl
# and dark pumice. Use the same fracture field as the island above.
ROCK = [
    ('9c8d72', 'tufa', .142, .443),
    ('61646a', 'shale', .127, .241),
    ('8a6050', 'sandstone', .104, .384),
    ('515453', 'basalt', .079, .531),
]


def epiphytes(ob,foot,n,side,scale,rng,kind):
    """A reef is an exposed rock with a living upper surface. Young
    kelp and encrusting animals follow individual faces. A few patches
    take root below the edge and curl toward the light."""
    arch=ob.name in ('arch','ruin')
    shade=rgb(['524423','293938','573522','403241'][kind])
    living=rgb(['c9a036','84aa7c','d47733','bb6561'][kind])
    light=rgb(['eed792','8abba1','e9a34f','d18073'][kind])
    # Align with the local plane of the source triangle. Fan the lower
    # margins of the mantle into the surface at a growth point.
    crown=np.cross(n,side)
    choice=rng.random()
    if choice<.291:
        # Fused shelves of foliose coralline growth, often rose tinged.
        for shell in range(2):
            width=scale*(1.281-.196*shell)
            u,v=np.meshgrid(np.linspace(.0,1.,8),[.0,.36,.87,1.])
            arc=(u-.492)*(2.41-.334*shell)
            fold=.043*np.sin(arc*7.+v*2.11)+.066*np.cos(9.41*arc+shell)
            d=.119+v
            outer=foot+width*((d*np.cos(arc)-.19)[...,None]*n+(d*np.sin(arc))[...,None]*side)
            rise=.51*v**1.16+fold*v-.345*shell
            outer+=width*rise[...,None]*crown
            colour=mix(shade,living,(v*.77)[...,None])
            colour=mix(colour,light,smooth(.76,1.,v)[...,None]*.874)
            ob.grid(outer,np.stack([u,v],-1),7,.0,colour,(.213 if arch else .067)*v**3)
        return
    count=7 if arch else 5
    scale*=rng.uniform(1.051,1.823)*(1.221 if arch else 1.)
    for k in range(count):
        yaw=(k+rng.random()*.469)*tau/count
        direction=cos(yaw)*side+sin(yaw)*crown
        seed=foot+scale*(direction*rng.uniform(.016,.124)-n*.107)
        high=rng.uniform(.937,2.15)
        lead=unit(UP*.923+n*.77+direction*rng.uniform(.273,.761))
        twist=unit(np.cross(lead,side))
        cross=unit(np.cross(lead,twist))
        angle=yaw*.841
        t=np.linspace(.0,1.,6)
        mid=t[:,None]*lead*high+direction*(.147*np.sin(t*3.83))[:,None]
        mid+=X*(.27*t*t)[:,None]
        curve=seed+mid*scale
        roll=angle+t*rng.uniform(-1.53,1.72)
        rail=np.sin(roll)[:,None]*twist+np.cos(roll)[:,None]*cross
        span=scale*(.021+.158*np.sin(pi*t)**.841)
        blade=curve[:,None,:]+(rail*span[:,None])[:,None,:]*np.array([-1.,1.])[None,:,None]
        tint=mix(shade,living,smooth(.0,.971,t)[:,None])*rng.uniform(.811,1.062)
        uv=np.stack(np.meshgrid([.0,1.],t),-1)
        ob.grid(blade,uv,2,.041*t[:,None]**2,tint[:,None,:],.031*t[:,None])


def plate(ob,centre,extent,seed,facies=0,yaw=.0,dip=.0,pitch=.0,cut='',detail=1,
          crust=.0,solid=True,tonal=1.,near_only=False):
    if ob.low and near_only:return
    tint,form,wear,layer=ROCK[facies]
    hi=[(2,2,2),(5,3,5),(7,5,6),(10,6,8)][detail]
    lo=[(1,1,1),(2,1,2),(3,2,3),(4,3,3)][detail]
    shape=lo if ob.low else hi
    vertices,indices=grid(*shape)
    x,y,z=vertices.T
    shear=np.stack([np.cos(y*3.7+z*4.3+.71*seed),np.sin(z*5.7+x*2.7+seed),
                    np.sin(x*4.9-y*2.7+.83*seed)],axis=-1)
    source=vertices+.34*shear*(1.-np.abs(vertices))/shape
    point,bleach,old=weather(source,layer,seed,form,wear,cut)
    rot=np.array([[cos(yaw),.0,-sin(yaw)],[0.,1.,0.],[sin(yaw),.0,cos(yaw)]])
    tilt=np.array([[cos(dip),-sin(dip),.0],[sin(dip),cos(dip),.0],[.0,.0,1.]])
    roll=np.array([[1.,0.,0.],[0.,cos(pitch),-sin(pitch)],[0.,sin(pitch),cos(pitch)]])
    basis=rot@tilt@roll
    uv=np.column_stack((bleach,old))
    p=point*np.array(extent)
    geo=p@basis.T+np.array(centre)
    wet=smooth(-.83,.62,y+.19*x-.23*z)
    glaze=np.clip(.483*old+.313*wet+.08*crust,.0,1.)
    col=rgb(tint)*(tonal*bleach[:,None])*(.747+.253*wet[:,None])
    ob.add(geo,indices,uv,8.+facies,0.,col,glaze)
    if ob.low:return
    if solid:
        # Store the actual bounds in the rock's frame. Clusters consist of
        # several independent oriented volumes, leaving the vault empty.
        minimum,maximum=p.min(0),p.max(0)
        half=.5*(maximum-minimum)
        middle=basis@(.5*(maximum+minimum))+centre
        ob.volumes.append(np.round(np.r_[middle,half,basis.T.ravel()],5).tolist())
    if crust>0:
        # Place small animals on real facets. Both shape and colours follow
        # the host formation's exposure. Their bases bury into that facet.
        rng=Random(seed*131+371)
        corners=geo[indices]
        edges=corners[:,1:]-corners[:,:1]
        n=unit(np.cross(edges[:,0],edges[:,1]))
        centers=corners.mean(1)
        exposed=np.where((np.abs(n[:,1])<.937)&(n[:,1]>-.343)&(centers[:,1]>.134))[0]
        if len(exposed)==0:return
        algae=Random(seed*371+1718)
        for i in range(int(crust)):
            index=int(rng.choice(exposed))
            at=centers[index]
            up=n[index]
            side=unit(np.cross(up,UP))
            pale=rgb('dab489') if i%2==0 else rgb('d77a4c')
            dark=rgb('785542') if i%2==0 else rgb('893836')
            f=rng.uniform(.064,.156)
            if up[1]>-.06 and (i%2==0 or ob.name in ('arch','ruin')):
                epiphytes(ob,at,up,side,f,algae,facies)
            polyp(ob,at,up,f,dark,pale,i%4==1)
            for k in (-1.,1.):
                center=at+(side*k*.705-up*.136)*f
                polyp(ob,center,up+.179*k*side,rng.uniform(.38,.744)*f,dark,pale)
    return geo


def ledge(ob,kind):
    # Asymmetric overlapping bedding follows one strike. The topmost
    # eroded crowns carry oysters and the occasional feeding plume.
    if kind==0:
        plate(ob,(-.11,.107,-.051),(.99,.421,.676),523,0,.117,-.191,.062,detail=2,crust=3)
        plate(ob,(.073,.488,.017),(.76,.19,.635),433,0,.142,-.191,.026,'plinth',2,crust=5)
        plate(ob,(-.617,.13,.358),(.493,.319,.361),178,2,.42,-.216,-.023,'heel',1,crust=2)
        plate(ob,(.724,.068,-.383),(.527,.221,.291),317,0,.18,-.074,-.045,detail=1)
    elif kind==1:
        for i in range(4):
            r=.996-.141*i
            center=(-.177+.134*i,.084+i*.163,-.141+.083*i)
            plate(ob,center,(r*1.33,.197-.016*i,r*.721),751+i,1,.24+.023*i,.271,-.121,
                  detail=2 if i<3 else 1,crust=3 if i>1 else 1,tonal=.83+.092*i)
        plate(ob,(-.517,.033,.661),(.681,.241,.317),125,1,-.27,.236,-.108,detail=1)
    elif kind==2:
        plate(ob,(-.19,.154,.114),(.953,.581,.731),6531,2,-.341,-.246,.198,'heel',2,crust=3)
        plate(ob,(-.47,.493,.286),(.577,.349,.671),167,2,-.227,-.226,.147,'waist',2,crust=5)
        plate(ob,(.459,.165,-.237),(.812,.372,.497),1371,2,.126,-.198,.319,detail=2,crust=2)
        plate(ob,(-.351,.798,.249),(.486,.173,.513),677,0,.047,-.164,.127,detail=1,crust=2)
    elif kind==3:
        for i,(x,z,h,r) in enumerate([(0.,.0,1.41,.41),(.436,.218,.861,.326),(-.496,.161,.737,.286),
                                      (.097,-.541,.916,.361),(-.318,-.39,1.039,.341),(.28,.543,.483,.23)]):
            plate(ob,(x,h*.43,z),(r,h*.683,r*.937),389+i,3,.261*i,.217,.111,'heel' if i%3==0 else '',
                  2 if i<2 else 1,crust=2,tonal=.86+.062*i)


def gravel(ob,kind):
    rng=Random(3520+kind*433)
    for i in range(8):
        theta=2.39*i+.35*rng.random()
        r=.147+.134*sqrt(i)
        size=rng.uniform(.09,.241)*(1.23-.091*i)
        p=ray(theta)*r
        dip=rng.uniform(-.337,.228)
        thin=rng.uniform(.387,.71)
        if ob.low and i>3:continue
        plate(ob,p,(size,size*thin,size*.671),730+kind*34+i,[1,0][kind],
              theta,dip,detail=0,solid=False,tonal=.841+.17*sin(i*3.11))
    if ob.low:return
    # Broken scallop valves and calcareous casts on a small sand patch.
    for k in range(5):
        n,m=4,11
        theta=2.793*k
        u,v=np.meshgrid(np.linspace(.0,1.,m),np.linspace(.0,1.,n))
        a=(u-.5)*(1.481+.417*cos(theta))
        z=ray(theta)
        x=ray(theta+pi*.5)
        r=.046+.014*sin(k*1.77)
        rim=(.1+v)*r*(1.+.033*np.cos(25.*pi*u))
        relief=(.577*np.sin(pi*v)+.154*np.cos(13.*pi*u)-.223)*r
        s=.177+.18*cos(k*4.13)
        pos=z*s+(z*np.cos(a)[...,None]+x*np.sin(a)[...,None])*rim[...,None]
        pos+=UP*relief[...,None]
        ob.grid(pos,np.stack([u,v],-1),7,.0,mix(rgb('805c45'),rgb('e0c7a4'),v[...,None]))


def spire(ob,kind):
    if kind==0:
        # Braided warm-water chimney. A broad weathered apron supports
        # irregular pipe columns, notches and split overhanging crowns.
        plate(ob,(.047,.253,.11),(1.217,.718,1.011),511,3,.074,.013,.017,'heel',2,crust=4)
        items=[(-.57,.19,2.754,.489),(.218,-.241,3.171,.617),(.513,.514,1.752,.462),
               (-.784,-.522,2.018,.396),(.833,-.54,1.435,.374),(.113,.817,1.223,.438)]
        for i,(x,z,h,r) in enumerate(items):
            plate(ob,(x,h*.476,z),(r,h*.548,r*1.06),711+i,3,i*.214,.053,.041,'heel',
                  2 if i<3 else 1,crust=3,tonal=.82+.057*i)
            plate(ob,(x-.062,h*.887,z),(r*.91,.354,r*.939),811+i,0,i*.246,.061,-.131,'waist',
                  1,crust=1,tonal=.731)
    elif kind==1:
        # A fractured anticlinal fold exposed perpendicular to its
        # alternating iron and carbonate bands.
        for i in range(6):
            h=(.741,1.553,2.567,2.91,2.239,1.276)[i]
            width=.934-.066*abs(i-2)
            plate(ob,((i-2.4)*.428,h*.439,-.17+.136*sin(i)),(.328,h*.691,width),
                  9721+i,2 if i%3 else 0,.071,.302,-.132,'heel',2,crust=3,
                  tonal=1.-.012*i)
        for i in (1,-1):
            plate(ob,(.545*i,.349,i*.781),(1.17,.532,.518),312+i,2,-.197,.123,.117,
                  detail=2,crust=2)
    elif kind==2:
        # A remnant of an overhanging wave bench. Dark shale under pale
        # porous limestone, with a sharply projecting lip on one end.
        plate(ob,(-.096,.233,.031),(1.947,.656,1.06),51,1,.119,-.071,.218,'heel',2,crust=2)
        plate(ob,(-.573,.976,.166),(1.197,.657,.93),61,1,.117,-.138,.136,'waist',2,crust=3)
        plate(ob,(-.718,1.51,.017),(1.278,.37,.953),71,0,-.043,-.129,.121,'plinth',2,crust=3)
        plate(ob,(-.312,1.98,.045),(1.968,.492,1.04),81,0,.061,-.151,.069,'heel',3,crust=4)
        plate(ob,(-.543,2.314,-.21),(1.478,.194,.798),91,0,.114,-.117,.066,'plinth',2,crust=6)
        for i in range(3):
            plate(ob,(1.+i*.301,.437-i*.154,.37),(.881,.569,.657),911+i,1,.27,-.251,.188,
                  detail=1,crust=1)
    elif kind==3:
        # An eroded rib of the seabed emerging as tapered knife edges.
        slots=[(-.87,-.18,2.63,.338),(-.45,.28,3.412,.401),(.247,-.064,4.41,.581),
               (.921,.21,3.021,.441),(1.38,.23,1.863,.369),(-1.183,.287,1.67,.314)]
        for i,(x,z,h,r) in enumerate(slots):
            plate(ob,(x,h*.411,z),(r,h*.617,r*1.11),3118+i,3,.122*i,-.159,-.066,
                  'tip',3 if i==2 else 2,crust=3,tonal=.99+.136*cos(i*2.797))
        plate(ob,(-.61,.22,-.689),(1.124,.638,.733),7146,3,.237,.148,.024,'heel',2,crust=3)
        plate(ob,(.841,.26,.73),(1.49,.58,.397),1481,1,.226,-.032,.269,'heel',2,crust=1)


def vault(ob,kind):
    # The swim-through stays open in the centre of the formation. One cap
    # follows the dip of a weaker submerged seam. The upper part collapsed
    # at the southern gate, leaving separate pointed cantilevers.
    rng=Random(9943+kind*93)
    # The fallen span leaves a two-way crossing between separate piers
    # instead of a narrow throat. Translate whole stones, preserving the
    # calcareous colonies, contact profiles and shapes of their fractures.
    def course(centre,*args,**kwargs):
        if kind==1:
            x,y,z=centre
            centre=(x+(-1.935 if x<.0 else 1.935),y,z)
        plate(ob,centre,*args,**kwargs)
    for i,sign in enumerate((-1,1)):
        seed=4678+kind*41+i*557
        dip=sign*.061
        rocks=[
            (3.99,.171,.24,1.396,1.027,1.593,'heel',2),
            (3.816,1.114,.02,1.093,.881,1.426,'waist',1),
            (3.819,1.985,-.13,.984,1.183,1.312,'heel',0),
            (3.441,2.743,-.19,.944,.873,1.256,'waist',0),
            (3.067,3.407,-.24,1.118,.711,1.189,'plinth',0)
        ]
        if kind==1 and sign==1:rocks=rocks[:3]
        for j,(x,h,z,w,dy,dz,cut,facies) in enumerate(rocks):
            bias=-.191 if i==0 else .246
            course((sign*x,h+bias*.42,z+bias),(w,dy,dz),seed+j,facies,
                  rng.uniform(-.146,.125),dip,rng.uniform(-.114,.159),cut,
                  3 if j==2 else 2,crust=3)
        for k in range(5):
            h=(.597,.28,.563,.917,1.345)[k]
            course((sign*(4.47+.963*sin(k*1.43)),h*.54,
                      (-1.344,-1.373,1.46,1.174,.375)[k]),
                  (.861,.824*h,.549),seed+20+k,2 if k%2 else 0,.237*k,
                  sign*.129,.141,'heel',1,crust=2)
    if kind==0:
        # Two unequal spans meet under a projecting layer. A pale crest
        # alternates with thinner, broken vertical fractures.
        course((-1.574,4.024,.04),(2.093,.721,1.224),3007,0,-.068,.214,-.097,'plinth',3,crust=6)
        course((1.831,4.119,-.346),(2.414,.634,1.038),3008,0,.066,-.197,.069,'heel',3,crust=6)
        course((.418,4.807,-.073),(2.087,.351,1.13),3009,2,.127,-.119,-.043,'waist',2,crust=4)
        course((-.684,5.164,.051),(1.386,.282,.917),3010,0,-.11,-.021,.23,'tip',2,crust=4)
        for i in range(4):
            course((-2.913+i*.364,4.417+.137*i,.227),(.523,.53,.824),3011+i,
                  0,.146,-.261,-.069,'tip',1,crust=1)
    else:
        course((-2.118,4.197,.083),(1.319,.726,1.17),5339,0,-.071,.23,-.173,'plinth',3,crust=5)
        course((-2.597,4.819,.076),(.937,.414,1.014),5340,2,.152,.32,-.162,'heel',2,crust=4)
        course((3.463,2.684,.163),(.986,.574,1.527),5341,0,.074,-.291,.017,'tip',2,crust=5)
        course((3.942,3.174,.378),(.754,.561,1.351),5342,0,-.14,.176,-.053,'heel',2,crust=3)


def spiral(ob,kind):
    """Pairs of spiralling radioles open above calcareous living tubes.
    A left- and right-handed branch grow from one buried animal.
    """
    rng=Random(2369+kind*129)
    red=rgb('96483b') if kind==0 else rgb('315764')
    tip=rgb('e0a46d') if kind==0 else rgb('89cbc1')
    for slot in range(4 if not ob.low else 3):
        f=rng.uniform(.687,1.013)*(1.14-.082*slot)
        side=ray(slot*2.41)
        end=side*sqrt(slot)*.187+UP*.277*f
        stem=np.array([side*sqrt(slot)*.133-UP*.119,end*.46,end*.88,end,end-.017*UP])
        tube(ob,stem,f*np.array([.054,.08,.043,.074,.033]),6 if ob.low else 9,
             rgb('706251'),rgb('af9170'),7,phase=slot*.742,ridges=.094)
        for sign in (-1,1):
            n=9 if ob.low else 30
            u=np.linspace(.0,1.,n)
            axis=unit(UP+side*(.197*slot)+sign*.29*X)
            a=unit(np.cross(axis,Z))
            b=np.cross(axis,a)
            q=sign*(u*2.144+.05*slot)*tau
            rim=a*np.cos(q[:,None])+b*np.sin(q[:,None])
            plume=end+axis*(.027+u*.353)[:,None]*f
            plume+=f*rim*(.043-.037*u)[:,None]
            if not ob.low:
                tube(ob,plume,f*mix(.016,.004,u),5,red,tip,6,
                     joint=flex(plume[:,1])*.931,phase=slot,emission=.183*u)
            # Rachis and barbs rotate continuously. The dual crowns are
            # never parallel rings, even in the distant mesh.
            if ob.low:
                w=np.linspace(.0,1.,2)
                barb=plume[:,None,:]+rim[:,None,:]*((1.-u[:,None])**.724*.112*w[None,:])[...,None]*f
                barb[-1,-1]=plume[-1]+rim[-1]*.02
                barb+=axis*w[None,:,None]*.021*f
                ob.grid(barb,np.stack(np.meshgrid(w,u),axis=-1),3,flex(barb[...,1]),
                        mix(red,tip,w[None,:,None]),.184*w[None,:],reverse=sign<0)
            else:
                for j in range(n-1):
                    t=u[j]
                    k=sin(j*1.014)
                    direction=unit(rim[j]+axis*(.32+.21*k))
                    root=plume[j]
                    size=f*(.027+.119*(1.-t)**.783)
                    end_point=root+direction*size
                    edge=unit(np.cross(axis,rim[j]))
                    sides=(.012-.007*t)*np.array([.781,1.,.19])
                    strand=np.array([root,mix(root,end_point,.52)-.015*UP,end_point])
                    p=strand[:,None,:]+edge[None,None,:]*sides[:,None,None]*np.array([-1.,1.])[None,:,None]
                    t=np.linspace(.0,1.,3)[:,None]
                    uv=np.stack(np.meshgrid([.0,1.],t[:,0]),axis=-1)
                    ob.grid(p,uv,3,flex(p[...,1]),mix(red,tip,t[:,None,:])*(.974+.168*k),.284*t)


# key, generator, variation, authoring label and preview location
FORMS=[
    ('oar',kelp,0,'Oarweed',(-5.,-4.)),
    ('crown',kelp,1,'High crown',(-1.3,-4.)),
    ('tangle',kelp,2,'Rust tangle',(2.36,-4.)),
    ('grass',eelgrass,0,'Straw eelgrass',(5.19,-4.)),
    ('grass_blue',eelgrass,1,'Blue eelgrass',(6.361,-4.)),
    ('feather',feather,0,'Silk laver',(-5.5,-.8)),
    ('quill',feather,1,'Gold quill',(-3.61,-.8)),
    ('fan',fan,0,'Red lace',(-.8,-.8)),
    ('fan_gold',fan,1,'Woven sun',(2.53,-.8)),
    ('pipe',pipes,0,'Lantern sponge',(5.01,-.8)),
    ('vase',pipes,1,'Dusky vases',(6.312,-.8)),
    ('nettle',anemone,0,'Bristle rose',(-4.7,1.413)),
    ('star',anemone,1,'Glass nettle',(-3.019,1.413)),
    ('worm',spiral,0,'Copper twin plumes',(-1.467,1.413)),
    ('spiral',spiral,1,'Glaucous twin plumes',(.153,1.413)),
    ('grit',gravel,0,'Blue shingle',(2.53,1.413)),
    ('shells',gravel,1,'Shattered valves',(4.48,1.413)),
    ('step',ledge,0,'Limestone nursery',(-5.234,5.12)),
    ('shale',ledge,1,'Shale ledge',(-1.837,5.12)),
    ('marl',ledge,2,'Iron marl',(1.873,5.12)),
    ('basalt',ledge,3,'Pipe cluster',(5.123,5.12)),
    ('organ',spire,0,'Organ pipes',(-8.,11.07)),
    ('fold',spire,1,'The fold',(-3.064,11.07)),
    ('wall',spire,2,'Wave bench',(2.171,11.07)),
    ('needles',spire,3,'Needle crown',(8.52,11.07)),
    ('arch',vault,0,'Lantern arch',(-8.74,18.85)),
    ('ruin',vault,1,'The broken gate',(8.74,18.85)),
]


def vertex_layer(mesh,name,data):
    dims = data.ndim
    attr=mesh.attributes.new(name, 'FLOAT' if dims==1 else 'FLOAT_VECTOR','POINT')
    attr.data.foreach_set('value' if dims==1 else 'vector',np.ascontiguousarray(data,dtype='f').ravel())


def display_mat():
    # Vertex colours are the Blender study's pigment layer. Lighting and
    # refraction in the game are driven by the Godot water shaders.
    mat=bpy.data.materials.new('Marine tissue and calcite')
    mat.use_nodes=True
    nodes=mat.node_tree.nodes
    principled=nodes.get('Principled BSDF')
    attribute=nodes.new('ShaderNodeAttribute')
    attribute.attribute_name='Tissue'
    attribute.location=(-324,119)
    mat.node_tree.links.new(attribute.outputs['Color'],principled.inputs['Base Color'])
    principled.inputs['Roughness'].default_value=.582
    return mat


def add_mesh(col,library,label,loc,mat):
    p,f,colours,channels=col.buffers()
    mesh=bpy.data.meshes.new(col.name)
    q=p[:,[0,2,1]].copy()
    q[:,1]*=-1.
    mesh.from_pydata(q.tolist(),[],f.tolist())
    assert not mesh.validate(verbose=True),col.name
    mesh.polygons.foreach_set('use_smooth',np.ones(len(f),dtype=bool))
    vertex_layer(mesh,'fixed',colours)
    vertex_layer(mesh,'pigments',np.c_[channels[:,4],np.zeros((len(q),2))])
    vertex_layer(mesh,'bindings',channels[:,:3])
    vertex_layer(mesh,'surface',channels[:,3])
    preview=mesh.color_attributes.new(name='Tissue',type='FLOAT_COLOR',domain='POINT')
    c=np.c_[np.clip(colours,.0,1.)**2.17,np.ones(len(p))]
    preview.data.foreach_set('color',np.ascontiguousarray(c,dtype='f').ravel())
    mesh.color_attributes.active_color=preview
    # UV map in Blender is an aid for hand editing. Exported charts stay
    # attached to point attributes, including user-added modifiers.
    uv=channels[:,[0,3]].copy()
    tiles=np.where(channels[:,1]>11.5,4.,np.minimum(channels[:,1],7.))
    uv[:,0]=(256.*(tiles%4)+8.+240.*uv[:,0])/1024.
    uv[:,1]=1.-(512.*np.floor(tiles/4)+8.+496.*uv[:,1])/1024.
    layer=mesh.uv_layers.new(name='Growth atlas')
    ix=np.empty(len(mesh.loops),np.int32)
    mesh.loops.foreach_get('vertex_index',ix)
    layer.data.foreach_set('uv',np.ascontiguousarray(uv[ix],dtype='f').ravel())
    mesh.update()
    ob=bpy.data.objects.new(label+(' • field' if col.low else ''),mesh)
    ob['export_key']=col.name
    ob['section']='reef'
    ob['export_exact']=True
    ob['study']='Sculpt the local form in Edit Mode. Preserve point attributes.'
    ob.location=(loc[0],loc[1],0.)
    library.objects.link(ob)
    ob.data.materials.append(mat)
    ob.color=tuple(np.r_[np.mean(colours,axis=0)**2.17,1.])
    return len(f)


def generate():
    if not bpy:
        raise RuntimeError('Generate in Blender 4.3.2')
    import export_assets
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    scene=bpy.context.scene
    scene.name='Starfall • Below the tide'
    scene.unit_settings.system='METRIC'
    scene.world=bpy.data.worlds.new('Gallery')
    scene.world.color=(.084,.117,.129)
    material=display_mat()
    close=bpy.data.collections.new('I   Close forms')
    field=bpy.data.collections.new('II   Field silhouettes')
    scene.collection.children.link(close)
    scene.collection.children.link(field)
    cages={}
    totals=[0,0]
    for name,fn,k,label,pos in FORMS:
        for low in (False,True):
            col=Colony(name+('_far' if low else ''),low)
            fn(col,k)
            tris=add_mesh(col,field if low else close,label,pos,material)
            if col.volumes:cages[name]=col.volumes
            totals[int(low)]+=tris
            print(col.name,tris,'triangles')
    # Keep the export block together with the study, as in Anatomy.blend.
    block=bpy.data.texts.new('Export reef.py')
    block.write((BASE/'export_assets.py').read_text())
    notes=bpy.data.texts.new('Read me')
    notes.write('The near and field forms share a local origin. Reveal the second collection to compare silhouettes.\n')
    notes.write('After editing a form in Edit Mode, run Export reef.py. It writes Godot/art/reef/*.bio next to this library.\n')
    notes.write('Version 3 meshes preserve the fixed sRGB, pigments.x luminescence, bindings.xyz (u, tissue chart, flex), and surface v point attributes.\n')
    notes.write('Keep solid profiles inside the current bounds or regenerate cages with Blender/reef.py when changing the rock shapes.\n')
    notes.write('The actual moving current, colour, tears and light on each form are in the Godot reef materials.\n')
    bpy.context.view_layer.update()
    export_assets.export_all()
    field.hide_viewport=True
    field.hide_render=True
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type!='VIEW_3D':continue
            for space in area.spaces:
                if space.type!='VIEW_3D':continue
                space.shading.type='SOLID'
                space.shading.color_type='VERTEX'
                space.shading.light='STUDIO'
                space.shading.show_cavity=True
                space.shading.cavity_type='BOTH'
                space.region_3d.view_location=(.0,2.2,1.42)
                space.region_3d.view_distance=16.31
                space.region_3d.view_rotation=(.817,.548,-.097,-.146)
                space.overlay.show_floor=False
                space.overlay.show_axis_x=False
                space.overlay.show_axis_y=False
    bpy.ops.wm.save_as_mainfile(filepath=str(BASE/'Reef.blend'),compress=True)
    (OUT/'stone.json').write_text(json.dumps(cages,indent=1)+'\n')
    if '--geometry' not in sys.argv:atlas()
    print('Reef',len(FORMS),'forms,',totals,'triangles')


if __name__=='__main__':generate()
