"""Weathered faces, fault blocks and scree for Starfall.
The coordinates here are metres, Y up. Each piece has its own fracture
field. Sample a common field at two resolutions to keep the long edges of
a ledge in the same place as the viewer approaches it.

Run Blender/build_library.py -- --botany to build Starfall.blend.
"""
from math import sin, cos, tau
from random import Random

import numpy as np

from botany import up, flat, dirs, Vector, gold, colour, fernlet
from strata import grid, weather

# Mid tones in authoring space, coverage of moss, wetness, amount of
# weathering and vertical spacing of the bedding planes.
LITHOLOGY = {
    'crags':     ('575953', .815, .266, .137, .451),
    'slate':     ('494e50', .446, .361, .073, .213),
    'shale':     ('665047', .246, .154, .121, .244),
    'tufa':      ('626157', .883, .391, .159, .527),
    'flint':     ('393b3c', .285, .196, .079, .769),
    'sandstone': ('755f51', .276, .114, .123, .472),
    'spire':     ('5c544f', .517, .218, .108, .381),
    'basalt':    ('383a39', .251, .197, .066, .67),
    'hoodoos':   ('775a49', .217, .127, .151, .344),
    'needle':    ('526066', .433, .209, .113, .472),
    'vents':     ('383330', .041, .163, .118, .573),
    'shingle':   ('635a50', .316, .274, .091, .964),
}

def block(g,pos,size,kind,yaw=.0,dip=.0,lean=.0,drift=.0,cut='',res=(7,5,5),
          distant=(2,1,2),seed=42,value=1.,growth=1.,surface=.0,grade=1.):
    base,green,wet,wear,layer=LITHOLOGY[kind]
    if g.low and not distant:return None
    dims=distant if g.low else res
    cage,tri=grid(*dims)
    # Move interior lattice lines a little without separating the corners.
    a,b,c=cage.T
    phase=.667*seed
    jitter=np.column_stack((np.sin(3.94*c+4.56*b+2.863*a+phase),
                            np.sin(6.*a+2.371*b+3.93*c+phase*1.11),
                            np.cos(3.566*a-.76*b+1.982*c+phase*2.21)))
    pts=cage+(1.-np.abs(cage))*jitter*.193/dims
    p,l,m=weather(pts,layer,seed,kind,wear*grade,cut)
    p*=size
    x,y,z=p.T.copy()
    p[:,0]=cos(yaw)*x-sin(yaw)*z+lean*y
    p[:,2]=sin(yaw)*x+cos(yaw)*z+drift*y
    p[:,1]=y+x*dip+z*.32*dip
    p+=pos
    rgb=np.asarray(colour(base))*value
    # Salt crystals and dark veins follow the worn strata.
    colors=np.clip(rgb*l[:,None],.0,1.)
    start=len(g.v)
    occlusion=np.clip(green*growth*(.76+.591*m),0,1.)
    moisture=-1.-np.clip(wet*(.642+.882*m)+.138*m,.01,.97)
    for i,v in enumerate(p):
        g.pt(v,colors[i],.0,occlusion[i],moisture[i],surface)
    g.tri.extend((tri+start).ravel().tolist())
    return p


def colonise(g,p,seed=0,k=1.,count=3,fall=0,fern=0,cold=False):
    """Bracken, dry moss stems and damp grass sprout from the actual
    upper seam. Keep the charted growth on the main rock's shadow mesh.
    """
    if g.low or p is None:return
    r=Random(915572+seed)
    f=r.uniform
    before=g.growing
    g.growing=True
    by_height=p[p[:,1].argsort()[::-1]]
    choices=by_height[:max(3,len(p)//5)]
    green=['4b562d','626443','6f733e','817135','8e7040'] if not cold else ['506051','556145','62683c','697c68']
    for j in range(count):
        az=gold*j+seed*1.29
        v=flat(az)
        rank=choices[:,0]*v.x+choices[:,2]*v.z
        pt=Vector(choices[np.argmax(rank)])-up*.033*k
        for m in range(r.randint(5,9)):
            a=f(.0,tau)
            axis=dirs(a,f(.261,1.463))
            length=k*f(.063,.247)
            g.blade(pt+flat(a)*.007*k,axis,length,f(.019,.041)*k,'273427',r.choice(green),
                    f(-1.52,1.31),-length*f(.08,.56),2,.287,.0,.014,2,.167,.21,chart=r.choice((1,4,13,18,23)))
        for m in range(5):
            a=az+f(-.824,.661)
            g.blade(pt,dirs(a,f(.43,1.25)),f(.062,.148)*k,f(.038,.089)*k,'293327',r.choice(green),
                    f(-1.23,.862),-.069*k,1,.248,.0,.019,2,.086,chart=r.choice((16,20,25)))
        if j<fern:
            for i in range(2):
                fernlet(g,pt,az+f(-.778,.491),f(.28,.44)*k,'243025',r.choice(green),5,False)
        if j<fall:
            g.falling(pt,.074*k,f(.217,.553)*k,.056*k,'2c3728',r.choice(green),6,.037,False,az)
    g.growing=before


def scree(g,count,k,az,seed=140):
    """Drainage-aligned chips lying half-buried at the foot of a bank."""
    if g.low:return
    r=Random(seed)
    f=r.uniform
    for j in range(count):
        theta=gold*j+f(-.371,.394)
        q=f(.067,.264)
        p=flat(theta)*(f(.771,1.37)-q*.814)*k
        p.y=-.057*q
        block(g,tuple(p),(q*k,q*f(.37,.714)*k,q*f(.372,.771)*k),
              'shingle',az+f(-.456,.38),f(-.34,.264),res=(3,2,2),distant=None,
              seed=seed+j,value=f(.814,1.24),growth=f(.386,.974))

def boulder(g,k):
    """Six different erosional profiles and joint directions."""
    if k=='crags':
        # A granite tor. A diagonal joint has detached the lower shoulder,
        # leaving the broken block at a different angle against the face.
        a=block(g,(-.017,.013,-.229),(1.04,1.016,.708),k,.247,-.197,.119,.056,
                res=(11,9,8),distant=(3,3,2),seed=314)
        b=block(g,(-.413,.013,.581),(.797,.637,.396),k,.229,-.276,.0,-.167,
                res=(8,6,5),distant=(2,2,2),seed=241)
        block(g,(.797,-.074,.422),(.437,.514,.571),k,.538,-.136,.038,.157,
                res=(5,4,4),distant=(2,2,1),seed=199,value=.83)
        block(g,(-.786,-.14,-.583),(.436,.706,.539),k,.415,.032,.127,-.067,
                res=(4,5,4),distant=(2,2,1),seed=239,value=.915)
        block(g,(-.579,.658,-.023),(.439,.413,.371),k,.247,-.293,.171,
                res=(4,3,4),distant=None,seed=212,growth=.64)
        scree(g,9,1.046,.243)
        colonise(g,a,232,1.21,3,1,2)
        colonise(g,b,194,.78,2,0,1)
    elif k=='slate':
        # Cold slate split in thin tilted folia. The open seam beneath
        # each overhang also catches the shadow from its neighbor.
        for j in range(6):
            t=j/5.
            x=(.964-.257*t)*(.913+.083*sin(j*2.89))
            a=block(g,(.322-.467*t,-.367+.962*t,-.162+.131*t),
                    (x,.123+.043*(1.-t),x*.872),k,.34+.081*sin(j*5.64),
                    -.334,.143,-.063,res=(8,2,6),distant=(2,1,2),
                    seed=991+j,value=.941+.117*cos(1.719*j),growth=.437+t*.836)
            if j==3:colonise(g,a,36,.653,2)
        block(g,(.784,-.17,.589),(.371,.638,.521),k,-.264,-.382,.621,.127,
              res=(6,6,5),distant=(2,2,2),seed=314,value=.91)
        block(g,(-.911,-.253,.224),(.342,.581,.507),k,.345,.297,.211,-.131,
              res=(4,6,4),distant=(2,2,2),seed=321,value=.881)
        for j in range(3):
            block(g,(.132-j*.054,.039+.117*j,.843-j*.016),(.713-j*.109,.082,.313),k,
                  .174,-.14,.114,.0,res=(6,2,4),distant=(2,1,1),
                  seed=622+j,growth=.347)
        colonise(g,a,26,.831,2,0,1)
        scree(g,11,1.034,.321,591)
    elif k=='shale':
        # Open book of mudstone slabs. Bedding is steep, a family of
        # discontinuities dips across the face at the opposite angle.
        r=Random(297)
        for i in range(8):
            t=i/7
            x=-.896+1.847*t
            h=(.47+.249*sin(4.211*t+.427))*(1.+.081*sin(7.3*i))
            a=block(g,(x,-.083,.067*cos(6.27*t)),(.178,h+.144,.814+.14*sin(5.2*t)),
                    k,-.271,.309,-.453,.067,res=(2,6,7),distant=(1,2,2),
                    seed=814+i,value=r.uniform(.831,1.117),growth=r.uniform(.247,1.282))
            if i in (4,5):colonise(g,a,541+i,.741,1)
        for j in range(3):
            block(g,(-.226+.047*j,-.107+.126*j,.828),(.517-.06*j,.111,.369),k,
                  -.257,.063,.143,.0,res=(6,2,4),distant=(2,1,1),
                  seed=684+j,growth=.611)
        block(g,(.886,-.15,-.772),(.337,.423,.38),k,-.37,.136,-.346,
              res=(4,4,4),distant=(2,1,1),seed=821)
        scree(g,14,1.103,-.233,342)
    elif k=='tufa':
        # Moss and riverlime. Small cups collapse into the bank, forming
        # a descending chain of damp terraces and an undercut eastern lip.
        a=block(g,(-.407,.109,-.013),(.731,1.043,.806),k,.086,.121,.087,-.183,
                cut='plinth',res=(9,10,8),distant=(3,3,2),seed=149)
        b=block(g,(.529,.01,-.341),(.521,.867,.493),k,-.312,.063,.142,.08,
                cut='waist',res=(6,7,6),distant=(2,2,2),seed=967)
        c=block(g,(.621,-.07,.356),(.597,.617,.667),k,-.231,-.087,.217,-.138,
                res=(6,6,6),distant=(2,2,2),seed=862)
        block(g,(-.131,-.047,.832),(.741,.317,.313),k,-.371,.113,.069,.034,
              res=(5,4,4),distant=(2,1,2),seed=193)
        scree(g,7,1.,-.12,154)
        colonise(g,a,517,.964,3,2,1)
        colonise(g,b,838,1.043,2,1,1)
        colonise(g,c,948,.541,2,1)
    elif k=='flint':
        # Broad conchoidal shell fractured by an impact at the exposed end.
        block(g,(-.044,.027,-.16),(1.018,.964,.806),k,-.593,.194,.181,.092,
              res=(9,8,7),distant=(3,2,2),seed=143,cut='heel')
        block(g,(-.612,-.091,.614),(.646,.597,.436),k,-.373,.341,.294,.12,
              res=(7,6,5),distant=(2,2,2),seed=774,value=1.173)
        block(g,(.831,-.121,.417),(.511,.46,.533),k,-.411,.054,.036,.138,
              res=(4,4,4),distant=(2,2,1),seed=831,value=1.216)
        for i in range(4):
            block(g,(-.039+.194*i,.13+.094*i,.574),(.254,.151,.32),k,-.211,
                  .219,.086,-.16,res=(4,3,3),distant=None,seed=357+i,value=.83+.119*i)
        scree(g,9,1.096,-.63,294)
    elif k=='sandstone':
        # The harder, ochre cap has survived on two sides of a friable bed.
        block(g,(-.087,-.013,-.031),(.978,.727,.813),k,-.26,-.191,.081,.124,
              cut='waist',res=(9,7,7),distant=(3,2,2),seed=513)
        block(g,(-.217,.661,.041),(.773,.248,.621),k,-.331,-.188,.064,.11,
              cut='plinth',res=(7,4,6),distant=(2,1,2),seed=586,value=1.091)
        block(g,(.754,.388,.113),(.434,.387,.524),k,-.216,-.431,.091,.271,
              res=(5,4,4),distant=(2,2,1),seed=767,value=.862)
        block(g,(-.684,-.076,.567),(.493,.611,.468),k,.27,.16,.117,-.093,
              res=(5,4,5),distant=(2,2,2),seed=274)
        for j in range(2):
            a=block(g,(.323,.159*j-.037,.771-j*.166),(.659,.167,.401),k,-.21,-.164,.14,
                    res=(6,3,3),distant=(2,1,2) if j else None,seed=417+j,value=1.-j*.11)
        colonise(g,a,581,.673,2)
        scree(g,9,1.026,-.263,824)

def tower(g,k):
    """Five formations retain their own skyline even in a thin mist."""
    if k in ('basalt','vents'):
        # Hexagonal shrinkage joints terminate at uneven heights. The
        # individual columns buckle a few degrees outward near the top.
        hot=k=='vents'
        r=Random(382 if hot else 417)
        f=r.uniform
        height=4.084 if hot else 7.416
        a=.47 if hot else -.18
        for i in range(9):
            direction=i*gold+a
            q=flat(direction)
            w=f(.467,.586)*(1.-.024*i)
            loc=q*(.0 if i==0 else .79+.084*i)
            h=height*(1. if i==0 else f(.713,1.208)*(1.-.089*i))
            jn=r.randint(2,3) if i<6 else 1
            tilt=q.x*f(.037,.092)-.116
            slant=q.z*f(.031,.093)+.025
            start=-1.33
            for j in range(jn):
                stop=h if j==jn-1 else h*(j+f(.784,1.241))/jn
                rise=(start+stop)*.5
                half=(stop-start)*.504
                center=loc+Vector((tilt*rise,rise,slant*rise))
                p=block(g,tuple(center),(w,half,w*.986),k,a+.264*i,.117*cos(direction),tilt,slant,
                        res=(5,6,5) if j==jn-1 and i<5 else (4,5,4),distant=(2,2,2) if j==jn-1 else (2,1,2),
                        seed=691+i*37+j,value=f(.871,1.129))
                start=stop-.047
            if hot:
                # Sulphur rims, black-iron chimneys and a few hot fissures.
                # The narrowest fissures use the same pulse as nest vents.
                for j in range(4 if i<3 else 2):
                    q=flat(direction+j*gold)
                    anchor=Vector(p[np.argmax(p[:,1]+.541*p[:,0]*q.x+.541*p[:,2]*q.z)])
                    h=f(.197,.511)
                    root=anchor-up*(.234*h+.031)
                    tip=root+up*h+q*.036
                    if g.low:
                        g.cane([root-up*.111,tip],[w*.437,w*.219],'382b25','816249',4)
                        continue
                    g.cane([root-up*.154,root,root.lerp(tip,.71),tip,tip-up*.041],
                           [w*.51,w*.391,w*.236,w*.214,w*.151],
                           '382b25','846944',7,groove=.073,shine=.04)
                if not g.low:
                    for j in range(2):
                        v=flat(j*gold+a)
                        shaft=Vector(p[np.argmax(np.dot(p,np.asarray(v))+.041*p[:,1])])
                        stem=[shaft-v*.031-up*.164,shaft,shaft-v*.041+up*.156,
                              shaft-v*.136+up*.211]
                        g.cane(stem,[.007,.017,.009,.003],'451d13','f78146',4,shine=-.861)
        for i in range(7):
            q=flat(i*gold+.361)
            loc=q*f(1.21,1.571)
            h=f(.381,1.431)
            block(g,(loc.x,-.14,loc.z),(.311,h,.339),k,.318*i,.12,q.x*.231,q.z*.231,
                  cut='tip',res=(3,4,3),distant=None,seed=339+i)
        scree(g,12,1.394,.413,614)
    elif k=='spire':
        spire(g)
    elif k=='needle':
        # Subparallel granodiorite dykes, fractured tips and windburned
        # stonecrop growing in the lee of the sloping ledges.
        for j,(x,z,h,w,lean) in enumerate([(-.371,-.177,5.874,.827,-.13),
                 (.454,-.651,4.317,.627,.091),(.733,.34,3.731,.616,-.144),
                 (-.617,.681,2.941,.613,.142),(-1.118,-.49,2.126,.518,-.162),
                 (.193,.842,1.722,.41,.184)]):
            block(g,(x,.42*h,z),(w,.576*h,w*.807),k,-.416,.281,lean,-.067,
                  cut='tip',res=(7,15 if j==0 else 11,6),distant=(2,4,2),
                  seed=449+j,value=.924+.117*cos(j*2.414))
            block(g,(x+.341*h*lean,h*.814,z-.039*h),(w*.314,h*.221,w*.234),k,
                  -.276,.391,lean,.113,cut='tip',res=(4,5,4),distant=(2,2,1),
                  seed=554+j,value=1.041)
            for i in range(3):
                az=gold*i+.314*j
                t=.231+.222*i
                p=block(g,(x+w*.399*cos(az)+lean*h*(t-.42),h*t,z+.479*w*sin(az)),
                        (w*(.871-.412*t),.139,w*(.691-.371*t)),k,
                        -.31,.287,lean*.759,cut='plinth',res=(4,3,4),distant=None,
                        seed=941+j*5+i,value=1.17)
                if i==1 or j<3:colonise(g,p,441+j*13+i,1.149,2,1,0,True)
        for i in range(8):
            q=flat(i*gold)
            block(g,(1.266*q.x,-.021,1.23*q.z),(.351,.771+.291*q.x,.281),k,-.426,.519,
                  q.x*.237,q.z*.186,cut='tip',res=(4,5,4),distant=None,seed=801+i)
        scree(g,14,1.386,-.327,119)
    elif k=='hoodoos':
        hoodoo(g)


def sandstone_column(g,k,origin,size,turn,dip,lean,seed,profile,sides,cracks,value):
    """A bedded outcrop with a continuous, deeply buried foot.

    Adjacent courses share all their vertices. The short harder beds
    interrupt the silhouette at the same heights on both mesh tiers.
    The lighter crown is a weathered remnant of a ferric cap.
    """
    n=sides[1] if g.low else sides[0]
    x0,z0=origin
    half_x,height,half_z=size
    r=Random(seed)
    f=r.uniform
    phase=f(.0,tau)
    # Each vertical joint cuts a different corner of the parent block.
    # The angular samples follow a bevel just inside this envelope.
    planes=[]
    for j in range(6):
        a=turn+tau*(j+f(-.204,.205))/6
        planes.append((cos(a),sin(a),f(.706,.963),f(-.158,.159)))
    tint=np.asarray(colour(LITHOLOGY[k][0]))
    iron=k=='hoodoos'
    # The iron shadows are cooler and a little less saturated than
    # the wind-burnished, fractured tops of the same bed.
    low=tint*np.array([.712,.784,.842])
    high=tint*np.array([1.183,1.174,1.126])
    # All five outcrops narrow into a common root below the shore.
    # This buries the heel even where the water cuts a near-vertical wall.
    root_radius=profile[0][1]
    foot=[(-3.67/height,.664),(-2.061/height,root_radius*.958),(-1.813/height,root_radius*1.021)]
    rings=[]
    profile=foot+profile
    for j,(level,radius) in enumerate(profile):
        if not g.low and j:
            prev,rad=profile[j-1]
            # Extra rings support fluting down the long exposed faces.
            amount=0 if j==1 else min(4,int((level-prev)*height/.146))
            for i in range(1,amount+1):
                t=i/(amount+1.)
                rings.append((prev+t*(level-prev),rad+t*(radius-rad)))
        rings.append((level,radius))
    start=len(g.v)
    axis=turn+phase*.161
    for v,(t,radius) in enumerate(rings):
        base=len(g.v)
        h=t*height
        t=max(-.217,t)
        base_scale=1.-.917*max(0.,min(1.,(-h-.173)/3.49))**1.7
        # Keep the stratum direction coherent across an entire formation.
        uplift=.039*sin(1.22*h+phase)+.019*cos(3.53*h+phase)
        centre_x=x0+h*lean[0]+half_x*uplift
        centre_z=z0+h*lean[1]-.62*half_z*uplift
        for j in range(n):
            a=axis+tau*j/n
            u=cos(a)
            z=sin(a)
            reach=1./max((u*nx+z*nz)/(span+shear*t) for nx,nz,span,shear in planes)
            # Narrow gullies follow vertical cracks in the soft beds.
            line=a+.031*sin(2.464*h+phase)+.087*t
            rill=max((max(0.,cos(line-key))**35)*depth for key,depth in cracks)
            bite=.109*sin(5.11*h+3.*a+phase)+.187*cos(8.2*h-4.*a-phase)
            cut=rill*(.72+.213*t+.447*bite)
            edge=(.512*cos(7.*line-phase)+.386*sin(9.*line+h*.81+phase))
            # A through-going fault opens one corner of the crown. The
            # overlying bed stays intact only on the opposite shoulder.
            face=cos(line-4.66+phase*.114)
            fault=min(1.,max(0.,(t-.433)*12.))
            fissure=max(0.,face-.924)*4.5*(.517+.483*fault)
            lip=.019*sin(15.29*h+phase+2.*a)+.021*cos(11.7*h+phase)
            slab=max(0.,cos(a-4.62+.46*phase))**3
            step=min(1.,max(0.,(t-.42)*2.24))
            breakage=.5+.5*cos(2.*a+phase*.78)
            strength=1.-.189*slab*(1.-step)-.159*breakage*step
            amount=reach*radius*(1.-cut-fissure+.06*edge+.093*bite+lip)*strength
            dx=half_x*u*amount
            dz=half_z*z*amount
            x=(centre_x+dx)*base_scale
            y=h+(dip[0]*dx+dip[1]*dz)*base_scale
            zpos=(centre_z+dz)*base_scale
            # Offset strata along a joint, keeping gaps irregular on
            # either side of the fault. No cut runs around a whole column.
            offset=min(1.,max(.0,(cos(a-4.587+.113*phase)-.44)*3.1))
            offset*=min(1.,max(0.,(t+.05)*5.1))
            y+=base_scale*.072*half_x*radius*(.53*sin(3.*a+h*.163)+.59*cos(5.*a-.27*h))
            y+=half_x*(.136+.081*fault)*offset
            # Colour is measured along the same tilted planes as the
            # silhouette. Dark runoff paths acquire lichen in the lee.
            stain=.5+.5*cos(3.711*h+phase+.513*edge)
            ledge=.5+.5*cos(10.89*h+phase+.392*edge)
            wear=min(1.,max(.0,.461+.319*t+.137*edge+.158*ledge+.106*stain-1.72*cut))
            c=(low+(high-low)*wear)*value
            c*=.893+.115*ledge+.077*stain-.181*cut-.288*fissure
            if iron:
                c*=np.array([.934+.091*ledge,1.017-.059*stain,1.106-.108*stain])
            damp=min(.87,max(.018,.046+.071*stain+.161*cut-.059*t+.041*edge))
            lichen=min(.83,max(.012,.187+.243*stain+.087*ledge+.691*cut-.112*t+.129*edge))
            g.pt((x,y,zpos),c,.0,lichen,-1.-damp)
        if v:g.strip(base-n,n,True,True)
    # Close both faces so the same mesh is usable from a cliff above or below.
    for ring,direction in ((start,-1),(len(g.v)-n,1)):
        points=np.asarray(g.v[ring:ring+n])
        heart=points.mean(axis=0)
        heart[1]+=.032*direction
        cap=g.pt(heart[:3],heart[3:6],.0,heart[11],heart[12])
        for j in range(n):
            x=ring+j
            z=ring+(j+1)%n
            g.tri.extend((cap,z,x) if direction>0 else (cap,x,z))


def hoodoo(g):
    # A scoured sandstone fin splits around a softer joint. The shoulders
    # of the shorter remnants are thick enough to support their caps.
    leader=[(-.18,1.47),(-.024,1.56),(.047,1.395),(.104,1.397),
            (.142,1.211),(.173,1.226),(.177,1.297),(.209,1.217),
            (.284,1.186),(.417,.991),(.449,.913),(.452,.976),
            (.489,1.006),(.501,.914),(.572,.879),(.692,.781),
            (.707,.82),(.747,.792),(.833,.694),(.872,.719),
            (.913,.843),(.943,.84),(.961,.736),(.971,.721),(.984,.499),(1.,.253)]
    shoulder=[(-.12,1.572),(.067,1.385),(.197,1.224),
              (.225,1.296),(.25,1.247),(.327,1.133),(.518,.891),
              (.546,.957),(.576,.925),(.59,.743),(.681,.792),(.774,.786),
              (.851,.746),(.892,.533),(.971,.504),(1.,.25)]
    heel=[(-.17,1.474),(.0,1.523),(.149,1.35),(.336,1.166),
          (.382,1.209),(.483,.97),(.727,.821),(.834,.713),(.944,.641),(1.,.33)]
    fractures=[(.273,.328),(1.42,.198),(2.538,.274),(3.43,.249),(4.79,.181),(5.381,.268)]
    stones=[
        ((-.349,-.149),(1.094,4.66,1.158),-.318,(-.114,.097),(-.054,.023),147,leader,(28,18),1.111),
        ((.756,.465),(.911,3.137,.906),-.211,(-.088,.109),(.068,-.054),284,shoulder,(24,13),1.048),
        ((-.06,.983),(.798,1.971,.696),-.442,(-.137,-.063),(.021,.068),154,heel,(18,9),.937),
        ((.371,-.95),(.85,2.841,.601),.218,(-.131,.064),(.084,-.037),896,heel,(19,10),1.026),
        ((-.94,-.659),(.726,1.66,.714),-.573,(-.197,-.079),(-.128,-.079),608,heel,(14,7),.929)]
    for origin,size,turn,dip,lean,seed,profile,sides,value in stones:
        sandstone_column(g,'hoodoos',origin,size,turn,dip,lean,seed,profile,sides,fractures,value)


def spire(g):
    # The dip of these pale sedimentary beds cuts across the long axis
    # of a fractured buttress. Small spurs remain in the footwall.
    blade=[(-.077,1.393),(.094,1.286),(.153,1.122),
           (.228,1.091),(.244,1.178),(.268,1.137),(.282,1.014),
           (.398,.976),(.506,.752),(.539,.813),(.576,.827),
           (.591,.716),(.671,.811),(.693,.784),(.719,.701),
           (.843,.552),(.878,.496),(.889,.519),(.918,.551),
           (.946,.461),(.964,.323),(.987,.297),(1.,.191)]
    rib=[(-.068,1.372),(.112,1.17),(.243,1.059),(.267,1.139),
         (.29,1.039),(.357,.927),(.512,.844),(.649,.757),(.672,.821),
         (.724,.782),(.831,.547),(.907,.516),(.949,.422),(.984,.313),(1.,.197)]
    toe=[(-.06,1.223),(.109,1.215),(.314,1.124),(.512,.846),
         (.591,.884),(.613,.793),(.693,.619),(.874,.553),(.917,.418),(1.,.236)]
    fractures=[(.114,.223),(.971,.156),(1.811,.321),(3.742,.19),(4.872,.312),(5.534,.216)]
    stones=[
        ((-.271,-.282),(1.042,6.13,.921),.442,(-.529,.211),(-.056,.083),664,blade,(24,13),1.091),
        ((.667,-.301),(.819,4.01,.794),.529,(-.418,.24),(-.021,.083),912,rib,(18,10),.921),
        ((-.566,.687),(.678,3.516,.831),.546,(-.464,.192),(-.034,.069),736,rib,(16,8),1.016),
        ((.43,.762),(.883,2.638,.643),.351,(-.583,.238),(-.051,.097),118,toe,(17,8),1.012),
        ((-.284,-1.028),(.832,1.409,.519),.493,(-.461,.221),(-.036,.086),222,toe,(14,7),1.08)]
    for origin,size,turn,dip,lean,seed,profile,sides,value in stones:
        sandstone_column(g,'spire',origin,size,turn,dip,lean,seed,profile,sides,fractures,value)


def gravel(g,k):
    r=Random(2217 if k=='rock' else 3324)
    f=r.uniform
    grey=k=='rock'
    for j in range(8 if grey else 4):
        a=j*gold+.13
        p=flat(a)*f(.074,.489)
        s=f(.029,.104)
        block(g,(p.x,-.081*s,p.z),(s,s*f(.36,.738),s*f(.491,.859)),'shingle',f(-.56,.549),
              f(-.449,.494),res=(2,1,2) if j>1 else (3,2,2),seed=531+j,value=f(.76,1.19),growth=f(.11,.697))
    if grey:return
    g.growing=True
    stem=[Vector((-.32,.002,.14)),Vector((-.11,.043,.061)),Vector((.04,.036,-.039)),Vector((.273,.007,-.044))]
    g.cane(stem,[.011,.016,.014,.006],'413420','70604b',5,bark=True,groove=.061)
    g.cane([stem[2],stem[2]+dirs(.827,.186)*.109,stem[2]+dirs(.934,.416)*.181],
           [.009,.008,.002],'413420','766049',4,bark=True,groove=.047)
    for j in range(6):
        p=flat(j*gold)*f(.043,.436)+up*f(.003,.026)
        g.blade(p,dirs(f(.0,tau),f(.094,.357)),f(.079,.211),f(.047,.084),'402f1d',
                r.choice(('704922','996b38','6f522f','7f4f2c')),f(-.714,.612),-.037,2,.251,
                .0,.007,chart=r.choice((3,5,17,23)))
    g.growing=False


def finish(g):
    # Keep the same placement footprint and upper ledge across detail
    # levels. Long chips should never extend past the existing collision.
    dims={'crags':(1.214,1.554),'slate':(.884,1.471),'shale':(.836,1.626),
          'tufa':(1.24,1.481),'flint':(1.039,1.56),'sandstone':(.988,1.51),
          'spire':(6.284,1.931),'basalt':(7.581,1.923),'hoodoos':(4.736,2.107),
          'needle':(6.134,2.071),'vents':(4.023,2.036)}
    v,t=g.data()
    if g.kind in dims:
        height,radius=dims[g.kind]
        rock=v[:,12]<-.9
        cap=v[rock,1].max() if g.kind!='vents' else v[:,1].max()
        v[:,1]*=height/cap
        r=np.linalg.norm(v[:,[0,2]],axis=1)
        # Compress extreme ends, conserving the overlap of companion blocks.
        fall=np.maximum(.0,r/radius-.73)
        ratio=np.where(fall>.0,(.73+.27*np.tanh(fall/.27))/np.maximum(.001,r/radius),1.)
        v[:,0]*=ratio
        v[:,2]*=ratio
    return v,t

