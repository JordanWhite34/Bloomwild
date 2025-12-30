"""Build editable secondary organs for the creature workshop.

    blender -b --factory-startup --python-exit-code 1 --python Blender/armory.py

All purchases grow in +Y, root at (0,0,0). Blade margins and fin rays
use anatomical, longitudinal UVs. Spare binding channels denote the
direction of growth for a rigid part. The two moving mouths have separate
upper and lower hinges centered at (0,.017,-.026), in workshop space.
"""
from pathlib import Path
from math import pi,tau,sin,cos,exp,sqrt,atan2
import bpy
import numpy as np
import sys
sys.path.insert(0,str(Path(__file__).resolve().parent))
from ridgeback import Skin,head,ink,bell,smooth,lerp,grain,vec,UP,NOSE,RIGHT
from paws import unit,spline,pigment_material,OUT,power
from regalia import HIDE,NECK,UMBER,BRONZE,JET,TINE,IVORY,CHALK,RUSSET,WINE,FLESH
from regalia import BLOOD,TIP,SILK,BRASS,INNER,BLAZE,horn,sway

WAX=ink(.084,.064,.046,.217,.033,.297)
TENDON=ink(.021,.019,.013,.123,.367,.266)
SHEET=ink(.041,.031,.028,.193,.064,.397)
PAD=ink(.025,.024,.018,.287,.227,.141)
ASH=ink(.071,.057,.037,.193,.057,.492)
HORN=ink(.073,.051,.042,.091,.036,.461)
MUCOSA=ink(.231,.071,.059,.058,.014,.062)
TONGUE=ink(.438,.151,.129,.016,.084,.043)
ROOT=ink(.293,.191,.123,.086,.037,.021)
BONE=ink(.596,.518,.422,.037,.075,.028)
OPAL=ink(.201,.238,.241,.0,.354,.264)
DUSK=ink(.031,.036,.046,.107,.024,.203)
OIL=ink(.069,.081,.1,.041,.126,.613)
PITH=ink(.029,.017,.013,.113,.012,.041)


def closed(f,dims,sample):
    rows,sides=dims[f.level]
    f.grid(rows,sides,sample)


def line(f,path,hue=HIDE,tip=WAX,bone=0,axis=RIGHT,dims=((19,11),(8,6),(4,4)),
         shine=.074,detail=.063,edge=.287):
    def stain(t,a,x,y):
        dye=lerp(hue,tip,smooth(.124,.931,t))
        return dye*(.947+.079*y+.116*grain(6.72*t,2.171*x)+.039*cos(23.172*t+.737*a))
    def uneven(t,a,x,y):
        furrow=.5+.5*cos(t*38.4+.721*y+.41*sin(t*8.377))
        return 1.+detail*(grain(t*6.42,x*3.17)-.729*furrow**3+.347*sin(18.334*x+2.941*t))
    f.tube(path,stain,bone=binding(bone),rows=tuple(a for a,b in dims),sides=tuple(b for a,b in dims),
           up=axis,shine=shine,detail=uneven,power_shape=1.-.517*edge)


def binding(bone):
    return bone if callable(bone) else head(bone)


def wedge(f,anchor,forward,axis,width,length,height,rise,phase,
          dims=((29,19),(15,11),(7,6)),spread=.0):
    # Each shield tapers under the next. The spine is polished, its outer
    # margins pitted and delaminated, turning down behind the leading lip.
    long=unit(forward)
    across=unit(np.cross(axis,long))
    up=unit(np.cross(long,across))
    def plate(t,u):
        a=tau*u
        sn,cn=sin(a),cos(a)
        x,y=power(sn,.761),power(cn,.672)
        bevel=abs(x)
        top=max(.0,y)
        # Keep the silhouette irregular through the flank. Fade the
        # strongest grooves and curl toward the solid, beveled tip.
        flare=smooth(.0,.216,t)*smooth(1.,.641,t)
        lappet=t-.009*cos(16.72*sn+.836*phase)*bevel*flare
        edge=bell((t-.824)*7.36)
        seam=sin(32.873*t+2.988*sn+phase*.381)
        spine=bell((sn+.093*cos(4.44*t+phase))*6.461)
        slot=bell((abs(sn)-.542+.097*sin(t*8.21))*13.92)
        stain=grain(4.151*sn+.864*phase,t*5.43)
        wound=bell((sn+.437-.123*phase-.167*t)*39.)*smooth(.579,.892,t)
        notch=(.053+.049*sin(2.86*phase))*bell((sn-.534*cos(2.11*phase))*17.)*smooth(.66,1.,t)
        # Arc the rear into a shallow cusp, with a second notch just
        # outside the centre line. A cupped lip wraps below each flank.
        contour=.899+.111*cos(4.4*t-2.716)
        span=width*(.457+.543*max(.0,sin(2.613*t+.411))**.578)*contour
        span*=.044+.956*(1.-smooth(.639,1.012,t)**1.25)
        span*=1.+.024*stain*flare+.033*sin(5.713*phase+4.816*t)
        thick=height*(.521+.479*sin(t*pi))*(1.-.649*smooth(.469,.997,t))
        thick*=1.+flare*(.167*spine-.076*slot+.091*stain)
        lateral=x*span+spread*t*t+.013*width*sin(23.8*t+phase)
        depth=length*(lappet-.003*t*(1.-flare)-flare*(.061*x*x+.066*edge*bevel+.674*notch))
        z=rise*(.569*t+.662*sin(1.947*t))-.117*width*bevel**3*flare
        z-=width*(.011+.006*t)*(1.-flare)
        z+=height*(.337*spine-.119*slot-.098*wound+.091*stain)*top*flare
        z-=width*.126*edge*x*x*flare
        z+=thick*y+.017*width*seam*edge*flare
        p=anchor+long*depth+across*lateral+up*z
        n=up*cn+across*sn-long*.162
        dye=lerp(JET,HORN,.391+.23*stain+.129*seam)
        dye=lerp(dye,TINE,.287*spine+.213*bevel+.343*smooth(.746,.974,t))
        dye*=.967+.114*stain+.093*seam-.216*wound-.126*slot+.131*y
        return p,n,dye,(0.,0.,t),5.+x
    closed(f,dims,plate)


def guards(f,kind):
    if kind=='scales':
        # A radial fan, tipped outwards along alternating rows.
        for j in range(11 if f.level<2 else 7):
            j=j if f.level<2 else j+2
            v=j/10.
            a=-1.+2.*v
            yaw=.843*a+.032*sin(j*3.761)
            x=.174*a-.011*sin(2.11*j)
            z=.042-.107*abs(a)+.039*cos(4.733*j)
            up=vec(.0,.791,.611)
            d=vec(sin(yaw),.938-.218*a*a,-.66*cos(yaw)-.094)
            q=1.-.236*abs(a)+.05*cos(j*11.471)
            q*=1. if j%2==0 else .872
            start=vec(x,-.051,z)
            wedge(f,start,d,up,.071*(1.+.14*f.level),.414*q,.023,.021,j*.796,
                  ((15,11),(8,7),(4,4)),.033*a)
        return
    guard=kind=='armor'
    count=4 if guard else 3
    for j in range(count):
        t=j/(count-1)
        base=vec(.007*sin(3.77*j),-.037 if guard else -.051,.323-.418*t if guard else .356-.421*t)
        size=1.-.29*t if guard else .927+.07*cos((t-.473)*4.)
        w=(.231 if guard else .25)*size
        rise=.177 if guard else .143
        wedge(f,base,vec(.014*sin(j),.109+.037*t,-1.),UP,w,.424 if guard else .39,
              .037 if guard else .024,rise-.037*t,j*2.731,((28,23),(13,11),(7,6)))
        if not guard or f.level>1:continue
        for s in (-1.,1.):
            flank=base+vec(s*w*.518,.026,-.046)
            wedge(f,flank,vec(.374*s,.137,-1.),UP,w*.481,.297,.021,.106,j*.937+s,
                  ((12,11),(7,6),(4,4)))


def fang(f,talon=False):
    # Sabres leave the jaw nearly straight. A talon curves over a fleshy
    # sheath, with an asymmetrical lateral groove on each cutting edge.
    if talon:
        track=np.array([(.0,-.08,-.01,.04,.046),(.0,.017,.004,.078,.081),
            (.0,.091,.022,.091,.113),(.0,.179,.064,.077,.094),
            (.003,.255,.131,.067,.067),(.008,.309,.198,.048,.049),
            (.013,.343,.26,.031,.032),(.016,.364,.322,.017,.014),
            (.021,.369,.371,.0018,.0026)])
    else:
        track=np.array([(.0,-.124,.003,.041,.061),(.0,-.027,-.003,.071,.087),
            (.003,.038,.0,.087,.092),(.013,.093,.013,.079,.081),
            (.019,.177,.022,.067,.073),(.03,.259,.026,.057,.056),
            (.041,.339,.008,.046,.044),(.049,.406,-.031,.031,.029),
            (.053,.456,-.054,.012,.017),(.054,.482,-.067,.002,.002)])
    def blade(t,u):
        a=tau*u
        x,y=sin(a),cos(a)
        p=spline(track,t)
        d=unit(spline(track,t+.001)[:3]-spline(track,t-.001)[:3])
        across=unit(np.cross(RIGHT,d))
        side=unit(np.cross(d,across))
        groove=bell((abs(x)-.726+.052*cos(t*8.213))*11.37)
        fluting=.5+.5*cos(61.397*t+1.67*x+3.267*y)
        mark=.5+.5*sin(32.1*u+3.831*t+.737*cos(7.29*t))
        volume=(1.-.131*groove+.036*mark-.032*fluting)
        offset=side*p[3]*power(x,.767)+across*p[4]*power(y,.912)
        location=p[:3]+offset*volume
        dye=lerp(HIDE,ROOT if not talon else JET,smooth(.071,.294,t))
        dye=lerp(dye,BONE if not talon else TINE,smooth(.161,.783,t))
        dye=lerp(dye,IVORY,.527*smooth(.742,.936,t))
        dye*=.942-.127*groove+.066*mark+.049*fluting+.067*grain(2.63*x,6.716*t)
        return location,side*x+across*y,dye,(0.,0.,t),8.+x
    closed(f,((42,23),(17,11),(9,7)),blade)
    for s in (-1.,1.):
        path=[(.0,-.064,.019,.063,.043),(.061*s,.013,.013,.046,.081),
              (.079*s,.055,.014,.04,.063),(.068*s,.097,.046,.033,.047),
              (.041*s,.129,.077,.021,.027),(.009*s,.146,.082,.009,.013)]
        line(f,path,UMBER,HIDE if talon else WINE,axis=UP,
             dims=((21,14),(9,8),(5,4)),edge=.186)


def brambles(f):
    for s in [-1,0,1]:
        h=.9 if s==0 else .666
        dz=-.043 if s==0 else .119
        x=.121*s
        path=[(x,-.086,dz+.003,.061,.061),(x,.017,dz,.083,.087),
              (x+.017*s,.119,dz-.029,.079,.056),
              (x+.048*s,.293*h,dz-.053,.061,.05),
              (x+.072*s,.417*h,dz-.111,.047,.041),
              (x+.091*s,.526*h,dz-.196,.031,.032),
              (x+.113*s,.584*h,dz-.289,.013,.014),
              (x+.124*s,.553*h,dz-.37,.002,.003)]
        horn(f,path,1.742*(s+.231),0,tine=False,rows=(33,14,8),sides=(16,8,5))
        if f.level==2:continue
        for k in range(2):
            p0=vec(*path[4+k][:3])
            sub=[(*p0,.026,.029),(*(p0+vec(.0,.021,.032)),.023,.026),
                 (*(p0+vec(.011*s,.011,.071)),.014,.016),(*(p0+vec(.017*s,-.021,.101)),.002,.003)]
            horn(f,sub,.35*s+.821*k,0,rows=(9,6,5),sides=(8,5,4))


def geodes(f):
    # Twinned mineral crystals with irregular faces, blunted prism
    # edges, a dark attachment seam and brittle sloping termination.
    count=f.lod(11,7,5)
    for j in range(count):
        angle=j*2.382
        height=.487 if j==0 else .264+.053*cos(j) if j<4 else .158+.056*cos(2.736*j)
        spread=0. if j==0 else .131 if j<4 else .151
        x=spread*sin(angle)*.716
        z=spread*cos(angle)*1.443
        root=vec(x,-.103+.024*sin(j),z)
        d=vec(.068+.337*x,height-root[1],.294*z)
        width=.106 if j==0 else .074 if j<4 else .041+.016*abs(sin(j*.711))
        spin=.473*j
        def rim(shift):
            a=shift*pi/3.+spin
            return vec(sin(a),.0,cos(a))
        def crystal(t,u):
            side=u*6.
            k=int(side)
            r=side-k
            # Most geometry lies inside a planar face. Two narrow bevels
            # catch side light as the animal turns in the workshop.
            if f.level==0:r=[.024,.954,.997][round(r*3.)]
            if f.level==1:r=.014 if r<.24 else .969
            left=rim(k)
            right=rim(k+1)
            v=lerp(left,right,r)
            lead=.137*left[0]-.063*left[2]
            mute=.74+.213*sin(k*5.913+j*4.37)
            radius=width*(1.-.106*t)*(1.+.072*sin(8.53*v[0]+j*.481))
            edge=clamp01((t-.789)/.211)
            radius*=1.-.961*edge
            layer=grain(5.417*v[0]+.73*j,5.113*t)
            radius*=1.+.013*layer-.043*bell((t-.46)*36.2)
            p=root+t*d+radius*v
            cap=.038*v[2]+.026*v[0]
            p[1]+=cap*bell((t-.815)*7.67)
            tint=lerp(UMBER,DUSK,smooth(.023,.166,t))
            tint=lerp(tint,OIL,smooth(.179,.419,t))
            tint=lerp(tint,OPAL,.82*smooth(.714,.961,t+.081*layer))
            dye=tint*(mute+.134*layer+.278*lead+.199*edge)
            return p,v+UP*edge,dye,head(0),-.113*edge
        closed(f,((15,18),(8,12),(5,6)),crystal)
        if f.level<2:
            q=root+.348*d
            line(f,[(*root,width*.816),(*(root+.167*d),width*1.043),
                 (*q,width*.987),(*(q+UP*.026),width*.413)],
                 UMBER,WAX,axis=RIGHT,dims=((7,11),(5,8),(3,5)))

def clamp01(x):
    return max(.0,min(1.,x))


def fan(f,kind):
    # Dorsal sails spread along Z, fingers and paddle ribs along X. Each
    # membrane joins the curved neighbouring fingers along their full run.
    flipper=kind=='flippers'
    web=kind=='web'
    comb=kind=='fins'
    palm=flipper or web
    if palm:
        into=RIGHT
        normal=NOSE
        points=([[-.263,.61,-.268],[-.188,.776,-.279],[-.037,.893,-.286],
                 [.113,.846,-.268],[.223,.687,-.213],[.239,.479,-.168]]
                if flipper else
                [[-.211,.338,.041],[-.116,.486,.054],[.011,.533,.039],
                 [.132,.458,.016],[.221,.311,.039]])
    else:
        into=NOSE
        normal=RIGHT
        points=([[-.013,.584,.124],[.021,.464,-.266],[-.033,.386,-.548],[.009,.327,-.771]]
                if comb else
                [[.006,.271,.248],[-.021,.413,.206],[-.039,.528,.047],
                 [.013,.564,-.126],[.031,.541,-.286],[.017,.411,-.393],
                 [.014,.261,-.409],[.006,.096,-.397]])
    rays=np.array(points,dtype=float)
    count=len(points)
    def rod(j,t):
        v=j/(count-1)
        if palm:
            base=vec(.117*(v-.5),-.074,.0)
            mid=vec(rays[j][0]*(.916 if flipper else .866),.279 if flipper else .176,-.041 if flipper else .007)
        else:
            base=vec(.0,-.084,.173-v*(.417 if comb else .548))
            mid=vec(.0,.162 if comb else .166+.094*sin(pi*v),.216-.572*v)
            if comb:mid[2]=.143-.598*v
        p=(1.-t)**2*base+2.*t*(1.-t)*mid+t*t*rays[j]
        p+=.009*normal*sin(t*pi)*sin(8.716*t+1.584*j)
        return p
    for j in range(count-1):
        def membrane(t,v):
            a=v*tau
            x,y=sin(a),cos(a)
            u=.5+.5*power(x,.892)
            bend=.011 if flipper else .047 if comb else .041 if web else .032
            top=1.-.046*(.5+.5*cos(3.512*j))
            top-=.166 if comb else .122 if web else .013 if flipper else .033
            v0=t*(top-bend*1.7*sin(pi*u))
            n=normal if not palm else unit(vec(.0,.19+.21*t,1.))
            p=lerp(rod(j,v0),rod(j+1,v0),u)
            thickness=.032 if flipper else .016 if web else .014 if comb else .013
            sheet=thickness*(.94-.712*t)*power(y,.726)
            bow=sin(pi*u)
            scoop=.018*cos(j*.742+.213)
            fiber=sin(t*23.171+u*10.31+1.116*sin(7.94*t))
            streak=sin(72.56*u-2.31*t-.34*cos(t*7.41+1.11*j))
            margin=bell((t-.796-.089*bow)*18.)
            sheet*=1.+.223*streak+.113*fiber
            p+=n*(sheet+scoop*bow*(.167+.833*t))-.009*UP*fiber*t*bow
            amber=lerp(SHEET,TENDON,.43+.284*sin(2.145*j))
            base=lerp(UMBER,HIDE,.27+.27*sin(28.14*u))
            if not palm:amber=lerp(amber,RUSSET,.412*smooth(.427,.892,t))
            c=lerp(base,amber,smooth(.118,.683,t))
            veins=bell((u-.348-.143*sin(4.77*t+j))*26.479)
            forks=bell((abs(u-.667)-.541*(t-.497))*41.1)
            c=lerp(c,BLOOD,(.291*veins+.217*forks)*smooth(.16,.44,t))
            c=lerp(c,IVORY,.316*smooth(.891,.988,t))
            tint=c*(.916+.09*fiber+.072*streak-.217*margin+.164*grain(3.284*x,7.261*t))
            return p,n*y+into*x*.41,tint,(0.,0.,u),11.+t
        closed(f,((26,16),(12,9),(5,6)),membrane)
    if palm:
        def palm_pad(t,u):
            a=tau*u
            x,y=sin(a),cos(a)
            wide=(.061+.118*t)*(.583+.413*sin(t*pi))
            p=lerp(rod(0,t*.69),rod(count-1,t*.69),.5)
            p+=vec(x*wide,.123*abs(x)*t,-.026*t)
            p+=NOSE*y*(.046+.031*sin(pi*t))*(1.-.839*t)
            c=lerp(UMBER,PAD,.74+.198*y+.119*grain(4.61*t,6.276*x))
            return p,vec(x,.0,y),c*(.96+.121*sin(18.29*x+6.719*t)),head(0),.041
        closed(f,((24,20),(11,12),(6,7)),palm_pad)
    for j in range(count):
        path=[]
        for i in range(11):
            t=i/10.
            p=rod(j,t)
            w=.034 if flipper else .029 if web else .041 if comb else .026
            pulse=.5+.5*cos(t*18.73+1.17*j)
            swelling=bell((t-.527)*14.659)+.94*bell((t-.786)*16.)
            r=w*(1.+.127*pulse+.238*swelling)*(.91-.597*t)
            if not palm:r*=1.-.878*smooth(.786,.989,t)
            if palm:r*=1.-.727*smooth(.889,1.,t)
            path.append((*p,r,r*.887))
        if comb:
            horn(f,path,.178+j*1.83,0,rows=(33,13,7),sides=(19,9,6))
        else:
            line(f,path,UMBER,BRASS if not palm else ASH,axis=normal,edge=.339,
                 dims=((26,10),(12,6),(5,4)))
        if web:
            p0=rod(j,.876)
            p1=rod(j,1.)
            d=unit(p1-p0)
            horn(f,[(*p0,.013,.016),(*(p0*.63+p1*.37),.017,.018),(*p1,.013,.012),
                 (*(p1+d*.033+NOSE*.018),.009,.008),(*(p1+d*.041+NOSE*.031),.002,.001)],
                 j*.738,0,tine=True,rows=(12,6,4),sides=(8,5,4),axis=NOSE)
    if not palm:
        line(f,[(.0,-.049,-.441,.013,.021),(.0,-.013,-.317,.061,.054),
             (.0,.009,-.117,.066,.069),(.0,.017,.054,.079,.069),
             (.0,.008,.173,.067,.046),(.0,-.034,.239,.017,.027)],
             HIDE,TENDON,axis=UP,dims=((21,16),(11,9),(6,5)))

def operculum(f):
    for slot in range(3):
        # Each gill has a cartilage arch, a thinner overlying opercular
        # plate, and a red comb of exposed branchial lamellae.
        z=.13-.114*slot
        depth=.128+.049*sin(pi*.5*slot)
        def arch(t):
            a=-1.+2.*t
            b=max(.0,1.-a*a)**.817
            return vec(.191*a,-.041+depth*b,z-.048*b)
        path=[]
        for k in range(15):
            t=k/14.
            p=arch(t)
            r=.013+.011*sin(pi*t)
            path.append((*p,r,r*1.463))
        line(f,path,ASH,TENDON,axis=NOSE,dims=((26,10),(11,7),(6,5)))
        def flap(t,u):
            x,y=sin(tau*u),cos(tau*u)
            q=.5+.5*x
            p=arch(q)
            p[1]=lerp(-.055,p[1],t)
            p[2]+=y*.026*(1.-.69*t)+.033*(1.-t)-.021*t
            p[1]+=.008*t*sin(22.173*x)
            shade=grain(3.729*x,t*4.96)
            base=lerp(HIDE,ASH,.246+.317*t+.117*shade)
            return p,vec(x,.25,y),base*(.914+.113*shade),head(0),.049
        closed(f,((12,31),(8,14),(4,8)),flap)
        for j in range(f.lod(15,8,4)):
            t=(j+.731)/(f.lod(15,8,4)+.461)
            base=arch(t)
            tip=arch(t)
            hue=lerp(BLOOD,WINE,.246+.389*sin(pi*t))
            tip[2]-=.074
            tip[1]=-.026
            c=base+vec(.009*sin(4.728*j),-.039,-.059)
            r=.009+.004*sin(pi*t)+f.level*.002
            path=[(*base,r,.017),(*c,r*.977,.014),(*tip,r*.591,.009)]
            line(f,path,hue,FLESH,axis=RIGHT,dims=((7,6),(5,4),(3,3)),shine=.123,edge=.491)


def sac(f):
    # A corrugated toxin reservoir, raised cuticle around its duct and
    # fine branching vessels growing over elastic folds.
    def blister(t,u):
        x,y=sin(tau*u),cos(tau*u)
        w=.044+.124*max(.0,sin(pi*t**.83))**.716
        w*=1.-.529*smooth(.631,.93,t)
        ridge=.5+.5*sin(6.*tau*u+1.372*t)
        n=grain(3.874*x+.463*t,t*5.349)
        furrow=bell((t-.693)*25.3)
        volume=w*(.951-.114*ridge**4+.053*n-.116*furrow)
        p=vec(.031*t+volume*x,-.084+.476*t,.016+.033*sin(4.832*t)+volume*y)
        tint=lerp(HIDE,BLOOD,smooth(.041,.443,t))
        tint=lerp(tint,RUSSET,.61*bell((t-.633)*3.91))
        tint=lerp(tint,JET,smooth(.742,.947,t))
        return p,vec(x,.33,y),tint*(.937+.137*n-.133*ridge**4-.143*furrow),head(0),.148
    closed(f,((39,26),(17,13),(8,8)),blister)
    for j in range(f.lod(9,6,3)):
        path=[]
        for k in range(9):
            t=.063+.88*k/8.
            u=(j+.219)/f.lod(9,6,3)+.047*sin(7.849*t+j*.347)
            p,n,_,_,_=blister(t,u)
            r=.017-.013*t
            path.append((*(p-.341*r*n),r,r*.719))
        line(f,path,ASH,INNER,axis=RIGHT,dims=((16,8),(8,5),(4,4)),shine=.11)
    line(f,[(.017,.318,.0,.029,.032),(.029,.37,-.022,.039,.042),
            (.036,.401,-.027,.023,.026),(.04,.433,-.033,.013,.012),
            (.047,.443,-.064,.001,.002)],INNER,BRONZE,axis=RIGHT,dims=((19,14),(9,8),(5,5)))

def sense(f,kind):
    # Tendril and proboscis fit the pivot in the original moving part.
    lure=kind=='lure'
    mouth=kind=='proboscis'
    if lure:
        track=[(.0,-.118,.012,.039),(.0,.0,-.023,.064),(.089,.146,-.046,.048),
             (.227,.292,-.102,.029),(.321,.372,-.138,.021),(.406,.513,-.124,.014),
             (.429,.573,-.072,.014),(.443,.614,.017,.016),(.419,.618,.101,.024)]
    elif mouth:
        track=[(.0,-.127,.003,.073),(.0,-.067,.031,.113),(.0,.027,.069,.129),
            (.0,.123,.082,.116),(-.009,.207,.128,.092),(-.014,.333,.173,.073),
            (.0,.467,.191,.059),(.014,.601,.226,.047),(.027,.693,.24,.039),
            (.014,.781,.214,.037),(.003,.839,.187,.041),(.004,.889,.16,.053)]
    else:
        track=[(.0,-.139,.036,.063),(.0,-.037,.0,.084),(.033,.092,-.043,.097),
            (.073,.217,-.086,.079),(.092,.357,-.119,.071),(.103,.467,-.136,.053),
            (.093,.592,-.149,.042),(.086,.714,-.207,.039),
            (.069,.821,-.283,.031),(.043,.86,-.352,.02),(.038,.871,-.461,.008)]
    track=np.array(track)
    frames=[]
    positions=f.lod(61,24,11)
    for j in range(positions+1):
        t=j/positions
        d=unit(spline(track,t+.0001)[:3]-spline(track,t-.0001)[:3])
        x=unit(np.cross(RIGHT,d))
        y=unit(np.cross(d,x))
        p=spline(track,t)
        frames.append((p[:3],p[3],x,y))
    def stem(t,u):
        p,r,across,above=frames[round(t*positions)]
        x,y=sin(tau*u),cos(tau*u)
        ripple=.5+.5*cos(117.41*t+1.31*x+.813*y)
        dent=bell((abs(x)-.611)*8.17)
        wrinkle=grain(6.819*t,2.312*y)
        volume=1.-.104*ripple**4-.163*dent+.047*wrinkle
        n=across*x+above*y
        pos=p+r*volume*(across*power(x,.762)+above*power(y,.816))
        base=lerp(HIDE,TIP,.71*smooth(.14,.894,t))
        base=lerp(base,RUSSET,.419*bell((t-.923)*7.18))
        tint=base*(.932+.117*wrinkle+.107*ripple-.136*dent)
        return pos,n,tint,head(0),.067
    f.grid(positions,f.lod(19,10,6),stem)
    if lure:
        p=vec(.419,.614,.127)
        def lantern(t,u):
            a=tau*u
            x,y=sin(a),cos(a)
            ridges=.5+.5*cos(8.*a+.77*t)
            radius=.011+.064*max(.0,sin(pi*t**.818))**.737
            v=p+vec(x*radius*(1.-.154*ridges),y*radius,.183*t-.074)
            n=vec(x,y,t-.5)
            color=lerp(UMBER,OPAL,smooth(.089,.619,t))
            color=lerp(color,CHALK,.846*smooth(.537,.894,t))
            return v,n,color*(.859+.103*x+.114*ridges),head(0),-.927*smooth(.041,.716,t)
        closed(f,((19,24),(11,12),(6,7)),lantern)
        for j in range(7):
            a=tau*j/7.
            n=vec(sin(a),cos(a),.0)
            path=[(*(p+NOSE*-.061),.017),(*(p+n*.053-NOSE*.033),.021),
                  (*(p+n*.069+NOSE*.017),.011),(*(p+n*.067+NOSE*.063),.004),
                  (*(p+n*.044+NOSE*.112),.001)]
            line(f,path,JET,TENDON,axis=RIGHT,dims=((11,7),(6,5),(4,4)))
    elif mouth:
        p=track[-1,:3]
        d=unit(track[-1,:3]-track[-2,:3])
        across=unit(np.cross(RIGHT,d))
        def pore(t,u):
            a=u*tau
            x,y=sin(a),cos(a)
            n=x*RIGHT+y*across
            r=.061*(1.-.961*smooth(.498,.981,t))
            v=p+n*r+d*(-.04+.078*sin(pi*t*.794))
            color=lerp(WINE,FLESH,smooth(.051,.571,t))
            color=lerp(color,PITH,smooth(.519,.856,t))
            return v,n+d*.536,color*(.849+.131*sin(6.*a)),head(0),.143
        closed(f,((14,24),(8,11),(5,7)),pore)
        for side in [-1,1]:
            line(f,[(.014*side,.739,.241,.016),(.033*side,.807,.224,.022),
                    (.046*side,.864,.196,.02),(.056*side,.911,.163,.014),
                    (.049*side,.945,.136,.003)],UMBER,TENDON,axis=RIGHT,
                    dims=((19,11),(8,7),(4,4)))
    else:
        for j in range(f.lod(14,8,5)):
            t=.146+.699*(j+.5)/f.lod(14,8,5)
            p,r,x,y=frames[round(t*positions)]
            a=j*2.382
            n=x*cos(a)+y*sin(a)
            q=p+r*n
            w=.024-.017*t
            path=[(*(q-.029*n),w),(*q,w*1.131),(*(q+n*.029),w*.811)]
            line(f,path,WINE,SILK,axis=UP,dims=((6,10),(4,6),(3,4)),shine=.189,edge=.418)


def jaws(f,beaked=False):
    # Additional mouths open around the same local X hinge as the old
    # pair. The upper bill tips over the lower mandible and both panels
    # of the commissure are anchored to the moving part of the jaw.
    def arc(t,lower):
        if beaked:
            k=[[-.12,.12,.01,.087],[-.071,.198,.028,.134],[.069,.251,.047,.161],
               [.151,.246,.083,.147],[.262,.219,.101,.136],[.364,.162,.117,.119],
               [.47,.134,.088,.119],[.54,.091,.021,.087],[.591,.051,-.057,.044],
               [.619,.009,-.117,.014]]
            if lower:k=[[-.124,.093,-.036,.063],[.0,.162,-.037,.091],[.094,.205,-.056,.089],
                [.189,.211,-.068,.076],[.261,.186,-.066,.068],[.389,.152,-.071,.061],
                [.489,.112,-.063,.051],[.53,.071,-.041,.041],[.558,.017,-.021,.013]]
        else:
            k=[[-.183,.106,.041,.061],[-.072,.209,.05,.093],[.061,.271,.067,.113],
               [.154,.266,.071,.127],[.279,.221,.082,.121],[.351,.203,.093,.112],
               [.414,.179,.081,.097],[.461,.121,.069,.079],[.48,.026,.058,.056]]
            if lower:k=[[-.144,.117,-.038,.071],[-.046,.194,-.063,.107],[.066,.233,-.074,.114],
                [.151,.241,-.084,.107],[.237,.214,-.092,.091],[.317,.197,-.093,.089],
                [.391,.164,-.083,.071],[.429,.113,-.071,.057],[.447,.023,-.061,.049]]
        return spline(np.array(k),t)
    for bone in [0,1]:
        q=-1. if bone==1 else 1.
        def sheath(t,u):
            a=tau*u
            x,y=sin(a),cos(a)
            length,w,h,r=arc(t,bone)
            groove=bell((abs(x)-.581)*10.74)
            ridge=bell(x*7.2)
            stain=grain(3.173*x,6.278*t)
            rn=.947-.057*groove+.153*ridge+.046*stain
            p=vec(w*power(x,.743)*rn,length+.012*y*y,h+r*power(y,.731)*rn)
            c=lerp(JET,WAX,.391+.312*t+.113*stain) if beaked else lerp(NECK,HIDE,.533+.17*stain)
            if beaked:
                c=lerp(c,TINE,.684*smooth(.647,.948,t))
                c=lerp(c,IVORY,.392*smooth(.81,.981,t))
            else:
                c=lerp(c,UMBER,.39*groove+.527*smooth(.513,.968,t))
                c=lerp(c,INNER,.766*smooth(.07,.517,-q*y))
            c=lerp(c,MUCOSA,.843*smooth(-.416,-.889,q*y))
            return p,vec(x,.0,y),c*(.914+.113*stain+.083*ridge-.176*groove),head(bone),.129 if beaked else .064
        closed(f,((38,28),(17,14),(9,8)),sheath)
        for s in [-1.,1.]:
            path=[]
            for k in range(10):
                t=.184+.647*k/9.
                length,w,h,r=arc(t,bone)
                p=vec(s*w*.789,length,h-.819*r*q)
                path.append((*p,.033,.023))
            line(f,path,INNER,TINE if beaked else MUCOSA,bone=bone,axis=RIGHT,
                 dims=((26,11),(12,7),(6,4)),shine=.156,edge=.481)
            if beaked:continue
            count=f.lod(9,7,4)
            for j in range(count):
                t=.373+.558*(j+.551*bone)/count
                length,w,h,r=arc(t,bone)
                root=vec(s*w*(.677 if bone else .841),length,h-.703*r*q)
                # Stagger the teeth in the upper and lower sockets. At
                # occlusion the shorter dentary teeth rest inside the arcade.
                long=bell((t-(.798 if bone else .719))*20.1)
                height=(.063+.023*long) if bone else (.078+.044*long)
                d=vec(-.013*s,-.017,-q*height)
                size=(.012+.004*long) if bone else (.014+.009*long)
                path=[(*root,size),(*(root+.273*d),size),(*(root+.621*d),size*.741),
                      (*(root+.896*d),size*.314),(*(root+d),.001)]
                line(f,path,IVORY*.743,CHALK,bone,axis=UP,dims=((10,9),(5,5),(3,4)),shine=.157,edge=.369)
    for side in [-1.,1.]:
        def seam(t,u):
            x,y=sin(tau*u),cos(tau*u)
            p=vec(side*(.197+.046*x-.016*t),.059+.113*y,-.088+.164*t)
            c=lerp(WINE,MUCOSA,.541+.311*cos(23.71*x+2.1*t))
            return p,vec(side*x,y,.0),c,(1.,0.,t),.044
        closed(f,((9,13),(6,8),(3,5)),seam)


LIBRARY={
   'armor':lambda f:guards(f,'armor'),'plates':lambda f:guards(f,'plates'),
   'scales':lambda f:guards(f,'scales'),'barbs':brambles,'gems':geodes,
   'fang':fang,'talon':lambda f:fang(f,True),'gills':operculum,
   'fins':lambda f:fan(f,'fins'),'sails':lambda f:fan(f,'sails'),
   'flippers':lambda f:fan(f,'flippers'),'web':lambda f:fan(f,'web'),
   'bladder':sac,'tendril':lambda f:sense(f,'tendril'),
   'proboscis':lambda f:sense(f,'proboscis'),'lure':lambda f:sense(f,'lure'),
   'maw':jaws,'beaklet':lambda f:jaws(f,True)}


def run():
    if not bpy.app.background:raise RuntimeError('Background Blender instance required')
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    sc=bpy.context.scene
    sc.name='Armory • secondary organs'
    OUT.mkdir(parents=True,exist_ok=True)
    material=pigment_material('Scales, vessel, and horn',.643)
    for level,tag in enumerate(('Sculpt','Field','Long shot')):
        group=bpy.data.collections.new(tag)
        sc.collection.children.link(group)
        for i,(label,fun) in enumerate(LIBRARY.items()):
            skin=Skin('regalia_'+label,level)
            fun(skin)
            skin.materialize(group,(i%6*1.281,i//6*1.613,.0),material)
        if level:
            group.hide_render=True
            group.hide_viewport=True
    bpy.data.texts.new('Export Armory.py').write("""import bpy,runpy
from pathlib import Path
root=Path(bpy.data.filepath).resolve().parent.parent
export=runpy.run_path(str(root/'Blender'/'export_assets.py'))['export_component']
for ob in bpy.context.scene.objects:
    if ob.get('export_key','').startswith('regalia_'):
        export(ob,root/'Godot'/'art'/'fauna')
""")
    for screen in bpy.data.screens:
        for area in screen.areas:
            for space in area.spaces:
                if space.type=='VIEW_3D':
                    space.region_3d.view_distance=5.398
                    space.region_3d.view_location=(2.983,1.46,.177)
                    space.shading.color_type='VERTEX'
                elif space.type=='FILE_BROWSER' and space.params:
                    n=space.params.bl_rna.properties['directory'].length_max
                    space.params.directory=b' '*(n-1)
                    space.params.directory=b'//'
    bpy.ops.wm.save_as_mainfile(filepath=str(Path(__file__).with_name('Armory.blend')),compress=True)

if __name__=='__main__':run()
