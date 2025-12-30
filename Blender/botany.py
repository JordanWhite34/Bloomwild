"""Starfall field botany — trunks, boughs and individual laminae.
All local coordinates use Y up. In Godot, UV2.x is the coordinate across
a surface. Folded blades encode their width around 2.5 + 2 * chart
for the vascular atlas in leaf_atlas.py. UV2.y holds the longitudinal coordinate and a band:
 2 leaf  4 bark  6 petal  8 spore cap  10 gill  12 cuticle  14 feather
 32 shelf fungus  34 cone  36 floating pad  38 veil  40 fungal stipe.
The phase and flex are continuous through a branch fork.
"""
from math import pi,tau,sin,cos,sqrt,exp,atan2,acos
from mathutils import Vector,Euler,Quaternion
from random import Random
from functools import lru_cache
import numpy as np

up=Vector((0,1,0))
right=Vector((1,0,0))
front=Vector((0,0,1))
zero=Vector()
gold=2.399963
def vert(v):return v if isinstance(v,Vector) else Vector(v)
def flat(a):return Vector((cos(a),0,sin(a)))
def dirs(a,e):return flat(a)*cos(e)+up*sin(e)
def mix(a,b,k):return a+(b-a)*max(0,min(1,k))
def sat(x):return max(0,min(1,x))
@lru_cache(None)
def pigment(code):
    return Vector([i/255 for i in bytes.fromhex(code.strip('#'))])
def colour(c):return pigment(c) if type(c)==str else c
def ease(x):return x*x*(3-2*x)

def rachis(path,base,tip):
    """Weights used by Field.cane, sampled at the branch nodes."""
    distance=[0.]
    for p,q in zip(path,path[1:]):
        distance.append(distance[-1]+(q-p).length)
    return [mix(base,tip,d/distance[-1]) for d in distance]


class Field:
    def __init__(self,key,low=False):
        self.v=[]
        self.tri=[]
        self.r=Random(339+sum((i+23)*ord(c) for i,c in enumerate(key)))
        self.f=Random(2434+sum((i+19)*ord(c) for i,c in enumerate(key)))
        self.low=low
        self.vista=False
        self.skyward=False
        self.kind=key
        self.woody=key in TREE or key in ('wetwood','rustcrown','smoketree')
        self.growing=self.woody or key in ('fan','ribbon','bottle','arch','berry','sunfruit','mooncap') or (key.startswith('flora_') and key not in ('flora_rock','flora_scatter'))
        # Isolate small changes to each lamina from the tree's scaffold.
        self.detail=Random(4841+sum((i+7)*ord(c) for i,c in enumerate(key)))
    def pt(self,p,c,wind=.0,u=0,v=0,shine=0):
        self.v.append((*p,*colour(c),0,0,0,shine,wind,u,v))
        return len(self.v)-1
    def strip(self,b,n,wrap=False,flip=False):
        for j in range(n if wrap else n-1):
            k=(j+1)%n
            if flip:self.tri.extend((b+j,b+n+j,b+k,b+k,b+n+j,b+n+k))
            else:self.tri.extend((b+j,b+k,b+n+j,b+k,b+n+k,b+n+j))
    def data(self):
        rows=np.asarray(self.v,np.float32)
        if self.growing:
            # A common forest floor ties disparate biomes together. Pull the
            # chroma of new growth towards the mean value of the local light.
            c=rows[:,3:6]
            value=(c[:,0]*.27+c[:,1]*.61+c[:,2]*.12)[:,None]
            ratio=.087 if self.woody else .193 if self.kind not in ('berry','sunfruit') else .091
            c[:]=np.clip(c+(value-c)*ratio,.0,1.)
        return rows,np.asarray(self.tri,np.int32)
    def cane(self,path,radii,dark,light,n=6,w0=0,w1=0,bark=False,groove=.05,shine=.04,bend=0,axis=None,band=4):
        path=[vert(k) for k in path]
        dark,light=colour(dark),colour(light)
        rounded=bark and self.woody and n>=5 and len(path)>=4 and isinstance(radii,(list,tuple))
        if rounded and (not self.low or len(path)>=6 and max(radii)>.18):
            # Add a shoulder at each exposed bend, keeping all original
            # junctions and their radii so shoots remain attached.
            old_path,old_r=path,radii
            path,radii=[],[]
            for j,p in enumerate(old_path):
                if j:
                    a=old_path[max(0,j-2)]
                    b=old_path[j-1]
                    d=old_path[min(len(old_path)-1,j+1)]
                    incoming=(p-b).normalized()
                    # A single cubic midpoint preserves the junction while
                    # rounding a bend. Keep fine shoots out of this pass.
                    if incoming.dot((d-p).normalized())<(.981 if self.low else .998) or n>=10:
                        path.append((b+p)*.5+(b+p-a-d)*.0625)
                        radii.append((old_r[j-1]+old_r[j])*.5)
                path.append(p)
                radii.append(old_r[j])
        old=axis
        m=len(path)
        all_len=sum((path[j]-path[j-1]).length for j in range(1,m))
        if all_len<.000001:return
        sofar=0
        for j,p in enumerate(path):
            if j:sofar+=(p-path[j-1]).length
            t=sofar/all_len
            h=(path[min(m-1,j+1)]-path[max(0,j-1)]).normalized()
            if old is None or abs(h.dot(old))>.985:old=right if abs(h.x)<.93 else front
            across=(old-h.dot(old)*h).normalized()
            old=across
            out=h.cross(across)
            col=dark.lerp(light,t)
            r=radii[j] if isinstance(radii,(list,tuple)) else radii*(1-.886*t)
            if isinstance(r,(list,tuple)):rx,ry=r
            else:rx,ry=r,r
            b=len(self.v)
            for k in range(n+(1 if bark else 0)):
                angle=k*tau/n
                a=angle+bend*t
                q=.59*cos(angle*5.0+.317*j)+.44*cos(angle*3-.446*j)+.37*sin(angle*9.+j*.27)
                x=across*(rx*cos(a))+out*(ry*sin(a))
                c=col*(1+groove*q*.71+(.083*sin(13*angle+2*t)+.087*q if bark else .0))
                self.pt(p+x*(1+groove*q),c,mix(w0,w1,t),k/n,(band+.999*t if bark else 0),shine)
            if j:self.strip(b-n-int(bark),n+int(bark),not bark)

    def chart(self,kind,width,length,band):
        if band==6:
            if kind in ('flora_sunwheel','flora_aster','flora_daisy','flora_coalblossom'):return 9
            if kind in ('flora_iris','flora_moonbell','flora_prairie','flora_cradle','flora_sedge'):return 10
            if kind in ('flora_lotus','flora_anemone','flora_pepper'):return 11
            return 8
        if kind in ('flora_fern','arch'):return 5 if length<.108 else 13
        if kind in ('fan','rustcrown','flora_reeds','flora_sedge','flora_prairie'):return 6
        if kind in ('flora_lint','flora_wrack','smoketree'):return 7
        if kind in ('rosewood','amber','flora_sunwheel'):return 2
        if kind in ('pearl','wetwood','flora_iris'):return 1
        if kind in ('honey','flora_aster'):return 0
        if kind in ('starTree','ribbon','bottle','flare','flora_moonbell'):return 3
        if width>length*.23:return 4
        return 6 if width<length*.095 else 14

    def lamina(self,p,axis,side,length,width,base,tip,fall,n,crease,w0,w1,band,shine,skew,wave,point,chart):
        """Curved lamina with unequal shoulders, a tip and a raised midrib.

        Each compact blade has two pairs of margins. Four triangles cover
        the thinnest pinnae. A six-triangle fan adds a ridge on the larger
        leaves and petals. Longer blades share points at both tips.
        """
        noise=self.detail.uniform
        petal=band==6
        spray=chart>=16
        thin=n==1 or (n<=2 and self.kind in ('flora_fern','flora_coral','flora_sedge','flora_prairie'))
        length*=noise(.955,1.054)
        width*=noise(.924,1.074)
        arc=noise(.027,.093)*length
        if petal:arc*=.572
        hook=noise(-.209,.209)*width
        curl=noise(-.571,.699)+wave*.276
        if spray:curl*=1.23
        shoulder=noise(-.061,.063)
        bias=noise(-.105,.138)
        taper=(point-.72)*.219+noise(-.08,.081)
        profile=2.5+chart*2.
        tip=tip*Vector((1.+bias*.437,1.+bias*.219,1.-bias*.113))

        def sample(t,x):
            # Follow the bent petiole. On a folded blade the two margins
            # turn about the local tangent instead of a vertical axis.
            belly=sin(pi*t)
            q=t*t
            pivot=p+axis*(length*t)+up*(fall*q+arc*belly)
            pivot+=side*(skew*q+hook*belly+width*.193*wave*sin(5.1*t)*belly)
            tangent=(axis*length+up*(2.*fall*t+pi*arc*cos(pi*t))).normalized()
            across=(side-tangent*side.dot(tangent)).normalized()
            face=across.cross(tangent)
            roll=curl*(t-.33)+wave*.145*sin(5.41*t)
            # Store the actual transverse displacement. Curve the outline
            # inside the resulting polygon without adding a ring per tooth.
            cover=0.
            if 0.<t<1.:
                if spray or n<=2:cover=1.058
                elif petal:cover=1.257*belly**.347
                else:cover=1.312*belly**.513
            radius=width*cover*(.935+.139*t+taper*belly)
            radial=x*(1.+x*bias)
            ridge=crease*(1.-abs(x))
            if x:
                ridge+=(.064+wave*.141)*sin(7.51*t+.783*x)
                if petal:ridge+=.138*t*t
            at=pivot+across*(radius*(radial*cos(roll)-ridge*sin(roll)))
            at+=face*(radius*(radial*sin(roll)+ridge*cos(roll)))
            edge=.913+.022*x+.047*sin(5.731*t)
            tone=edge if x else 1.091 if 0.<t<1. else 1.
            color=base.lerp(tip,t**.79)*tone
            return self.pt(at,color,mix(w0,w1,t),profile+.5*x*cover,band+.999*t,shine)

        if spray and self.low and n==1 and (self.woody or self.skyward):
            # The reduced crowns of deciduous trees still need a complete
            # twig. A four-point diamond sheared off the first and last
            # pairs of leaves and exposed their supporting branches.
            b=len(self.v)
            for j in range(2):
                ctr=p if not j else p+axis*length+up*fall+side*skew
                tangent=(axis*length+up*(fall*.5+fall*j)).normalized()
                across=(side-tangent*side.dot(tangent)).normalized()
                normal=across.cross(tangent)
                twist=curl*(j-.43)
                reach=across*cos(twist)+normal*sin(twist)
                radius=width*(1.087-.167*j)
                for sign in (-1,1):
                    self.pt(ctr+reach*radius*sign,(tip if j else base)*(.994+.043*sign),
                            w1 if j else w0,profile+.5*sign,band+.999*j,shine)
            self.strip(b,2)
            return
        b=sample(.0,0)
        if self.low and n==1:
            # The broadest part of distant pinnae gets the most coverage.
            sample(.477,-1.343)
            sample(.478,1.343)
            sample(1.,0)
            self.tri.extend((b,b+2,b+1,b+1,b+2,b+3))
            return
        if n<=2:
            first=(.061 if spray and self.woody else .087 if spray else .154)+shoulder*.233
            last=(.943 if spray and self.woody else .913 if petal or chart==12 else .863)-shoulder*.314
            for t in (first,last):
                sample(t-.036*bias-.013,-1)
                sample(t+.071*bias+.014,1)
            sample(1.,0)
            if thin:
                self.tri.extend((b,b+2,b+1,b+1,b+2,b+3,b+2,b+4,b+3,b+3,b+4,b+5))
            else:
                mid=sample(.478+shoulder,0)
                order=(0,2,4,5,3,1,0)
                for left,right in zip(order,order[1:]):
                    self.tri.extend((mid,b+left,b+right))
            return
        # A rounded petal keeps one more ring close to its margin.
        steps=n+1 if petal or spray else n
        for i in range(1,steps):
            t=i/steps
            t=.5-.5*cos(pi*t)
            t+=sin(pi*t)*(shoulder*.37+(.018 if petal else 0.))
            shift=sin(pi*t)*bias*.183
            row=sample(t-shift,-1)
            sample(t,0)
            sample(t+shift,1)
            if i==1:self.tri.extend((b,row+1,row,b,row+2,row+1))
            else:self.strip(row-3,3)
        end=sample(1.,0)
        self.tri.extend((row,row+1,end,row+1,row+2,end))


    def blade(self,p,axis,length,width,c1,c2,roll=0,fall=.0,n=4,crease=.16,w0=.03,w1=.062,petal=2,shine=.32,skew=0,wave=.0,point=.72,facing=None,chart=None):
        """Use a curved blade nearby and an inexpensive distance profile."""
        p=vert(p)
        axis=vert(axis).normalized()
        c1,c2=colour(c1),colour(c2)
        side=axis.cross(up if abs(axis.y)<.99 else right).normalized()
        if facing is not None and abs(facing.dot(axis))<.993:
            side=axis.cross(facing).normalized()
        if roll:side=Quaternion(axis,roll)@side
        if self.growing and petal in (2,6):
            if chart is None:chart=self.chart(self.kind,width,length,petal)
            return self.lamina(p,axis,side,length,width,c1,c2,fall,n,crease,w0,w1,petal,shine,skew,wave,point,chart)
        normal=side.cross(axis)
        if n<3:
            mid=p+axis*length*.443+up*(fall*.196)+side*skew*.196
            tip=p+axis*length+up*fall+side*skew
            b=self.pt(p,c1,w0,.5,petal,shine)
            a=c1.lerp(c2,.57)
            self.pt(mid-side*width,a*.93,mix(w0,w1,.46),.0,petal+.461,shine)
            self.pt(mid+side*width,a,mix(w0,w1,.46),1.,petal+.461,shine)
            self.pt(tip,c2,w1,.5,petal+.999,shine)
            if n==1:self.tri.extend((b,b+2,b+1,b+1,b+2,b+3))
            else:
                self.pt(mid+normal*width*crease,a*1.135,mix(w0,w1,.46),.5,petal+.461,shine)
                self.tri.extend((b,b+4,b+1,b,b+2,b+4,b+1,b+4,b+3,b+3,b+4,b+2))
            return
        for k in range(n+1):
            t=k/n
            d=length*t
            radius=width*max(.007,sin(pi*t)**point)*(.926+.140*t)
            ctr=p+axis*d+up*(fall*t*t)+side*(skew*t*t+wave*.057*sin(6.48*t)*width)
            tilt=side+normal*(.26*wave*sin(4*t+.21))
            col=c1.lerp(c2,t**.863)
            dy=petal+t*.999
            wind=mix(w0,w1,t)
            b=self.pt(ctr-tilt*radius,col*.878,wind,0.,dy,shine)
            self.pt(ctr+normal*radius*crease,col*1.108,wind,.5,dy,shine)
            self.pt(ctr+tilt*radius,col*.958,wind,1.,dy,shine)
            if k:self.strip(b-3,3)
    def curved(self,path,wide,ca,cb,flex=.06,twist=0,petal=2,flute=.31,shine=.411,chart=None):
        path=[vert(k) for k in path]
        # Wetland foliage keeps the entire curved profile at close range.
        # For field views, thin the cross sections after transporting the
        # frame so a folded leaf retains its upturned tip and wind weights.
        stride=1
        rows=None
        if self.low and self.kind in ('flora_cradle','flora_broadleaf','flora_cascade'):
            rows={'flora_cradle':(0,1,3,5),'flora_broadleaf':(0,3,6,9,12),
                  'flora_cascade':(0,2,4,6)}[self.kind]
            stride=4 if self.kind=='flora_cascade' else 2
        count=4//stride+1
        norm=None
        for j,p in enumerate(path):
            t=j/(len(path)-1)
            axis=(path[min(len(path)-1,j+1)]-path[max(0,j-1)]).normalized()
            if norm is None:norm=axis.cross(up if abs(axis.y)<.99 else right).normalized()
            norm=(norm-norm.dot(axis)*axis).normalized()
            if rows and j not in rows:continue
            side=Quaternion(axis,twist*t)@norm
            h=side.cross(axis)
            c=mix(colour(ca),colour(cb),t)
            b=len(self.v)
            for k in range(0,5,stride):
                q=k*.5-1
                f=flute*(.71-.56*abs(q))
                if self.kind in ('flora_broadleaf','flora_curls','bottle','fan','ribbon'):
                    f+=.142*sin(6.81*t+twist*q)*q+.061*cos(13.18*t)*abs(q)
                else:f+=.112*sin(k*3+j*4.1)*q
                u=k*.25
                span=wide[j]
                if chart is not None:
                    span*=1.18
                    u=2.5+2*chart+q*.56*(.26+.74*sin(pi*t)**.629)
                self.pt(p+(side*q+h*f)*span,c*(1.-.121*abs(q)+.166*f),flex*t,u,petal+t*.999,shine)
            if j:self.strip(b-count,count)
    def awn(self,path,width,dark,tip,w0=.0,w1=.057,direction=front,band=0,shine=.183,taper=.92):
        """A twisted filament with a flattened cross section near the tip."""
        ca,cb=colour(dark),colour(tip)
        axis=direction
        for i,p in enumerate(path):
            t=i/(len(path)-1)
            scale=width*(1.-t*taper)
            tangent=(path[min(i+1,len(path)-1)]-path[max(i-1,0)]).normalized()
            if abs(tangent.dot(axis))>.979:axis=right if abs(tangent.x)<.921 else up
            axis=(axis-tangent*axis.dot(tangent)).normalized()
            side=Quaternion(tangent,t*1.211)@axis
            for sign in (-1,1):
                self.pt(p+side*(sign*scale),ca.lerp(cb,t),mix(w0,w1,t),.5+.5*sign,band+t*.999,shine)
            if i:self.strip(len(self.v)-4,2)
    def grain(self,base,tip,radius,ca,cb,w0,w1,shine=.231,band=12,sides=4):
        """A closed seed with a wide shoulder and intact poles. Same two
        attachment points as the ripe pod in the close-range model.
        """
        u=tip-base
        axis=u.normalized()
        side=axis.cross(front if abs(axis.z)<.96 else right).normalized()
        across=axis.cross(side)
        ca,cb=colour(ca),colour(cb)
        bottom=self.pt(base,ca,w0,.5,band,shine)
        upper=self.pt(tip,cb,w1,.5,band+.999,shine)
        for k in range(sides+1):
            t=k*tau/sides
            q=base+u*.587+(side*cos(t)+across*sin(t))*radius
            col=ca.lerp(cb,.467+.117*sin(t))
            index=self.pt(q,col,mix(w0,w1,.587),k/sides,band+.587,shine)
            if k:self.tri.extend((bottom,index,index-1,index-1,index,upper))

    def pod(self,p,r,ca,cb,n=8,m=6,shine=.31,wind=.021,axis=up,ribs=0,band=12,pear=.0,phase=.0):
        p=vert(p)
        if isinstance(r,(int,float)):r=(r,r,r)
        ca,cb=colour(ca),colour(cb)
        axis=vert(axis).normalized()
        ej=axis.cross(front if abs(axis.z)<.96 else right).normalized()
        other=axis.cross(ej)
        # A single point closes each pole. The old rings at the poles
        # spent two strips per fruit on almost coincident vertices.
        closed=self.growing and not self.low and band==12 and m>=3
        if closed:root=self.pt(p-axis*r[1],ca,wind,.5,band,shine)
        for i in range(1 if closed else 0,m if closed else m+1):
            y=-cos(pi*i/m)
            spread=max(.005,sin(pi*i/m))*(1-pear*y)
            b=len(self.v)
            for j in range(n+1):
                a=tau*j/n
                w=cos(ribs*a+phase+.33*y) if ribs else 0
                q=(ej*(cos(a)*r[0])+other*(sin(a)*r[2]))*spread*(1.+.064*w)
                c=ca.lerp(cb,sat(.54+.59*y+.071*w))
                self.pt(p+q+axis*(r[1]*y),c*(.985+.058*w),wind,j/n,band+.999*i/m,shine)
            if closed and i==1:
                for j in range(n):self.tri.extend((root,b+j+1,b+j))
            elif i:self.strip(b-n-1,n+1)
        if closed:
            tip=self.pt(p+axis*r[1],cb,wind,.5,band+.999,shine)
            for j in range(n):self.tri.extend((b+j,b+j+1,tip))
    def falling(self,p,d,l,w,ca,cb,steps,flex=.042,flowers=False,ang=.0):
        low=self.low
        path=[]
        n=3 if low else 7
        for j in range(n+1):
            t=j/n
            q=p+flat(ang+sin(t*4.131)*.31)*t*(d+.113*cos(t*7.819))-up*l*t
            path.append(q)
        self.cane(path,.0097*l,ca,cb,3 if low else 4,flex,flex+.043)
        for j in range(1,steps+1,2 if low else 1):
            t=j/steps
            s=min(n-1,int(t*n))
            point=path[s].lerp(path[s+1],t*n-s)
            k=w*(.658+.412*sin(pi*t))
            axis=dirs(j*gold+ang,-.357-.834*t)
            # Match the moving rachis. Preserve the existing wind weights
            # on nests and monuments.
            weight=flex+.043*t
            if flowers and j%3==1 and not low:
                self.pod(point+axis*.82*k,(.34*k,k,.32*k),cb,'ffdf86',7,6,-.288,
                         weight if self.growing else flex+.035,axis,3,12,.092)
            else:
                w0,w1=(weight,weight+.017) if self.growing else (flex,flex+.035)
                shaped=self.growing and self.kind!='mooncap'
                self.blade(point,axis,k*(1.426 if shaped else 1.14),k*(.49 if low else .347),ca,cb,
                           j*.71,-.177*k,1 if low else 2,.223,w0,w1,chart=(18+j%2 if j%3 else 3) if shaped else 27)


TREE={
    # Bark heartwood, sun side, leaf underside, canopy, new growth, catkins
    'honey':('2b2924','665b47','1a2e22','475636','7c8350','99714b'),
    'rosewood':('272421','614f44','28261c','584932','9e6b39','673929'),
    'amber':('302622','644e40','352221','763929','a56b37','8e602e'),
    'pearl':('252c2a','646650','182c27','405646','71826c','79997e'),
    'starTree':('2b2928','6c5947','1b3028','595933','a4854b','c8b980')
}

def roots(g,origin,radius,base,tip,n=10):
    r=g.f.uniform
    for i in range(n):
        a=gold*i+.854
        d=flat(a)
        side=d.cross(up)
        k=r(.85,1.26)*radius
        h=r(.694,1.881)*radius
        shape=[origin+v*d*k+y*h*up+side*k*z for v,y,z in [(0,1.077,0),(.271,.676,.037),(.477,.418,.018),(.782,.212,-.072),(1.036,.163,-.174),(1.318,.073,-.113),(1.69,.021,.075),(1.847,-.294,.127)]]
        if g.low:
            # Continue the bark around the flares and out along each
            # root even when the thinner lateral rootlets have receded.
            if g.kind in ('fan','ribbon'):
                # A curved last section continues the root down into the
                # slope and keeps the outer forks from ending in spikes.
                g.cane([shape[j] for j in (0,2,4,6,7)],[.049*k,.263*k,.197*k,.109*k,.016*k],
                       tip,base,4,bark=True,groove=.153)
            else:g.cane([shape[j] for j in (0,2,4,7)],[.046*k,.23*k,.176*k,.013*k],
                        tip,base,5,bark=True,groove=.141)
        else:
            g.cane(shape,[.041*k,.165*k,.233*k,.271*k,.184*k,.147*k,.088*k,.011*k],tip,base,7 if g.kind in TREE else 8,0,0,True,.147,.0,.338)
            if i%2:
                p=shape[3]
                q=p+flat(a-.68)*.541*k
                g.cane([p,q-up*.137,q+d*.462*k-up*.35,q+d*.793*k-up*.612],.143*k,base,tip,6,bark=True,groove=.164)

def fernlet(g,p,a,k,dark='233c23',light='879239',N=9,tip=True):
    path=[]
    for j in range(N+1):
        t=j/N
        path.append(p+flat(a+.127*sin(t*pi))*k*(.762*t+.23*t*t)+up*k*(1.34*t-.985*t*t))
    g.cane(path,.011*k,dark,light,3,0,.047,False,.01)
    for j in range(1,N+1):
        t=j/N
        h=k*(.047+.174*sin(pi*t**.753)**.72)
        for s in (-1,1):
            angle=a+s*(1.148-.81*t)
            axis=dirs(angle,.385-.63*t)
            c=colour(light).lerp(colour(dark),.528-.48*t)
            g.blade(path[j],axis,h*1.194,h*.316,dark,c,s*.372,-h*.13,1 if g.low or not tip else 2,.208,t*(.047 if g.growing else .042),t*.062,chart=24+(j+int(a))%2)
    g.blade(path[-1],dirs(a,-.287),.129*k,.029*k,dark,light,.15,-.087*k,2)

def shelf(g,p,a,radius,band=8.):
    """A bracket fungus grows out of a narrow attachment to the bole."""
    ribs=[(.024,.083,'673f2a'),(.384,.186,'824328'),(.671,.147,'a65329'),
          (.801,.116,'814224'),(.937,.068,'cc8142'),(1.,.025,'e0b871'),
          (.928,-.046,'b4875b'),(.478,-.102,'704334'),(.024,-.132,'4b3527')]
    n=9
    for j,(r,h,col) in enumerate(ribs):
        b=len(g.v)
        for i in range(n+1):
            u=i/n
            phase=(u-.5)*2.731
            edge=1.+.061*sin(11.173*phase+a)+.037*cos(7.321*phase-a)
            d=flat(a+phase)*r*edge*(.903+.147*cos(phase))
            lift=h+.134*r*sin(phase)+.031*sin(5.73*phase+a)
            color=colour(col)*(1.+.081*sin(8.35*phase+.771*j))
            g.pt(p+(d+up*lift)*radius,color,.004,u,band+.999*j/(len(ribs)-1),.17)
        if j:g.strip(b-n-1,n+1)


def bark_growth(g,path,radii,dark,bark):
    """Burls, broken branches and woody woodbine with curled side shoots."""
    r=g.detail.uniform
    for j in range(4):
        # A broken knot heals into the tree rather than ending in a pole.
        ij=3+j
        a=gold*j+r(-.373,.237)
        radius=radii[ij]
        axis=dirs(a,r(.147,.478))
        p=path[ij]+flat(a)*radius*.693
        q=p+axis*radius*.526
        u=q+axis*radius*.452
        w=radius*r(.172,.298)
        g.cane([p,q,u,u+up*.024],[w*1.63,w*1.13,w*.71,w*.01],dark,bark,8,.0,.0,True,.247)
        if j%2==1:
            root=u-flat(a)*.027
            g.cane([root,root+up*.058,root+up*.154+axis*.218],
                   [.046,.026,.004],dark,bark,4,.0,.018,True,.214)
    for j in range(2):
        off=j*2.948+r(-.422,.398)
        for v in range(3):
            leader=[]
            yaw=[]
            for i in range(18):
                t=i/17
                c=1.+t*(3.511+.817*j-.537*v)
                ix=int(c)
                origin=path[ix].lerp(path[ix+1],c-ix)
                w=mix(radii[ix],radii[ix+1],c-ix)
                a=off+1.693*t+.081*sin(16.7*t)+v*.179+t*.281*v
                leader.append(origin+flat(a)*w*(1.063+.043*sin(a*3.71)))
                yaw.append(a)
            g.cane(leader,.031 if v==0 else .021,dark,'4c4725',4,.0,.004,True,.093)
            for i in range(2,17):
                a=yaw[i]+(1.-(i%2)*2.)*1.176
                p=leader[i]
                axis=dirs(a,r(-.848,.562))
                k=r(.141,.333)*(1.-v*.143)
                green=colour('687836').lerp(colour('986c32'),r(.0,.47))
                g.blade(p,axis,k,k*.361,'1b3021',green,r(-.876,.645),-k*.371,
                        2,.237,.003,.017,2,.377,chart=2 if i%3==1 else 30+(i%2))


class DistantCrown(Field):
    """The branch structure of a living tree from across a river.

    The leaf charts remain complete. Thin wood and its tapering leafy
    terminal are drawn as one twig, preserving every attachment instead
    of collapsing the side of a trunk during general mesh simplification.
    """
    def __init__(self,kind):
        super().__init__(kind,True)
        self.vista=True
        self.rays=Random(3389+sum(ord(k)*1953 for k in kind)).uniform

    def cane(self,path,radii,dark,light,n=6,w0=0,w1=0,bark=False,groove=.05,shine=.04,bend=0,axis=None,band=4):
        radius=radii[0] if isinstance(radii,(list,tuple)) else radii
        if radius<=.035 and max(radii if isinstance(radii,(list,tuple)) else [radius])<.074:return
        if radius<=.099 and (max(radii) if isinstance(radii,(list,tuple)) else radius)<.132:
            # A little movement in the cross-section keeps the curved
            # support visible even from a grazing camera.
            direction=(path[-1]-path[0]).normalized().cross(up)
            direction=(direction+front*.343+up*.281).normalized()
            self.awn(path,radius*1.116,dark,light,w0,w1,direction)
            return
        sides=10 if self.kind=='bottle' else 6 if radius>.411 else 3
        super().cane(path,radii,dark,light,sides,w0,w1,bark,groove,shine,bend,axis)

    def falling(self,p,d,l,w,ca,cb,steps,flex=.042,flowers=False,ang=.0):
        # Drooping catkins stay in the crown when seen on a ridge.
        for j in range(2):
            h=l*(.917 if not j else .633)
            axis=dirs(ang+.318*j,-1.46+.148*j)
            self.blade(p,axis,h,max(.124,w*1.019),ca,cb,ang+j*1.46,-h*.139,1,
                       .163,flex,flex+.071,chart=18+j)

    def sprays(self,origin,tip,base,light,chart,weight,incident,spread=1.,fan=False):
        f=self.rays
        axis=tip-origin
        length=axis.length
        hue=colour(light)
        scale=spread*f(.807,1.139)
        self.blade(origin,axis,length+.376*scale,.306*scale,
                   base,hue,incident,-.069*scale,1,.136,weight,.097,chart=chart)
        for side in (-1,1):
            heading=incident+side*f(.487,1.316)
            h=scale*f(.646,.934)
            twig=origin.lerp(tip,.823 if side>0 else .676)
            slope=f(.207,.736) if fan else f(-.41,.646)
            direction=dirs(heading,slope)
            profile=chart//2*2+int(side>0)
            self.blade(twig,direction,h,h*(.271 if fan else .334),base,hue*f(.883,1.159),
                       f(-1.409,1.292),-.117*h,1,.173,mix(weight,.082,.776),.113,chart=profile)



def canopy(g,kind):
    ebony,bark,deep,leaf,sun,seed=map(colour,TREE[kind])
    low=g.low
    r=g.r.uniform
    f=g.f.uniform
    wide={'honey':1.14,'amber':.943,'rosewood':1.093,'pearl':1.038,'starTree':1.272}[kind]
    height={'honey':.944,'amber':1.103,'rosewood':.984,'pearl':1.046,'starTree':1.18}[kind]
    lean={'honey':-.616,'amber':.652,'rosewood':.786,'pearl':-.441,'starTree':.324}[kind]
    count=12 if kind=='starTree' else 9
    upturn=kind in ['pearl','amber']
    droop=kind in ['pearl','starTree','rosewood']
    crown=kind=='starTree'
    offset=r(.0,6.283)
    def shape(t):
        return Vector((lean*(sin(t*7.882-3.9)*.352+.116*t-.239),6.38*t*height,.19*sin(t*5.864+.11)-.198*t))
    trunk=[shape(t) for t in [-.09,0,.062,.154,.269,.368,.46,.515,.601,.697,.813,.898,1.022]]
    thick=[.794,.717,.587,.475,.409,.381,.358,.34,.296,.226,.189,.118,.032]
    g.cane(trunk,thick,ebony.lerp(bark,.181),bark,10 if low else 28,.0,.017,True,.127,4.13,.37)
    roots(g,zero,1.077,ebony,bark,7 if low else 12)
    if not low:
        # Secondary ridges sink back into the bole at their upper ends.
        for j in range(7):
            a=j*gold
            n=int(f(5.5,12.1))
            w=f(.124,.19)
            shape_r=[]
            radii=[]
            for i,p in enumerate(trunk[:n]):
                t=i/(n-1)
                hide=ease(sat((t-.704)/.296))
                angle=a+.364*i/12+sin(i*.77+j)*.066
                shape_r.append(p+flat(angle)*thick[i]*(.934-.244*hide))
                radii.append((.881+.427*sin(t*pi))*thick[i]*w*(1.-hide)+.001)
            g.cane(shape_r,radii,ebony.lerp(bark,.176),bark*f(.764,.951),6,.0,.011,True,.119,.13,-.24)
    if not low:
        bark_growth(g,trunk,thick,ebony,bark)
    # Paired forks rather than a single ball-shaped crown. Only the blades at
    # the ends of the shoots become coarser in the distance models.
    for j in range(count):
        a=gold*j+offset+r(-.41,.33)
        t=(j+.25)/count
        origin=shape(.278+.663*t)
        reach=wide*r(.819,1.263)*(2.617-1.871*t**2.47)
        branch_h=r(.741,1.24)*(1.522-.651*t)*height
        d=flat(a)
        side=d.cross(up)
        sway=r(-.489,.494)
        # A shoulder emerges steeply from the bole, eases under the
        # crown's weight and turns upward at its leader. Keep all the
        # old attachment ages and use the same points in both meshes.
        path=[]
        for point in range(7):
            u=point/6.
            fork=sin(pi*u)
            reach_x=u-.077*fork-.044*cos(pi*u)*(1.-u)
            rise=u+(.184+.137*cos(pi*u))*fork
            rise+=.044*fork*sin(1.34*point+j*1.473)
            bend=sway*(.591*u+.661*fork)+.052*reach*fork*sin(1.481*point-j*.873)
            path.append(origin+d*(reach*reach_x)+up*(branch_h*rise)+side*bend)
        k=(1.-.489*t)*r(.87,1.12)
        g.cane(path,[w*k for w in [.248,.217,.153,.113,.068,.038,.011]],ebony.lerp(bark,.133),bark,
               5 if low else 10,.026*t,.029,True,.12,.116,.437)
        for i in range(5):
            angle=a+(1 if i%2 else -1)*r(.6,1.476) if i<4 else a+r(-.37,.33)
            axis=flat(angle)
            end=path[i+2]
            limb=r(.628,1.287)*(1.-.142*t)*wide
            h=r(.263,1.38)*(.776 if not upturn else .953)
            lateral=d*.134*limb
            tip=end+axis*limb+up*h
            branch=[end,end+axis*.334*limb+lateral+up*.27*h,end+axis*.742*limb+up*.548*h+lateral*.684,tip]
            g.cane(branch,[.074,.048,.024,.006],ebony.lerp(bark,.292),bark,3 if low else 6,.019,.04,True,.103)
            if droop and (i==4 or i==2 and j%3==1) and (j%3 or crown):
                height_l=f(.681,2.157) if not crown else f(1.6,3.642)
                drape=deep.lerp(seed,.83) if crown else leaf.lerp(seed,.237)
                g.falling(tip,-.027,height_l,f(.111,.197),deep,drape,16,.041,crown,angle)
                if not low:
                    g.falling(branch[2],.178,height_l*.615,.116,deep,leaf,11,.035,False,angle+.816)
            # Young apical shoots bend away from one another and upward.
            for k in range(4):
                turn=angle+(1 if k%2 else -1)*r(.48,1.77) if k!=3 else angle
                origin2=branch[(k+1)//2+1]
                stem=dirs(turn,r(-.123,.784 if upturn else .58))
                dist=r(.485,.952)*(.84+.19*wide)
                rising=up*r(.068,.442)
                shoot=[origin2,origin2+stem*dist*.467+rising*.216,origin2+stem*dist+rising]
                if not g.vista:
                    if low and k%2==0:g.awn(shoot,.026,bark,leaf*.873,.034,.063,flat(turn+1.417))
                    else:g.cane(shoot,[.021,.012,.002],bark,leaf*.873,3,.034,.063)
                light=r(.207,.872)
                c=leaf.lerp(sun,sat(light*.873+.059*k))
                shade=deep.lerp(leaf,r(.051,.477))
                base=r(.274,.469)*(.984 if upturn else 1.082)
                for u in range(8):
                    ly=(u+.79)/8.
                    phase=turn+(1 if u%2==0 else -1)*(1.238-.967*ly+r(-.294,.442))
                    slope=r(-.379,.916)+.176*t
                    if kind=='pearl':slope-=.193*ly
                    elif kind=='amber':slope+=.174*ly
                    elif kind=='rosewood':slope+=.158*sin(i*1.703+turn)
                    length=base*r(.757,1.272)
                    roll=r(-1.275,1.164)
                    if low and u in (2,4,7):continue
                    # Anchor both blades to the actual shoot and share its
                    # wind phase at the attachment.
                    origin3=shoot[0].lerp(shoot[1],ly/.467) if ly<.467 else shoot[1].lerp(shoot[2],(ly-.467)/.533)
                    petiole=.034+.029*ly
                    # A lateral shoot contains 8–14 alternating, individually
                    # textured leaves. The largest blades at the crown's edge
                    # have their own tangent, crease, twist and wind response.
                    chart={'honey':16,'pearl':18,'rosewood':20,'amber':22,'starTree':26}[kind]
                    chart+=(i+j+u+3*k)%2
                    length*=1.109 if kind in ('pearl','starTree') else 1.044
                    fresh=c*f(.884,1.119)
                    if g.vista:
                        if u==0:
                            spread=.847 if kind=='amber' else .953 if crown else .938
                            g.sprays(origin2,shoot[-1],shade,c,chart,.034,turn,spread)
                        continue
                    size=length*(1.461 if low else 1.29)
                    size*=.943+.121*sin(phase*3.17+turn+.727*i)+.116*sin(j*1.37+k*2.47)
                    width=size*((.394 if kind=='pearl' else .358) if low else .253 if kind=='honey' else .242)
                    droop_k=.276 if kind!='pearl' else .612
                    droop_k*=1.071+.331*sin(phase+u*.874)
                    if (j*17+k*5+i*3+u)%9==6:fresh=fresh.lerp(seed,.27)
                    g.blade(origin3,dirs(phase,slope),size,width,shade,fresh,roll,-size*droop_k,1 if low else 2,.221,petiole,.081,2,.285,chart=chart)
                    if not low and (u+k)%4==1:
                        axis=dirs(turn+f(-1.831,1.22),f(-.631,.959))
                        twig=axis*size*f(.474,.846)
                        side=flat(turn+1.514)
                        elbow=origin3+twig*.551+side*size*.061
                        end=origin3+twig-up*size*.127
                        g.cane([origin3,elbow,end],[.0069,.0041,.0017],bark*.671,bark,3,petiole,.072)
                        for rank in range(3):
                            angle2=phase+(1.631*rank-.967)*f(.736,1.016)
                            axis=dirs(angle2,f(-.227,.611))
                            stem=elbow if rank==0 else end
                            k2=size*f(.197,.379)
                            weight=(petiole+.072)*.5 if rank==0 else .072
                            g.blade(stem,axis,k2,k2*f(.207,.413),shade,fresh,
                                    roll+rank*.882,-k2*.386,1 if rank<2 else 2,.223,
                                    weight,.085,2,.296,side.y*.05,.39)
            if not low and (i+j)%5==0:
                origin2=branch[2]
                for k in range(3):
                    d=dirs(k*gold+j,-.668)
                    base=origin2+d*.123
                    g.cane([origin2,base,base-up*.144],[.017,.011,.002],ebony,seed,4,.034,.047)
                    for l in range(3):
                        g.pod(base+flat(l*gold+k)*.031-up*l*.064,(.043,.066,.043),deep,seed,6,4,-.163 if crown else .237,.039+.004*l,d,3)
    if not low:
        for j in range(7):
            a=gold*j+2.44
            fernlet(g,flat(a)*.824+up*.034,a,f(.604,1.124),'243224','7a8943',6,False)
        # Bracket fungus on shaded lower bark.
        for j in range(5):
            a=offset+1.357+j*.196+f(-.114,.123)
            p=shape(.195+.023*j)+flat(a)*.351
            shelf(g,p,a,f(.313,.428)*(1.-.043*j))

PALMS=('ribbon','fan','bottle')
MONUMENTS=(*PALMS,'mooncap')


def palm_crest(g,kind,top,ca,cb,cc,tip,fruit):
    """Differentiate pendant pinnae, folded sanguine fans and the
    leathery rosette of a bottle tree on the same spiral phyllotaxis.
    """
    ribbon=kind=='ribbon'
    bottle=kind=='bottle'
    # Keep the same angle, rachis, colour and age at every tier.
    r=g.r.uniform
    f=Random(17811+sum(ord(a) for a in kind)).uniform
    n=28 if ribbon else 23
    for j in range(n):
        a=j*gold+r(-.089,.086)
        t=(j+.312)/n
        length=(1.427 if bottle else 2.618 if ribbon else 2.484)*r(.748,1.13)
        axis=flat(a)
        elevation=1.467-t*.984+r(-.079,.071)
        curve=.296+1.841*t+r(-.141,.137)
        roll=r(-.117,.237)
        path=[]
        width=[]
        for i in range(11):
            v=i/10
            p=top+axis*.061-up*t*.216
            lean=.107*sin(v*4.648)+roll*v
            p+=flat(a+lean)*length*(v*cos(elevation)+v*v*.437*sin(elevation))
            p+=up*length*(v*sin(elevation)-v*v*curve*.47)
            w=length*(.142 if ribbon else .179 if not bottle else .157)*(.548+.413*t)*sin(pi*v)**.663
            path.append(p)
            width.append(w+.017*(1.-v)+.001)
        c=mix(tip,fruit,r(.035,.271))*(.667+.471*(1-t))
        if t>.73:
            c=mix(c,colour('9e7046'),min(.724,(t-.73)*1.687))
        split=not bottle and (ribbon or j%6)
        chart=24+(j%2) if split else (15 if j%2 else 7)
        if g.low:
            if g.vista or split:
                # Low-poly folded strips retain each arched rib and a
                # crosscut silhouette. A receding midrib is still visible
                # when the viewer is almost level with the leaf.
                lateral=flat(a+pi*.5)
                for sample,i in enumerate([0,3,6,8,10] if g.vista else [0,1,3,5,7,9,10]):
                    v=i*.1
                    col=mix(cc,c,v**.725)
                    tangent=(path[min(10,i+1)]-path[max(0,i-1)]).normalized()
                    lateral=(lateral-tangent*lateral.dot(tangent)).normalized()
                    angle=(.076+roll*1.2)*v+(.141 if j%2 else -.297)
                    side=Quaternion(tangent,angle)@lateral
                    deep=side.cross(tangent)
                    size=width[i]*(1.843 if split else 1.197)+(.124 if split else .018)
                    if split and g.vista:size*=1.183
                    b=len(g.v)
                    for sign in [-1,0,1]:
                        q=path[i]+size*(side*sign+deep*(1-abs(sign))*.163)
                        g.pt(q,col*(1.-.136*abs(sign)),.089*v,2.5+2*chart+.537*sign,2+.999*v,.297)
                    if sample:g.strip(b-3,3)
            else:
                g.curved(path[::2],width[::2],cc,c,.089,.419,2,.27,chart=chart)
            if split:
                # Raised, outward leaning second rank, tipped into the sun.
                for i in ((4,7) if g.vista else (3,5,7,9)):
                    q=path[i]
                    d=path[i+1]-q
                    sign=1 if (i+j)%3==0 else -1
                    g.blade(q,d.normalized()*.513+flat(a+sign*1.041),width[i]*1.814,
                            .123,cc,c,sign*.716,-width[i]*.921,1,.16,.089*i*.1,.111,chart=7 if i%3 else 24+j%2)
                # Oldest terminal rank hangs clear of the smaller folded
                # shoots. Preserve this tip at the horizon and in shadow.
                j_axis=path[-1]-path[7]
                g.blade(path[7],j_axis,j_axis.length*1.318,width[7]*.47,
                        cc,c,.24,-.117,1,.221,.061,.093,chart=7)
            if j%6==0 and not g.vista:
                g.falling(path[3],.093,1.187 if ribbon else .681,.091,cc,fruit,7,.046,True,a)
            continue
        if not split:
            g.curved(path,width,cc,c,.089,.311+roll,2,.382,chart=chart)
            # Frayed split at the tip of older leaves.
            if j%3==0:
                for k in (-1,1):
                    d=path[-1]-path[7]
                    g.blade(path[7],d+flat(a+k*1.038)*.149,d.length*1.187,width[7]*.321,c,
                            mix(c,fruit,.526),k*.437,-.083,3,.194,.062,.095,chart=7)
        else:
            for i in range(2,11):
                v=i*.1
                delta=path[i]-path[i-1]
                for sign in (1,-1):
                    if t>.74 and i<8 and f(0.,1.)<.147:continue
                    share=f(.05,.211) if sign<0 else f(.386,.594)
                    origin=path[i-1]+delta*share
                    weight=.089*(i-1+share)*.1
                    length_leaf=max(.143,width[i-1]*f(1.34,1.723))
                    heading=a+roll*v+sign*(1.146-.384*v+f(-.094,.08))
                    tangent=delta.normalized()
                    if ribbon:
                        # Long, variably lax hanging tips and narrow gaps.
                        width_leaf=min(.099,length_leaf*f(.174,.231))
                        bend=f(.476,1.053)
                        azimuth=.397
                    else:
                        # The folded fan opens more broadly, with divided
                        # edges and the outer pinnae held above the midrib.
                        width_leaf=min(.137,length_leaf*f(.247,.331))
                        bend=f(.129,.498)
                        azimuth=.791
                    axis=flat(heading)+tangent*azimuth
                    new_leaf=mix(c,tip,f(.061,.249))*f(.891,1.115)
                    g.blade(origin,axis,length_leaf,width_leaf,cc,new_leaf,sign*f(.12,.651),
                            -length_leaf*bend,4,.276,weight,weight+.029,chart=7 if i%3 else 6)
                    if ribbon and i%2:
                        # Alternate axillary needles are smaller, lifted and
                        # distinctly separated from the drooping outer rank.
                        g.blade(origin,axis+up*.523,length_leaf*.702,width_leaf*.861,
                                cc,new_leaf,sign*.592,-length_leaf*.506,2,.154,weight,weight+.019,chart=7)
            g.blade(path[-2],delta,delta.length+.163,.054,cc,c,.09,-.072,3,.201,.08,.096,chart=7)
        g.cane(path,[.034-.031*i/10 for i in range(11)],cb,tip,5,.0,.089)
        if j%6==0:
            g.falling(path[3],.093,1.187 if ribbon else .681,.091,cc,fruit,11,.046,True,a)
    for j in range(3 if g.vista else 5 if g.low else 7):
        axis=dirs(j*gold,.794+.184*sin(2.791*j))
        p=top+axis*(.237-.019*j)
        g.pod(p,(.092,.286,.103),cc,fruit,4 if g.low else 10,2 if g.low else 7,
              -.081,.06,axis,5,12,.267)


def leaf_palm(g,kind):
    low=g.low
    f=g.f.uniform
    h=6.291 if kind=='ribbon' else 2.228 if kind=='bottle' else 3.899
    ca,cb,cc,tip,fruit=map(colour,{
        'bottle':['282320','695042','33291a','a48041','c4944d'],
        'ribbon':['302925','584939','26362c','798660','b78f57'],
        'fan':['212b26','524d38','1a2c25','788650','aca268']}[kind])
    g.woody=True
    if kind=='bottle':
        stem=[Vector((.067*sin(6*t),h*t,.091*sin(3.87*t))) for t in [-.17,.04,.193,.36,.54,.703,.793,.872,.953,1.]]
        widths=[.472,.671,.873,.904,.774,.533,.356,.248,.194,.126]
        g.cane(stem,widths,ca,cb,16 if low else 32,0,.004,True,.076,3.761,.021)
        for i in range(12):
            axis=flat(i*pi/6)
            points=[p+axis*w*(.994+.029*sin(13.781*i+j*.51)) for j,(p,w) in enumerate(zip(stem,widths))]
            if g.vista:
                if i%2==1:continue
                # Embed the sides of each flute in the low polygon bole.
                # A thin free-standing rib can separate in silhouette.
                for j,k in enumerate((1,2,4,6,9)):
                    b=len(g.v)
                    for m in (-1,0,1):
                        out=flat(i*pi/6+m*.259)
                        w=.818 if m else 1.111
                        g.pt(stem[k]+out*(widths[k]*w),mix(ca,cb,j*.25)*(.93 if m else 1.21),
                             .004*j*.25,.5+.5*m,4+.999*j*.25,.141)
                    if j:g.strip(b-3,3)
                continue
            # Strongly fluted water-storing bole with callused spine bases.
            indices=[0,2,4,6,9] if low else list(range(10))
            g.cane([points[k] for k in indices],[.088*widths[k]+.021 for k in indices],
                   ca*.848,cb*1.161,3 if low else 7,0,.004,True,.047)
            for k in ([4] if low else [2,3,5,6]):
                origin=points[k]+axis*.044
                aloft=origin+axis*.128+up*f(.011,.049)
                end=origin+axis*f(.149,.237)+up*f(.101,.191)
                g.cane([origin,aloft,end],[.051,.031,.002],'68392d','b79672',3 if low else 5)
                if not low:
                    g.pod(origin,(.057,.099,.046),ca,colour('875435'),6,4,.221,.002,axis,4,12,.173)
    else:
        stem=[Vector((-.327*sin(6*t),h*t,.261*sin(5.87*t))) for t in [-.11,.033,.132,.217,.341,.478,.641,.718,.794,.883,.947,1.]]
        widths=[.607,.463,.34,.277,.238,.224,.172,.151,.147,.17,.203,.138]
        g.cane(stem,widths,ca,cb,7 if low else 19,.0,.044,True,.089,3.+h*.219,.643)
        roots(g,zero,.675,ca,cb,7 if low else 8)
        if not low:
            for j in range(21):
                t=j/21
                angle=j*gold
                s=1+t*9
                k=int(s)
                p=stem[k].lerp(stem[k+1],s-k)
                w=mix(widths[k],widths[k+1],s-k)
                q=p+flat(angle)*w*.83
                # Fibrous triangular leaf scars clasped under the bark.
                g.blade(q,dirs(angle,-.352),w*.611,w*.592,cb,ca,.129,-.143,5,
                        .212,.044*t,.046*t,petal=4,shine=.067)
                if j%4==1:
                    fernlet(g,q,angle,f(.187,.32),'203524','7e7b44',6,False)
        # The oldest petioles form a skirt of unravelling fibres.
        for j in range(11 if not g.vista else 6):
            angle=j*gold+.137
            origin=stem[-1].lerp(stem[-3],.361+.174*cos(3.74*j))
            radial=flat(angle)*(.137+.063*sin(1.731*j))
            q=origin+radial
            tip_height=.237+.471*(.5+.5*sin(5.177*j))
            end=q+radial*1.171-up*tip_height
            g.awn([origin,q+up*.048,q.lerp(end,.511)+radial*.397,end],
                  .123,ca,colour('956943'),.037,.063,radial.cross(up).normalized(),4,.179)
            if not low:
                for k in (-1,1):
                    p=end.lerp(q,.691)
                    d=dirs(angle+.427*k,-1.258)
                    g.blade(p,d,tip_height*f(.864,1.374),f(.032,.063),ca,'865936',
                            .76*k,-.077,3,.241,.053,.096,chart=7)
    palm_crest(g,kind,stem[-1],ca,cb,cc,tip,fruit)


def cap(g,p,h,radius,stem,colours,giant=False,light=False):
    cx,cy,cz,edge=map(colour,colours)
    f=g.f.uniform
    low=g.low
    count=29 if g.vista else 43 if low and giant else 37 if low else 93 if giant else 21
    if giant:g.woody=True
    wild=g.kind=='flora_mushrooms'
    if wild:count=10 if low else 32
    angle=f(.0,tau) if wild else .91
    u,v=flat(angle),flat(angle+1.571 if wild else 2.48)
    phase=f(-2.,2.) if wild else .434
    sweep=f(-.246,.297) if wild else .149 if giant else .0
    path=[p+up*(h*t)+u*(h*.079*sin(t*6.773+phase))+v*(h*t*sweep) for t in (-.117,.0,.084,.216,.323,.453,.588,.72,.817,.933,1.)]
    r=stem
    thick=[r*scale for scale in (1.62,1.29,.95,.843,.734,.618,.573,.708,.829,1.13,1.511)]
    if wild:
        # A supple stipe with a thickened foot. The fibres beneath the
        # cap are pale in the shade and dry to ochre near the soil.
        knots=(0,2,5,8,10) if low else range(11)
        origins=[]
        widths=[]
        for i in knots:
            if i and not low:
                j=i-1
                ends=(max(0,j-1),min(10,i+1))
                here=(path[i]+path[j])*.5
                origins.append(here+(here*2.-path[ends[0]]-path[ends[1]])*.0625)
                widths.append((thick[i]+thick[j])*.5)
            origins.append(path[i])
            widths.append(thick[i]*(1.081 if low else 1.))
        g.cane(origins,widths,mix(cx,cy,.27),mix(cy,colour('dfc6a0'),.361),
               4 if low else 10,.0,.013,True,.091,.17,-.28,band=40)
    else:g.cane(path,thick,cx,cy,10 if low else 24 if giant else 9,.0,.013,True,.169,3.846 if giant else .17,-.28)
    mid=path[-1]
    if wild:
        # An incomplete ring of the ruptured veil adheres to the stipe.
        # Younger stems still have a nearly whole frill under the cap.
        old=sat(radius/h*4.08-.972)
        origin=path[7].lerp(path[8],.357)
        axis=(path[8]-path[7]).normalized()
        tangent=u.cross(axis).normalized()
        across=axis.cross(tangent)
        cap_wind=.0094
        turns=6 if low else 26
        for j in range(2 if low else 3):
            t=j if low else j*.5
            b=len(g.v)
            for i in range(turns+1):
                a=i*tau/turns
                torn=.35*sin(a*4.+phase)+.189*sin(a*9.47)+.148*cos(a*3.)
                gone=old*.66*sat(1.41*sin(a*3.-angle))
                rim=1.-gone
                length=stem*t*(.723+.461*torn)*rim
                x=origin+(tangent*sin(a)+across*cos(a))*(stem*.654+length)
                x+=axis*stem*t*(.184+.816*torn-.981*t)*rim
                tone=mix(cx,cy,.39+.537*t)*(1.+.27*torn)
                g.pt(x,tone,cap_wind,i/turns,38.+t*.999,.206)
            if j:g.strip(b-turns-1,turns+1)
    if giant:
        roots(g,p,.952,cx,cy,6 if low else 12)
        if not low:
            for i in range(18):
                a=i*gold
                pts=[q+flat(a+.073*t)*b*.964 for t,(q,b) in enumerate(zip(path,thick))]
                g.cane(pts,[.034+b*.076 for b in thick],cx*.847,cy,5,.0,.012,True,.081,.2,-.23)
    rise=radius*(f(.389,.911) if wild else .423 if giant else .583)
    def cap_point(a,t):
        # The edge is thicker on the windward lobe, with little folds
        # spanning the hymenium instead of a regular half sphere.
        lobe=.138*sin(5*a+.931)+.098*sin(a*11-1.624)+.036*sin(22*a+.273)
        ripple=.046*sin(t*13.54+sin(a*4.))+.032*cos(a*9)
        if wild:
            lobe=.087*sin(5*a+angle)+.039*cos(a*8.+phase)+.021*sin(a*14.-phase)
            ripple*=.71
        r=radius*(t**.851)*(.967+.052*sin(7*a)+.244*lobe*t+.078*sin(3*a+.177))
        y=rise*((1.-t*t)**.721+.411*lobe*t+.379*t**2.3*lobe+ripple*t)
        if giant:y+=radius*(.099*sin(t*4.)-.131*sin(t*pi*.991)**2+.033*sin(a*3.+t)*t)
        elif wild:
            r=radius*(t**.873)*(.977+.023*t*sin(7*a)+.287*lobe*t+.063*sin(3*a+angle))
            # Dry caps split along a few gills, with varying degrees of
            # upturn. Age follows the width of the cap and stipe.
            notch=max(.0,cos(a*3.+angle))**24
            rim=t**5
            r*=1.-(.041+.117*old)*rim*notch
            y+=radius*(.073*sin(a*2.+angle)*t*t+.111*old*rim+.086*old*rim*notch)
            if low:r*=1.059
        return mid+flat(a)*r+up*(y+radius*t*(.172*sin(a+.39)-.081*cos(a*2)))
    def inner(a,t):
        outside=cap_point(a,.983)
        d=outside-mid
        return mid+d*t-up*radius*((1.-t*t)*.216+.069+sin(pi*t)*.049)
    m=2 if wild and low else 8 if wild else 4 if g.vista else 6 if low and giant else 5 if low else 17 if giant else 6
    for j in range(m+1):
        t=max(.002,j/m)
        if low and wild and j==1:t=.639
        if wild and not low:t=.002+.998*sin(j*pi/(2.*m))
        b=len(g.v)
        for i in range(count+1):
            a=i*tau/count
            c=mix(cz,cx,.319*t+.273*sin(pi*t*1.571-.619))
            c=mix(c,edge,.431*t**14+.141*sin(t*27.3+.419*cos(a*5.)))
            c*=.932+.078*sin(a*3.+t*4.)+.067*sin(a*14+t*.77)
            if wild:
                c=mix(c,edge,.076+.138*old+.075*sin(7*a+phase+t*2.11))
                c*=1.-.179*sat((t-.67)*2.94)*sat(.84*cos(a*3.+angle))
            g.pt(cap_point(a,t),c,.013 if wild else .021,i/count,8+.999*t,.251)
        if j:g.strip(b-count-1,count+1)
    underside=(1.,.025) if wild and low else (1.,.94,.762,.447,.095) if wild else (1.,.94,.834,.574,.284,.025)
    if wild:
        # Split the rim's chart here. Mixing the cap and gill bands on
        # one triangle makes a visible ring of repeated UV coordinates.
        for i in range(count+1):
            q=cap_point(i*tau/count,1.)
            g.pt(q,mix(cz,edge,.511),.013,i/count,10.999,.191)
    for j,t in enumerate(underside):
        b=len(g.v)
        for i in range(count+1):
            a=i*tau/count
            q=inner(a,t)
            if j==0:q=cap_point(a,1.)-up*radius*.046
            col=mix(cy,edge,t**8)*(.871+.094*cos(a*14))
            if j==0:
                col=mix(cz,edge,.518)
            g.pt(q,col,.013 if wild else .021,i/count,10+.998*t,-.06 if light or giant else .196)
        g.strip(b-count-1,count+1)
    number=(25 if g.vista else 44 if low else 87) if giant else 9 if low else 29 if wild else 16
    ranks=(3 if g.vista else 4 if low else 6) if giant else 2 if low else 3
    for i in range(number):
        a=(i+.186*sin(2.31*i))*tau/number if giant or wild else i*tau/number
        begin=(.251 if i%2 else .434+.078*sin(1.812*i)) if giant else (.259 if i%2 else .416)
        for j in range(ranks):
            t=mix(begin,.967 if giant else .977,j/(ranks-1))
            x=inner(a,t)
            height=radius*(.008+.091*sin(t*pi)**.62)*(.911+.129*cos(i*2.037) if giant else 1.)
            b=len(g.v)
            for k in ((-1,0) if low else (-1,0,1)):
                q=x+flat(a+pi*.5)*(k*radius*.022*t)+up*(.037*radius if k else -height)
                c=mix(cx,edge,.284 if k else .886)*(.873+.116*t)
                if wild:
                    c=mix(cy,edge,.472 if k else .611)*(.65 if k else .938)
                    q=x+flat(a+pi*.5)*(k*radius*.03*t)+up*(.061*radius if k else -height*.657)
                    g.pt(q,c,.013,(i+.161*k)/number,10+t,.117)
                else:g.pt(q,c,.019,k*.5+.5,10+t,-.097 if giant and not k else .117)
            if j:g.strip(b-(2 if low else 3),2 if low else 3)
    # Veil fragments cling to the surface. Slender cords and plate fungi
    # mark the lower stem even where a mushroom is seen across an inlet.
    speckles=Random(67114).uniform if giant else f
    for i in range((12 if g.vista else 26 if low else 91) if giant else 8):
        a=i*gold
        t=speckles(.082,.94)
        q=cap_point(a,t)
        k=radius*speckles(.009,.057)*(.38+.633*(1-t))
        if low and wild:
            # Distribute a few veil flakes on each cap. Keep the full
            # random sequence so subsequent stems emerge at the same height.
            if i==1:
                axis=dirs(a,pi/2-1.281*t)
                g.grain(q-axis*k*.416,q+axis*k*.559,k*1.419,cz,edge,.013,.013,.202,8,3)
        else:g.pod(q,(k,k*.341,k*1.329),cz,edge,3 if low else 5,2 if low else 3,.202,.013 if wild else .019,
                   dirs(a,pi/2-1.281*t),2,8)
        if giant and not low and k>.071:
            for angle in (-.17,.192):
                phi=a+angle*.416
                point=cap_point(phi,t+.022)
                g.pod(point,(k*.514,k*.31,k*.411),cz,edge,4,2,.187,.019,dirs(phi,pi/2-1.338*t),2,8)
    if giant:
        for j in range(3):
            a=j*gold
            for i in range(5):
                theta=a+f(-.173,.154)
                point=inner(theta,f(.61,.86))
                length=f(.449,2.193)
                if i==0:g.falling(point,.078,length,.113,cx,'938555',9,.015,False,a)
                elif not low or (not g.vista and i==1):
                    thread=[point-flat(theta+.211)*.174*sin(pi*t)+up*(.057-length*t)
                            +v*sin(7.147*t)*.082 for t in (0,.19,.442,.692,.897,1.)]
                    if low:g.awn(thread,.026,cx,'af8b63',.014,.049,flat(theta))
                    else:g.cane(thread,.019,cx,'b08656',3,.014,.049)
        for j in range(3):
            a=j*gold
            for i in range(6):
                height=.219+j*.147+.039*i+.029*cos(i*1.451)
                k=min(8,int(10*height))
                origin=path[k].lerp(path[k+1],height*10-k)
                theta=a+.337*i
                q=origin+flat(theta)*thick[k]*.716
                radius=.782*(1.-.086*i)*(.834+.397*cos(1.471*i+.867*j))
                if low:
                    if i%2:continue
                    b=len(g.v)
                    g.pt(q,'5c3326',.004,.5,32.,.191)
                    for side in range(5):
                        angle=theta+(side-2)*.614
                        reach=radius*(1.048-.197*abs(side-2))
                        g.pt(q+flat(angle)*reach+up*(.043+.086*sin(1.62*side)),
                             'be8751',.004,side*.25,32.661,.18)
                        if side:g.tri.extend((b,b+side,b+side+1))
                else:
                    shelf(g,q,theta,radius,32.)
                    if i%3==0:fernlet(g,q+up*.058,theta,.491,'27341c','898047',6,False)


def sunfruit(g,night):
    """Paired fruiting shrubs. Sunfruit has seven ribs, thorny stipules and
    a dry calyx. The smaller berries mature as a cluster of purple drupelets.
    """
    f=g.f.uniform
    ca,cb,glow=map(colour,('301c2b','6d3b66','ba7aa5') if night else ('872313','df5c19','fcb43c'))
    for j in range(22):
        a=gold*j
        t=j/22
        k=f(.473,1.016)
        p=flat(a)*.056-up*.041
        axis=dirs(a,1.111-.559*t+f(-.219,.167))
        w=k*(.112+.091*t)
        leaf=colour('4c6328').lerp(colour('89853e'),f(.044,.801))
        chart=14 if j%3==0 else 26 if night else 20+j%2
        g.blade(p,axis,k,w,'1b2f20',leaf,f(-.517,.422),-k*.411,
                5,.276,.0,.046,2,.267,f(-.144,.116),1.236,chart=chart)
    origin=Vector((0,.042,0))
    stem=[origin-up*.167,origin+up*.27,origin+front*.059+up*.643,origin+up*.832]
    g.cane(stem,[.046,.037,.023,.011],'3e301d','657035',8,.0,.029,True,.157)
    for j in range(4):
        a=gold*j+.462
        t=j/3
        p=flat(a)*(.322-.061*t)+up*(.479+.397*t)
        h=f(.144,.192)
        axis=dirs(a,f(.892,1.244))
        start=stem[1].lerp(stem[2],t*.871)
        top=p-axis*h*.846
        middle=start.lerp(top,.631)+flat(a+1.416)*.093
        g.cane([start,middle,top,p],[.029,.017,.012,.009],
               '544425','8a7936',5,.017+.011*t,.034)
        for k in range(4):
            direction=dirs(a+k*gold,f(.327,1.197))
            k2=f(.162,.318)
            g.blade(middle,direction,k2,k2*.287,'213420','77813d',k*.377,
                    -k2*.389,3,.247,.027,.039,chart=4 if k%2 else 14)
        tangent=axis.cross(up).normalized()
        across=axis.cross(tangent)
        def radial(azimuth):return tangent*cos(azimuth)+across*sin(azimuth)
        if night:
            # A dark core keeps small interstices opaque in silhouette.
            g.pod(p,(h*.613,h*.914,h*.67),ca,cb,7,4,-.107,.034,axis,4)
            for i in range(26):
                q=1.9*(i+.5)/26-.95
                d=radial(i*gold)*sqrt(1.-q*q)
                drup=p+(d*.667+axis*q*.912)*h
                radius=h*f(.182,.279)
                skin=cb.lerp(glow,.287+.341*q+.093*sin(i))
                g.pod(drup,(radius,radius*1.14,radius),ca,skin,
                      6,4,-.069,.034,d+axis*q,2,12,.094)
                if i%4==0:
                    fiber=(d+axis*q)*radius
                    g.awn([drup+fiber,drup+fiber*1.418,drup+fiber*1.738-up*.013],
                          .0021,ca,'b9865d',.034,.034,axis)
            cap_point=p+axis*h
        else:
            n=31
            m=13
            for k in range(m+1):
                z=k/m
                b=len(g.v)
                for i in range(n+1):
                    q=tau*i/n
                    ridge=.116*cos(7*q+z*.723)+.027*cos(14*q+z*.195)
                    spread=sin(.014+(pi-.028)*z)*(.872+ridge-.091*cos(pi*z))
                    y=-cos(z*pi)*h*1.227
                    pt=p+axis*y+radial(q)*h*spread
                    c=mix(ca,cb,ease(sat(z*1.61+.084+ridge)))
                    c=mix(c,glow,ease(sat(z*1.541-.681+ridge)))
                    g.pt(pt,c*(.961+ridge*.637),.034,i/n,12+z*.999,-.139)
                if k:g.strip(b-n-1,n+1,False,True)
            cap_point=p+axis*h*1.197
        for k in range(7):
            d=radial(k*tau/7+j)-axis*f(.238,.677)
            g.blade(cap_point,d,.116,.028,'493719','a98035',.134,-.047,3,.344,.034,.038,chart=7)
        g.cane([cap_point,cap_point+axis*.042,cap_point+axis*.093+front*.026],
               [.027,.013,.004],'49321b','b88e4f',5,.034,.038)
        for k in range(5):
            dir2=radial(k*gold)
            g.awn([cap_point,cap_point+dir2*.014+axis*.046,
                   cap_point+dir2*.041+axis*.067],
                  .0037,'714d27','cd9851',.034,.037,axis)


FLOWER={
    # Inner throat, margin, petal count, height, radius
    'aster':('46242d','ad6a6b',10,.412,.062),
    'daisy':('ab8040','e3d7bf',13,.421,.066),
    'iris':('392f3a','897090',6,.543,.083),
    'buttercup':('9c5b26','d8a941',5,.332,.063),
    'sunwheel':('6d321c','c78e3c',15,.916,.123),
    'anemone':('57202b','a14645',6,.431,.079)
}

def wildflower(g,kind):
    """Each clonal spray has a loose, open flower and a younger one with
    steeper petals. A ripening side bud and a few sterile sepals catch the
    light even as petals are lost. The exposed centre follows the moths.
    """
    ca,cb,n,h,r=FLOWER[kind]
    ca,cb=map(colour,(ca,cb))
    f=g.f.uniform
    tall=kind=='sunwheel'
    iris=kind=='iris'
    ray=kind in ('aster','daisy','sunwheel')
    pollen='bb832b' if ray else 'd6a047'
    throat='57351d' if tall else '633027' if kind=='anemone' else '745432'
    shape={'aster':14,'sunwheel':2,'daisy':1,'buttercup':5,'iris':6,'anemone':0}[kind]
    phase={'aster':.374,'sunwheel':1.01,'daisy':-.682,'buttercup':-.221,'iris':2.741,'anemone':1.746}[kind]
    for i in range(2):
        t=f(.917,1.124) if not i else f(.634,.873)
        a=i*gold+phase+f(-.304,.286)
        p=flat(a)*f(.062,.149)
        lateral=flat(a+pi*.5)
        fall=flat(a)*.106+lateral*f(-.061,.069)
        bud=p+up*h*t+fall
        profile=(.0,.342,.696,.919,1.)
        root=p-up*.091
        stalk=[root.lerp(bud,u)+lateral*sin(pi*u)*h*.093+flat(a)*.041*sin(4.93*u)*(1.-u) for u in profile]
        thick=.014 if tall else .007
        if g.low:
            g.cane(stalk,[thick*x for x in (1.249,1.069,.854,.661,.837)],'1d311e','69703c',3,0,.038)
        else:g.cane(stalk,[thick*x for x in (1.,.816,.637,.38,.59)],'1d311e','69703c',4,0,.038)
        weights=rachis(stalk,0,.038)
        for j in range(6 if iris else 4):
            s=.16+j*(.046 if iris else .143)
            d=dirs(j*gold+a,f(.889,1.328) if iris else f(.347,.831))
            m=next(k for k in range(1,len(profile)) if s<=profile[k])
            ratio=(s-profile[m-1])/(profile[m]-profile[m-1])
            attach=stalk[m-1].lerp(stalk[m],ratio)
            weight=mix(weights[m-1],weights[m],ratio)
            length=h*t*f(.691,1.064) if iris else f(.231,.364)*(.94-j*.093)
            length*=.758 if iris else 1.036 if tall else .84
            width=length*(.061 if iris else .139 if ray else .196)
            tip='6d813a' if j%2 else '6b733e'
            if g.low:
                # A single folded basal leaf replaces the lateral pinnae.
                # Share the full stalk and its arc-length wind weights.
                g.blade(attach,d,length,width*(1.183 if iris or ray else 1.523),
                        '1d3b23',tip,j*.476,-length*(.187+.098*(j%2)),2 if iris else 1,
                        .349,weight,.051 if iris else .045,chart=shape)
                continue
            if iris:
                g.blade(attach,d,length,width,'1d3b23',tip,j*.74,
                        -length*(.182+.117*(j%2)),4,.379,weight,.051,chart=shape)
                continue
            # A real petiole and opposing lateral pinnae fan out from
            # the same point. The leaflets move with the central vein.
            chart=14 if j%2 and kind=='aster' else shape
            junction=attach+d*length*.194
            g.awn([attach,junction,junction+d*length*.09],.006 if tall else .0041,
                  '2e3b21','506035',weight,weight+.007,d.cross(up))
            if kind in ('anemone','buttercup'):
                for sign in (-1,1):
                    leader=d+sign*d.cross(up).normalized()*.93
                    g.blade(junction,leader,length*.552,width*.691,'26351c',tip,.719*sign,
                            -length*.157,2,.218,weight+.006,weight+.021,chart=14 if j%2 else shape)
            g.blade(junction,d,length*.845,width,'1d341d',tip,j*.476,
                    -length*(.171+.097*(j%2)),3,.311,weight+.006,.045,chart=chart)
        for j in range(3 if not iris else 2):
            axis=dirs(a+1.753*j+.46,.67+.211*j)
            length=h*t*(.327 if tall else .499 if iris else .512)
            g.blade(stalk[0].lerp(stalk[1],.583),axis,length,length*(.157 if not iris else .053),
                    '193120','56723c',j*.87,-length*.297,1 if g.low else 2,.306,weights[1]*.583,.037,chart=shape)
        if g.low and not i:
            tip=stalk[2]+dirs(a+1.73,.821)*(.238 if tall else .114)
            g.awn([stalk[2],tip],thick*.894,'47522d','67723c',weights[2],.036,lateral)
            g.grain(tip,tip+dirs(a+1.519,.797)*r*.596,r*.216,'485c31',ca,.036,.037,sides=3)
        elif not i:
            tip=stalk[2]+dirs(a+1.73,.821)*(.238 if tall else .114)
            elbow=stalk[2].lerp(tip,.296)+lateral*.016
            g.cane([stalk[2],elbow,tip],[thick*.631,thick*.431,thick*.291],
                   '47522d','67723c',3,weights[2],.036)
            d=dirs(a+1.519,.797)
            g.pod(tip+d*r*.171,(r*.168,r*.291,r*.153),'485c31',ca,5,3,.173,.036,d,3)
            for j in range(5):
                axis=d+flat(j*gold)*.713
                g.blade(tip,axis,r*.389,r*.069,'334524','9c8156',j,-.002,1,.281,.036,.037,chart=14)
        radius=r*t*f(.897,1.082)
        tilt=dirs(a,.586 if tall else .801+.23*i if iris else f(.817,1.396))
        lateral=tilt.cross(right if abs(tilt.x)<.9 else front).normalized()
        base=tilt.cross(lateral)
        def radial(angle):return lateral*cos(angle)+base*sin(angle)
        for j in range(6 if tall else 4):
            if g.low and j%2:continue
            axis=radial(j*tau/(6 if tall else 4))-.414*tilt
            g.blade(bud-tilt*radius*.061,axis,radius*.621,radius*.123,
                    '3d452b','7f8042',j*.357,-radius*.067,1,.118,.038,.043,chart=14)
        for j in range(n):
            b=tau*j/n+f(-.116,.145)
            lift=f(-.166,.294)+i*.281+j*.003
            if iris:lift+=1.136 if j%2 else -.619
            petal=radial(b)+tilt*lift
            width=radius*(3.646 if ray else 3.726)/n*f(.827,1.151)
            tip=cb*(.934+.077*sin(j*5.21)+f(-.047,.052))
            size=radius*f(.917,1.164)
            droop=-radius*(.143 if not iris else .327 if j%2==0 else .041)
            g.blade(bud,petal,size,width,ca,tip,f(-.296,.314),droop,
                    1 if g.low else 3 if tall or iris else 2,-.346,.038,.041,6,.298,.0,.331,.437,facing=tilt)
        # Inward-facing, younger ray florets break the regular outer rim.
        if ray and not g.low:
            for j in range(6 if tall else 5):
                d=radial(j*gold+.412)
                g.blade(bud+tilt*radius*.024,d+tilt*.397,radius*(.697+.086*sin(j*4.771)),
                        radius*(.173 if tall else .212),ca,cb*.849,.167,-radius*.167,2,-.233,
                        .038,.042,6,.211,chart=9,facing=tilt)
        disc=bud+tilt*radius*.151
        if g.low:
            g.grain(disc-tilt*radius*.181,disc+tilt*radius*.181,radius*.418,
                    throat,pollen,.039,.039,.23,sides=6)
        else:g.pod(disc,(radius*.339,radius*.181,radius*.339),throat,pollen,8,4,.23,.039,tilt,5,12)
        # The disc tip is the feeding target used by world/pollinators.gd.
        # A ring of shorter fertile and sterile scales avoids floating dots.
        points=26 if tall else 11 if ray else 8
        for j in range(points):
            if g.low and j%3!=0:
                # Keep the two flower heads on the same genetic scaffold.
                f(.0,1.)
                continue
            d=radial(j*gold)
            span=.299*sqrt((j+.5)/points)
            z=.179*sqrt(1.-(span/.347)**2)
            origin=disc+(d*span+tilt*z)*radius
            if ray:
                axis=d*.421+tilt*.917
                g.blade(origin,axis,radius*f(.089,.143),radius*.048,throat,pollen if j%4 else 'd9b263',
                        j,0,1,.31,.039,.04,6,.173,chart=8)
            else:
                axis=tilt+d*.426
                tip=origin+axis*radius*f(.093,.194)
                g.awn([origin,tip],radius*.029,throat,pollen,.039,.04,d)
                if not g.low:g.pod(tip,(radius*.024,radius*.041,radius*.023),throat,'e0af51',3,2,.187,.04,axis)
        if iris:
            for j in range(3):
                axis=tilt+radial(j*2.09)*.521
                g.blade(bud,axis,radius*.846,radius*.222,'594065','9f8fb1',
                        j*.194,-.017,1 if g.low else 4,-.41,.038,.041,6,chart=10,facing=tilt)
                g.blade(bud,tilt+radial(j*2.09)*.241,radius*.739,radius*.081,
                        'b38249','dbbb8f',j*.9,-.008,1 if g.low else 2,.13,.038,.041,6)


def bracken(g):
    """Unfurling shoots in the centre, spreading pinnae on older fronds."""
    f=g.f.uniform
    for j in range(12):
        age=j/11
        a=j*gold+f(-.184,.186)
        k=f(.814,1.162)
        p=flat(a)*.068-up*.064
        stem=[]
        n=11
        low=colour('182e1d').lerp(colour('342f1d'),age)
        high=colour('879052').lerp(colour('506135'),age)
        spent=age>.62 and j%3!=0
        if spent:high=colour('aa7738').lerp(colour('7d4e2c'),age)
        for i in range(n+1):
            t=i/n
            reach=(.326*t+.679*t*t)*(.635+.481*age)
            rise=1.178*t-(.626+.411*age)*t*t
            stem.append(p+(flat(a+.135*sin(pi*t))*reach+up*rise)*k)
        if g.low:
            g.awn(stem,.012*k,low,'867542',.0,.052,flat(a+.8))
        else:g.cane(stem,.011*k,low,'867542',3,0,.052,False,.024)
        for i in range(1,n+1):
            for sign in (-1,1):
                u=i-(.324 if sign<0 else .0)
                t=u/n
                bud=stem[i-1].lerp(stem[i],u-i+1)
                length=k*(.063+.212*sin(pi*t**.911)**.73)*f(.873,1.106)
                angle=a+sign*(1.234-.623*t+f(-.123,.109))
                slope=.389-(.344+.261*age)*t+f(-.127,.113)
                green=low.lerp(high,.457+.543*t)
                # Old fronds carry matched fertile pinnae, younger ones
                # are still joined near their tips.
                chart=(24 if sign==1 else 25) if i<9 and t>.061 else (13 if spent else 5)
                if g.low:
                    # Preserve the attachment and last pair of leaflets
                    # on each side of the arched, wintering frond.
                    if i%2==0 or i==1:continue
                    length*=1.102
                width=length*(.263 if chart>=24 else .179)*(1.538 if g.low else 1.)
                g.blade(bud,dirs(angle,slope),length,width,low,green,
                        sign*(.219+.521*t),-length*.224,1 if g.low else 2,.237,t*.052,t*.069,
                        2,.271,sign*length*.131,wave=.716,chart=chart)
        g.blade(stem[-1],(stem[-1]-stem[-2]).normalized(),.116*k,.023*k,low,high,.04,-.049*k,1 if g.low else 2,.214,.052,.069)
    # A young tip wraps inward around a tapering crozier.
    for j in range(3):
        a=j*gold+.424
        h=f(.439,.589)
        p=flat(a)*.071-up*.073
        start=p+up*h+flat(a)*.114
        radius=.119*h
        stem=[p,p+up*h*.431+flat(a)*.038,p+up*h*.743+flat(a)*.088]
        widths=[.011,.009,.008]
        for i in range(19):
            t=i/18
            r=radius*(1.-.812*t)
            stem.append(start+flat(a)*(radius-r*cos(7.473*t))+up*r*sin(7.473*t))
            widths.append(.008-.005*t+.003*sin(pi*t))
        if g.low:
            g.awn([stem[i] for i in (0,2,4,7,10,13,17,21)],.012,'333822','a7904b',0,.073,flat(a))
            continue
        g.cane(stem,widths,'333822','a7904b',4,0,.073,False,.071)
        # Incurved scales alternate on the back of the emerging crozier.
        for i in range(3,19):
            t=(i-3)/16
            d=flat(a)*(-cos(t*6.643))+up*sin(t*6.643)
            q=d+flat(a+pi*.5)*(.81 if i%2 else -.641)
            h2=.021+.047*(1.-t)**2
            w0=.045+.027*t
            g.blade(stem[i],q,h2,h2*.227,'595025','907e42',i*gold,
                    -h2*.187,1,.142,w0,w0+.004,chart=13)


def moonbell(g):
    """A nodding bell with a recurved stem and pendulous anthers."""
    ca,cb,cc=map(colour,('202620','3b4d42','8e9c91'))
    f=g.f.uniform
    for j in range(6):
        p=flat(j*gold)*.254
        h=f(.673,1.32)
        a=gold*j+.216
        d=flat(a)
        bend=p+up*h*.941+d*h*.316
        path=[p-up*.074,p+up*h*.354,p+up*h*.709+d*h*.171]
        sizes=[.016,.013,.009]
        for i in range(8):
            t=i/7
            angle=-1.043+2.427*t
            path.append(bend+(d*(sin(angle)+sin(1.043))+up*(cos(angle)-cos(1.043)))*.125)
            sizes.append(.008-.004*t)
        if g.low:
            # The hook of the bell keeps the flower facing downwind.
            g.awn([path[i] for i in (0,1,2,3,5,7,9,10)],.021,ca,cb,.0,.051,flat(a+.913))
        else:g.cane(path,sizes,ca,cb,5,.0,.051,False,.064)
        tip=path[-1]
        for k in range(5):
            axis=dirs(a+k*gold,-.772)
            g.blade(tip,axis,.111,.022,'39262c','76504a',k*.31,-.031,1 if g.low else 2,.29,.051,.056,chart=14)
        for k in range(2):
            q=path[1+k]
            flex=rachis(path,.0,.051)[1+k]
            g.blade(q,dirs(a+k*gold,.97),.237,.032,ca,cb,
                    .1,-.111,1 if g.low else 3,.31,flex,flex+.018,chart=1)
        for k in range(7):
            axis=dirs(k*tau/7+a,-1.116+f(-.051,.058))
            g.blade(tip,axis,f(.197,.276),.098 if g.low else .079,cb,cc,.096,-.059,
                    1 if g.low else 5,-.588,.051,.064,6,-.038,.011,.267)
        for k in range(3):
            side=flat(k*gold+a)*.054
            end=tip+side-up*f(.312,.381)
            if g.low:
                g.awn([tip,end],.012,cb,cc,.051,.06,flat(k*gold+a+.674))
                g.blade(end,-up,.041,.018,cc,'d4b972',k*.89,-.002,1,.14,.06,.061,12,-.242)
                continue
            g.cane([tip,end],.009,cb,cc,3,.051,.06)
            g.pod(end,(.013,.037,.013),cc,'d4b972',5,4,-.242,.06,up,2)
        for i in range(7):
            g.blade(p,dirs(i*gold+a,.419+i*.158),.411+.131*sin(i+j),.084 if g.low else .065,
                    ca,cb,.167,-.132,1 if g.low else 4,.369,.0,.053,chart=1 if i%2 else 4)


def lotus(g):
    """A notched floating pad, two whorls of petals and a seeded cup."""
    f=g.f.uniform
    for j in range(4):
        p=flat(j*gold)*.393+up*j*.009
        ksize=(.837,.682,1.097,.976)[j]
        a=j*gold+.71
        # Floating pads are slightly dished around the petiole. The
        # azimuth is stored around an inner ring to keep every radial
        # vein continuous right down to the curled margin of the slit.
        center=g.pt(p-up*.009,colour('1c3823'),.007,.5,36.,.364)
        n=18 if g.low else 44
        rings=((.104,.0,'25462c'),(.451,.009,'3f5632'),(.758,.014,'415633'),
               (.919,.013,'385037'),(1.,.026,'597342'))
        for i,(v,h,tint) in enumerate(rings):
            if g.low and i in (0,2,3):continue
            b=len(g.v)
            for k in range(n+1):
                u=k/n
                phase=a+.311+u*(tau-.622)
                r=ksize*v*(.267+.029*sin(3.*phase+j)+.015*cos(5.*phase)+.009*sin(11.*phase))
                if k in (0,n):r*=.804
                roll=.5+.5*cos(phase*11.+.927*j)
                wound=max(.0,cos(phase*7.+j))**35
                r*=1.-(.022+.019*j)*v**7*wound
                height=h+v*(.014*cos(5.*phase)+.009*sin(3.*phase+j)-.005*roll)
                height+=v**5*(.009*sin(12.*phase+j)+.006*wound)
                if k in (0,n):height+=.019*v
                shade=1.052+.049*cos(9.47*phase)-.084*roll
                dry=.091+.141*j*wound*v+.12*max(.0,sin(phase*2.71+j))
                tone=mix(colour(tint),colour('8a5734'),dry*v**4)
                g.pt(p+flat(phase)*r+up*height,tone*shade,.007+.003*v,u,36.+v*.999,.349)
            if i==(1 if g.low else 0):
                for k in range(n):g.tri.extend((center,b+k+1,b+k))
            else:g.strip(b-n-1,n+1)
        bud=p+up*.017
        for i in range(10):
            az=a+tau*(i%5)/5+(.627 if i>=5 else .0)
            axis=dirs(az,(.543 if i<5 else 1.004)+f(-.136,.161))
            tip=mix(colour('c4ac96'),colour('a37a7d'),.24+.217*cos(j+i*.983))
            g.blade(bud,axis,f(.113,.19)*ksize,.067*ksize,'73474c',tip,f(-.183,.244),
                    -.049,1 if g.low else 4,-.542,.007,.025,6,.416,0,.167,.622)
        if g.low:g.grain(bud+up*.014,bud+up*.108,.045,'844521','c6923b',.014,.014,.311,sides=6)
        else:g.pod(bud+up*.061,(.039,.047,.039),'844521','c6923b',9,4,.311,.014,up,6)
        for k in range(7):
            axis=dirs(a+k*gold,.889)
            point=bud+up*.077+axis*.029
            if g.low:
                if k%3==1:g.grain(point-axis*.011,point+axis*.011,.009,'59321a','90502b',.014,.014,sides=3)
            else:g.pod(point,(.007,.011,.007),'59321a','90502b',3,3,.227,.014,axis)
        for i in range(8):
            axis=dirs(a+i*tau/8,1.04+f(-.109,.126))
            g.blade(bud,axis,f(.081,.13),.012,'995324','dca457',.1,.013,1 if g.low else 2,.361,.009,.018,6,.414)
        if not g.low:
            # Curled sepals sit just above the leaf, on the outside of
            # the flower. A few young filaments project beyond the cup.
            for k in range(6):
                theta=a+gold*k
                g.blade(bud,dirs(theta,.271),.12*ksize,.028,'353c23','89643b',k*.527,
                        -.028,2,.319,.008,.015,2,.332,.0,.293,chart=1)
                d=dirs(theta+.71,1.131+.206*sin(theta))
                base=bud+up*.027+flat(theta+.71)*.021
                node=base+d*(.082+.016*cos(theta*1.617))
                g.awn([base,node],.005,'8e5621','daac58',.011,.021,flat(theta-.89),taper=.602)
                g.grain(node-d*.007,node+d*.013,.005,'825328','d5ac67',.021,.021,.257,sides=3)


def understory(g,kind):
    f=g.f.uniform
    if kind in FLOWER:return wildflower(g,kind)
    if kind=='fern':return bracken(g)
    if kind=='mushrooms':
        # Caps emerge in different directions, from pale young buttons
        # through darker, flattened fruiting bodies with frayed gills.
        for i in range(5):
            a=i*gold
            h=f(.328,.921)
            p=flat(a)*(.167+.093*i)
            tint=f(.0,.914)
            colours=('392e25',mix(colour('957642'),colour('a99971'),tint),
                     mix(colour('60332b'),colour('976036'),tint),'ba8449')
            cap(g,p,h*.713,h*f(.223,.411),h*.104,colours,False,False)
        return
    if kind=='pepper':
        for i in range(5):
            h=f(.413,1.076)
            a=i*gold+.37
            p=flat(i*gold)*(.173+.117*i)
            reach=flat(a)*h*.281
            tip=p+up*h+reach
            stem=[p-up*.083,p+up*h*.314+front*.031,p+up*h*.619+reach*.643,
                  p+up*h*.811+reach*.877+right*.049,tip]
            g.cane(stem,[.017,.013,.009,.008,.005],'342a20','785736',3 if g.low else 5,.0,.038,True)
            weights=rachis(stem,.0,.038)
            for j in range(8):
                d=dirs(j*gold+a,f(.731,1.19)-.057*j)
                slot=1+j//3
                ratio=(j%3)*.291
                q=stem[slot].lerp(stem[slot+1],ratio)
                w=mix(weights[slot],weights[slot+1],ratio)
                k=h*f(.216,.571)*(1.-j*.043)
                g.blade(q,d,k,k*f(.179,.281),'1a3020','587035',.386*j,-k*.371,1 if g.low else 3,.31,
                        w,w+.022,chart=4 if j%3 else 14)
            if i%2:
                # A pendulous, ribbed fruit retains the calyx of the
                # spent flower. Older fruit keeps its dried stigma.
                for j in range(3):
                    turn=gold*j+.811
                    bend=tip+dirs(turn,.678)*.094
                    neck=bend+dirs(turn,-.211)*.034
                    if g.low:g.awn([tip,bend,neck],.007,'634d35','898046',.038,.052,flat(turn),taper=.561)
                    else:g.cane([tip,bend,neck],[.006,.004,.002],'634d35','898046',3,.038,.052)
                    axis=dirs(turn,-1.269)
                    length=f(.049,.083)
                    for l in range(4):
                        leaf=dirs(turn+l*1.571,-.443)
                        g.blade(neck,leaf,.063,.016,'4d522e','716c37',l*.1,-.018,1,.131,.052,.057,chart=1)
                    dye='804131' if j else 'a05a34'
                    point=neck+axis*(2.*length)
                    if g.low:g.grain(neck,point,.041,'563528',dye,.052,.052,.361,sides=5)
                    else:g.pod(neck+axis*length,(.033,length,.034),'563528',dye,7,4,
                               .361,.052,axis,3,12,.29)
                    g.awn([point,point+axis*.028],.004,'452e25','8d6239',.052,.053,right)
            else:
                for j in range(7):
                    d=dirs(j*tau/7+a,f(.297,.773)-j*.021)
                    size=f(.117,.189)
                    g.blade(tip,d,size,.054,'51282c','995043' if j%2 else 'a95a45',
                            .193,-size*.411,1 if g.low else 4,-.396,.038,.046,6,.244,.011,.441)
                    axis=dirs(a+j*gold,1.087)
                    node=tip+axis*f(.057,.096)
                    if g.low and j%2:continue
                    g.awn([tip,node],.006 if g.low else .004,'6b3228','b88043',.038,.042,axis.cross(up))
                    if not g.low:g.pod(node,(.007,.011,.005),'7c4026','c58d39',4,3,.178,.042,axis)
                if g.low:g.grain(tip-up*.013,tip+up*.067,.032,'734427','b08241',.038,.038,.101)
                else:g.pod(tip+up*.021,(.023,.039,.023),'734427','b08241',7,4,.101,.038,up,5)
        return
    if kind=='moonbell':return moonbell(g)
    if kind=='coral':
        ca,cb,cc=[colour(c) for c in ('302f29','743e31','ac6d4b')]
        for j in range(5):
            p=flat(j*gold)*.214
            h=f(.472,1.133)
            a=gold*j+.216
            d=flat(a)
            top=p+d*h*.364+up*h
            path=[p-up*.074,p+up*h*.251,p+up*h*.396+d*.057,
                  top-d*h*.21-up*h*.371,top-d*h*.167-up*h*.177,top]
            g.cane(path,[.043,.031,.026,.019,.014,.007],ca,cb,3 if g.low else 6,.0,.042,True,.098)
            weights=rachis(path,.0,.042)
            for i in range(4):
                q=path[2+i]
                d=dirs(i*gold+a,f(.421,1.142))
                pt=q+d*f(.231,.477)
                mid=q.lerp(pt,.694)-up*.036
                arm=[q,q.lerp(mid,.473)-flat(a+.561)*.033,mid,pt]
                if g.low:g.awn(arm,.021,cb,cc,weights[2+i],.053,flat(a))
                else:g.cane(arm,[.016,.011,.007,.003],cb,cc,4,weights[2+i],.053)
                fork=rachis(arm,weights[2+i],.053)
                if g.low:
                    for k in range(3):
                        shoot=arm[1] if k<2 else arm[2]
                        wind=fork[1] if k<2 else fork[2]
                        g.blade(shoot,dirs(k*gold+j,.521),.237,.074,'261d1c',
                                '945241',k*.611,-.039,1,.183,wind,wind+.015,chart=22+k%2)
                for k in range(0 if g.low else 4):
                    axis=dirs(k*gold+j,.526)
                    g.blade(arm[1],axis,.151,.035,'261d1c','825544',k*.611,-.028,
                            2,.183,fork[1],fork[1]+.015,chart=1 if k%2 else 14)
                for rank in range(3):
                    axis=dirs(i*gold+rank*2.111,.871)
                    bud=mid if rank else pt
                    end=bud+axis*f(.082,.141)
                    wind=fork[2] if rank else fork[3]
                    if g.low:
                        if rank==2 or (rank==1 and i%2==0):continue
                        g.awn([bud,end],.009,cb,cc,wind,.061,flat(a))
                        for k in range(3):
                            d2=dirs(k*2.09+.451*j,.661+.171*rank)
                            g.blade(end,d2,.121,.044,'8d473b','bd7961',k,
                                    -.027,1,.256,.061,.065,6,-.071,chart=11)
                        continue
                    g.cane([bud,end],[.007,.003],cb,cc,3,wind,.061)
                    for k in range(5):
                        d2=dirs(k*gold+.451*j,.812+.141*rank)
                        g.blade(end,d2,.087,.021,'863c38','b57263',k,
                                -.021,1,.256,.061,.065,6,-.071,chart=11)
                    g.blade(bud,axis-up*.611,.134,.046,
                            ca,'794531',rank*.414,-.072,1,.17,wind,.059,chart=5 if rank else 14)
        return
    if kind=='reeds':
        for j in range(18):
            a=j*gold
            p=flat(a)*f(.113,.733)
            h=f(.431,1.397)
            if j%3==0:
                q=p+up*h+flat(a)*.155
                axis=dirs(a,1.293+.179*sin(j*1.709))
                stalk=[p-up*.276,p.lerp(q,.437)-flat(a)*.058,q-axis*.198,q]
                root=q-axis*.131
                if g.low:
                    g.awn(stalk,.017,'414525','827942',.0,.066,flat(a+.941),taper=.693)
                    g.grain(q-axis*.161,q+axis*.167,.038,'38281e','855638',.066,.066,.102,12,5)
                else:
                    g.cane(stalk,[.014,.009,.007,.004],'414525','827942',4,.0,.066)
                    g.pod(q,(.027,.164,.026),'38281e','855638',8,6,.102,.066,axis,4,12,.093)
                for k in range(13):
                    pos=root+axis*.021*k
                    lateral=flat(a+k*gold)
                    tip=pos+lateral*f(.029,.039)+up*f(.013,.041)
                    if g.low:
                        if k%3==0:g.awn([pos,tip+axis*.013],.009,'5b3928','a8804c',.065,.067,lateral.cross(up))
                    else:g.awn([pos,tip,tip+axis*.013],.0047,'5b3928','a8804c',.065,.067,lateral.cross(up))
                if g.low:g.awn([q+axis*.137,q+axis*.233],.008,'844f2a','b88b52',.066,.069,flat(a))
                else:g.cane([q+axis*.137,q+axis*.233],[.005,.001],'844f2a','b88b52',4,.066,.069)
                for i in range(0,9,3 if g.low else 1):
                    spot=q+axis*(.139+i*.009)
                    d=dirs(a+gold*i,.476)
                    g.blade(spot,d,.039,.005,'6f4525','b89956',a+i,-.011,1,.167,
                            .066,.071,chart=6)
            for k in range(4):
                length=h*(1.037+.224*sin(k*2.691+j))
                tilt=.979+.121*k+.086*sin(3.24*j)
                g.blade(p-up*.147,dirs(a+k,tilt),length,.028 if g.low else .022,
                        '23331a','68783e' if k else '856334',k*1.717,-length*(.179+.089*(k%3)),
                        (2 if k==1 else 1) if g.low else 4,.341,.0,.084,
                        skew=.1*sin(k*2.09+j),wave=.534,chart=6 if k else 7)
        return
    if kind=='lotus':return lotus(g)
    if kind=='curls':
        # Embryonic fronds unwind progressively. The older curls turn
        # outwards and dry first, loosening the coils at their tips.
        for i in range(9):
            a=gold*i+f(-.224,.237)
            p=flat(a)*f(.048,.239)
            h=f(.489,1.131)
            age=(i+.239)/9
            d=flat(a)
            side=flat(a+1.572)
            size=h*(.16+.071*age)
            length=f(.284,.643)
            shoulder=p+up*h+d*h*length
            stem=[p-up*.091,p+up*h*.313-d*.067,
                  p+up*h*.711+d*h*length*.397,shoulder]
            sizes=[.011,.021,.019,.016]
            turn=f(7.174,10.147)-2.476*age
            count=22
            for j in range(1,count+1):
                t=j/count
                radius=(1.-.852*t)*size
                phi=t*turn
                lateral=side*(size-radius*cos(phi))
                vertical=up*(radius*sin(phi))
                stem.append(shoulder+lateral+vertical+d*size*.347*t)
                sizes.append(.015-.011*t)
            low='28351e'
            high=mix(colour('789048'),colour('965927'),age)
            # Keep the two older, fully uncoiled pairs and the pinnae
            # on every other turn. The same meristems move on both tiers.
            weights=rachis(stem,.0,.082)
            if g.low:
                rows=[0,1,2]+list(range(3,len(stem),2))
                b=len(g.v)
                for j in rows:
                    tangent=(stem[min(j+1,len(stem)-1)]-stem[max(j-1,0)]).normalized()
                    wide=(d+side*(.4*cos(j*.31)))
                    wide=(wide-tangent*wide.dot(tangent)).normalized()*sizes[j]*1.418
                    t=weights[j]/.082
                    tone=mix(colour(low),high,t)
                    g.pt(stem[j]-wide,tone*.891,weights[j],.0,.0,.137)
                    g.pt(stem[j]+wide,tone,weights[j],1.,.0,.137)
                    if j:g.strip(b-2,2)
                    b+=2
            else:
                # Curve smoothly into each tightly wound crozier. Keep
                # the same attachment points for the emerging pinnae.
                smooth=[]
                radii=[]
                for j,q in enumerate(stem):
                    if j and (j<=4 or j%2==0 and j<14):
                        r=stem[j-1]
                        outer=stem[max(0,j-2)]+stem[min(len(stem)-1,j+1)]
                        smooth.append((q+r)*.5+(q+r-outer)*.0625)
                        radii.append((sizes[j-1]+sizes[j])*.5)
                    smooth.append(q)
                    radii.append(sizes[j])
                g.cane(smooth,radii,low,high,5,.0,.082,False,.076)
            for k in range(1,len(stem)-1):
                tangent=(stem[k+1]-stem[k-1]).normalized()
                for sign in (1,-1):
                    out=(tangent*.517+sign*d*.839)
                    ksize=(.014+.171*(1.-k/(count+3))**2)*h
                    s=weights[k]
                    width=ksize*f(.161,.283)
                    if g.low:
                        if k>3 and (k%6!=1 or sign<0):continue
                        width*=1.59
                    g.blade(stem[k],out,ksize,width,low,high,.319*sign+.19*sin(k*1.15),-ksize*.237,
                            1,.167,s,s+.009,chart=13 if k>6 else 5)
            for j in range(3):
                g.blade(p,dirs(a+j*gold,.469+.241*j),h*.796,.101 if g.low else .094,
                        '192d20','59703a',.17,-.157,(2 if j==1 else 1) if g.low else 3,
                        .379,.0,.063,chart=13 if j%2 else 25)
        return
    if kind=='broadleaf':
        for j in range(17):
            a=gold*j+f(-.178,.19)
            t=j/16
            length=f(.968,1.344)
            axis=dirs(a,1.321-.743*t+f(-.094,.131))
            path=[]
            widths=[]
            spread=f(.126,.221)
            bend=f(-.213,.248)
            for i in range(13):
                v=i/12
                wave=sin(pi*v)
                path.append(-up*.112+flat(a+bend)*v*v*length*.254+axis*length*v
                            -up*v*v*length*(.458+.063*t)+flat(a+1.571)*bend*wave*v)
                flare=1.-.181*v+.083*sin(v*14.92+j)
                widths.append((.002+.014*(1.-v)+spread*wave**.819*flare)*length)
            tip=mix(pigment('3d6237'),pigment('8b9147'),f(.047,.778))
            g.curved(path,widths,'16251a',tip*.924,.067,f(-.989,.911),2,f(.421,.733),chart=15 if j%4 else 7)
        for j in range(3):
            # Pollinated flowers leave a slanting cluster of paired seeds.
            a=j*gold
            p=flat(a)*.106-up*.019
            d=dirs(a,1.34)
            k=f(.614,1.071)
            q=p+d*k
            base=p.lerp(q,.781)
            stem=[p,p.lerp(base,.679)+flat(a+.741)*.069,base,q]
            if g.low:g.awn(stem,.024,'313723','8a6e35',.0,.047,flat(a+.65),taper=.712)
            else:g.cane(stem,[.024,.014,.011,.004],'313723','8a6e35',5,.0,.047)
            wind=rachis(stem,.0,.047)
            for v in range(7):
                axis=dirs(v*gold+a,.517+.033*v)
                tip=base.lerp(q,v/7)
                w=mix(wind[2],wind[3],v/7)
                g.blade(tip,axis,.086,.027,'513118','926232',v*.223,
                        -.011,1 if g.low else 2,.414,w,w+.008,chart=14)
                if g.low:
                    if v%3==1:g.grain(tip,tip+axis*.068,.027,'492e1d','9d7447',w,w,.139,12,3)
                else:g.pod(tip+axis*.032,(.014,.036,.017),'492e1d','9d7447',
                           4,3,.139,w,axis,2,12,.214)
        return
    raise KeyError(kind)

def monument(g):
    """A remnant sea arch. Basalt sheets dip across the passage from left
    to right. The two weathered feet stay at the existing collision centres
    and the lowest ledge leaves more than five metres of headroom.
    """
    from guilds import escarpment
    low=g.low
    r=g.r.uniform
    f=g.f.uniform
    dark='343434'
    pale='706857'
    seam='4c4742'
    top='6d6d4e'
    drift=Vector((-.182,.0,.061))
    def shelf_at(p,w,d,h,angle,s,lean,cap=False):
        layers=[(-.667,.736),(-.347,1.014),(.194,.947),(.521,.696)]
        if not low:
            layers.insert(2,(-.216,.961))
            layers.insert(4,(.417,.934))
        axis=up*h+lean
        escarpment(g,p,layers,w,d,axis,dark,pale,6 if low else 8,
                   s,.142,drift,angle,top if cap else None)
    def growth(origin,a,radius,count):
        if low:return
        for j in range(count):
            s=radius*f(.531,1.137)
            az=a+gold*j
            p=origin+flat(az)*s*.073
            fernlet(g,p,az,s,'243320','6b753e' if j%3 else '997236',6,False)
        for j in range(7):
            axis=dirs(a+j*gold,f(.428,1.247))
            k=radius*f(.24,.717)
            g.blade(origin,axis,k,k*.291,'1f3129','777c42',j,
                    -.383*k,1,.301,.0,.022,chart=24 if j%2 else 26)

    # Both feet are broken columns rather than a single, extruded arc.
    for sign in (-1,1):
        origin=right*sign*5.92
        height=7.796 if sign==-1 else 6.074
        for j in range(5):
            a=j*gold+.72*sign
            p=origin+flat(a)*(.567 if j else .0)
            k=(1.27 if j==0 else r(.591,1.107))
            h=height*(1.-.061*j)
            layers=[(-.32,1.279),(.0,1.14),(.236,1.),(.712,.916),(.886,.927),(1.,.694)]
            if not low:
                layers.insert(3,(.29,.938))
                layers.insert(5,(.743,.992))
                layers.insert(-1,(.964,.947))
            tilt=-right*(sign*(.792 if j%2 else 1.249))+front*r(-.413,.39)
            escarpment(g,p,layers,k,k*r(.782,1.196),up*h+tilt,
                       dark,pale,6 if low else 8,a,.127,drift,a,top)
        for j in range(4):
            y=1.521+1.348*j-sign*.064*j
            p=origin+up*y-right*sign*(.081+.341*j)
            shelf_at(p,1.494-j*.057,1.474,.793,.041*j,sign+j,front*.091,j>1)
            if low:continue
            for v in (-1,1):
                q=p+front*v*1.021+right*sign*f(-.486,.673)
                growth(q+up*.218,v*pi*.53,f(.347,.836),3)
                if j==1 or j==3:
                    for i in range(3):
                        axis=flat(.31*i+sign*1.244)
                        line=[q+axis*(.043+.166*t)-up*(1.921*t)+front*v*.231*sin(3.511*t)
                              for t in (.0,.174,.421,.568,.84,1.)]
                        g.cane(line,.027,'312f24','63523b',4,.0,.027,True,.131)
            if not j:
                for i in range(9):
                    a=i*gold
                    q=origin+flat(a)*1.152
                    k=f(.31,.663)
                    shelf_at(q,k,k*.941,k*.83,a,i,flat(a)*.12,True)

    # A dark continuous core hides cracks at oblique angles. Narrower
    # plaques and wedges break up its long upper and lower profiles.
    for j in range(5):
        x=-4.134+2.047*j
        y=6.471-.161*x-.069*abs(x)
        p=Vector((x,y,.089*sin(3*x)))
        h=1.826+r(-.16,.211)
        shelf_at(p,2.031,1.197,h,.12*sin(x),x,front*.194)
        for v in (-1,1):
            q=p+Vector((r(-.474,.464),r(-.321,.179),v*.776))
            shelf_at(q,1.391,.613,1.051,r(-.18,.16),v+j,front*.137)
            if low:continue
            for k in range(3):
                x0=(k-1)*.726
                point=q+Vector((x0,.264-.193*x0,.263*v))
                shelf_at(point,f(.451,.813),f(.219,.514),f(.218,.651),x0,1.12*k,front*.051,True)
                if k%2:growth(point+up*.147,.518*pi*v,f(.612,.913),4)
                if (j+k)%3==0:
                    g.falling(point,.128,f(.712,2.116),f(.083,.144),'2b3928','6f7439',13,.017,False,x0)
        cap=p+up*(.71+.15*sin(x))
        shelf_at(cap,1.784,1.143,1.217+.331*cos(1.21*x),-.161,j,front*.241,True)
        for k in range(2 if low else 4):
            az=k*gold
            point=cap+up*.396+flat(az)*r(.338,.917)
            if not low:growth(point,az,f(.608,1.236),5)
            else:g.blade(point,dirs(az,.716),.751,.251,'203228','6d7137',az,-.243,1,chart=25)


def produce(key):
    k=key.removesuffix('_far').removesuffix('_vista').removesuffix('_field')
    g=DistantCrown(k) if key.endswith('_vista') else Field(k,key.endswith(('_far','_field')))
    if key.endswith('_field'):g.skyward=True
    if k in TREE:canopy(g,k)
    elif k in PALMS:leaf_palm(g,k)
    elif k=='mooncap':cap(g,zero,4.346,2.838,.74,('3d2e27','87694e','6d4035','bf8963'),True)
    elif k in ('sunfruit','berry'):sunfruit(g,k=='berry')
    elif k.startswith('flora_') and k not in ['flora_rock','flora_scatter']:understory(g,k[6:])
    elif k=='arch':monument(g)
    else:return None
    return g.data()


NESTS=['warren','bower','ring','reef','brood','lair','eyrie']
