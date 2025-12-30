"""Author the Ridgeback's mouth, visor and articulated armour in Blender.

    blender -b --factory-startup --python-exit-code 1 --python Blender/ridgeback.py

Model-space coordinates follow the animal, +Y dorsal, +Z forward, head
hinge (0,-.161,-.01). Every island stores pigment weights and a separate
motion channel. Low-detail cages follow the same profiles as the originals.
Ridgeback.blend includes an exporter for editing islands independently.
"""
import sys
from pathlib import Path
from math import pi, tau, sin, cos, sqrt, atan2, exp
import numpy as np
import bpy
sys.path.insert(0, str(Path(__file__).parent))
from paws import Surface, editable, OUT, spline, unit, power, pigment_material
from export_assets import export_component

RIGHT=np.array([1.,0.,0.])
UP=np.array([0.,1.,0.])
NOSE=np.array([0.,0.,1.])
# Fixed colour followed by coat, throat and crest weights.
def ink(a,b,c,p=.0,q=.0,r=.0):
    return np.array((a,b,c,p,q,r))
def smooth(a,b,x):
    q=max(0.,min(1.,(x-a)/(b-a)))
    return q*q*(3.-2.*q)
def lerp(a,b,t):
    return a + (b-a)*t
def bell(v):
    return exp(-v*v)
def grain(x,y):
    return (.537*sin(5.321*x+2.76*y)+.289*cos(11.442*x-4.673*y)+
            .157*sin(28.43*x-15.45*y)+.09*cos(48.944*x+37.342*y))
def vec(*xyz):
    return np.array(xyz,dtype=float)
def lateral(s,x,y,z):
    return np.array([s*x,y,z],dtype=float)
def join(t):
    return (1.,3.,t)
def head(joint):
    if isinstance(joint,tuple):return joint
    return (joint,joint,0.)

SLATE=ink(.067,.062,.057,.27,.0,.068)
RUST=ink(.111,.083,.053,.123,.0,.227)
GRIT=ink(.109,.106,.103,.244,.084,.173)
PALE=ink(.267,.237,.191,.069,.153,.196)
SHELL=ink(.087,.073,.057,.394,.0,.163)
GOLD=ink(.192,.157,.073,.097,.127,.548)
HIDE=ink(.012,.014,.009,.719,.081,.0)
FOLD=ink(.023,.022,.027,.444,.041,.0)
THROAT=ink(.026,.019,.013,.397,.437,.0)
Lip=ink(.077,.046,.049,.15,.0,.038)
GUM=ink(.283,.066,.061,.069,.0,.041)
VEIN=ink(.176,.032,.033,.038)
PALATE=ink(.299,.111,.103)
FLESH=ink(.424,.171,.157)
SOFT=ink(.538,.226,.202)
INK=ink(.064,.042,.038)
TOOTH=ink(.683,.624,.559,.0,.081)
DENTIN=ink(.469,.391,.332,.079,.071)
ROOT=ink(.264,.191,.139,.079,.048)
CORNER=ink(.194,.086,.076,.114,.034,.019)

class Skin(Surface):
    """Explicit sections with author-defined colour and normal hints."""
    def grid3(self,count,fn,wrap=True,caps=True):
        rows,sides=count[self.level]
        self.grid(rows,sides,fn,wrap=wrap,caps=caps)

    def tube(self,curves,tone,bone=1,sides=(9,6,4),rows=None,up=UP,power_shape=.943,shine=.054,detail=None):
        """A tendon, tooth, lip or horn running along a local axis."""
        c=np.array(curves,dtype=float)
        if rows is None:
            rows=(max(7,len(c)*2-1),max(4,len(c)-1),max(3,len(c)//2))
        poses=[]
        for i in range(rows[self.level]+1):
            t=i/rows[self.level]
            p=spline(c,t)
            d=unit(spline(c,t+.001)[:3]-spline(c,t-.001)[:3])
            axis=up if abs(np.dot(up,d))<.998 else RIGHT
            across=unit(np.cross(axis,d))
            height=unit(np.cross(d,across))
            poses.append((p[:3],p[3],p[4] if len(p)>4 else p[3],across,height))

        def profile(t,a):
            center,w,h,across,above=poses[round(t*rows[self.level])]
            sn,cn=sin(a*tau),cos(a*tau)
            rad=w*power(sn,power_shape)*across+h*power(cn,power_shape)*above
            if detail:rad*=detail(t,a,sn,cn)
            n=sn*across+cn*above
            dye=tone(t,a,sn,cn) if callable(tone) else tone
            joint=bone(t,a) if callable(bone) else head(bone)
            return center+rad,n,dye,joint,shine
        self.grid(rows[self.level],sides[self.level],profile)

    def deck(self,points,tone,bone=1,details=None,shape=.836,shine=.054,
             count=((32,32),(16,14),(9,9)),side=1.,dimensions=False):
        """Keel profile as x, z, bottom, top, radius, optional bevel."""
        rows,sides=count[self.level]
        curve=np.array(points,dtype=float)
        poses=[spline(curve,j/rows) for j in range(rows+1)]
        def profile(t,a):
            pt=poses[round(t*rows)]
            x,z,b,top,w=pt[:5]
            sn,cn=sin(tau*a),cos(tau*a)
            y=power(cn,shape)
            xw=power(sn,shape)
            p=vec(side*(x+w*xw),lerp(b,top,(.5+.5*y)),z)
            if details:
                if dimensions:p=details(p,t,a,xw,y,side,w,top-b)
                else:p=details(p,t,a,xw,y,side)
            # Only the lateral axis changes on a reflected plate. A horn
            # pointing back along the skull still has an upward crown.
            normal=vec(side*sn,cn,.0)
            joint=bone(p,t,a) if callable(bone) else head(bone)
            dye=tone(p,t,a,xw,y) if callable(tone) else tone
            return p,normal,dye,joint,shine
        self.grid(rows,sides,profile)

    def materialize(self,group,slot,material):
        p=np.array(self.points)
        f=np.array(self.faces,dtype=int)
        hints=np.array(self.hints)
        if len(p)==0:return
        normals=np.cross(p[f[:,1]]-p[f[:,0]],p[f[:,2]]-p[f[:,0]])
        for a,b in zip(self.islands,self.islands[1:]+[len(f)]):
            dots=(normals[a:b]*hints[f[a:b]].sum(axis=1)).sum(axis=1)
            if dots.sum()<0.:f[a:b]=f[a:b][:,[0,2,1]]
        check=np.linalg.norm(normals,axis=1)
        assert check.min()>1.e-11,(self.name,check.min())
        key=self.name+('','_game','_light')[self.level]
        pigment=np.array(self.pigments)
        component=(key,p,f,np.array(self.uv),pigment,np.array(self.motion))
        editable(component,group,slot,material)
        ob=group.objects[key]
        ob.rotation_euler.z=.0
        ob['surface']='Head' if 'guard' not in self.name else 'Limbs'
        rgb=np.clip(pigment[:,:3]+pigment[:,3:]@np.array([[.344,.284,.239],[.569,.476,.327],[.548,.412,.286]]),0.,1.)
        rgba=np.ones((len(rgb),4),dtype=np.float32)
        rgba[:,:3]=np.where(rgb<.04045,rgb/12.92,((rgb+.055)/1.055)**2.4)
        ob.data.color_attributes['Verdigris'].data.foreach_set('color',rgba.ravel())
        export_component(ob,OUT)
        print('Sculpted',key,len(p),len(f),flush=True)

def hook(p,t,a,x,y,s):
    z=p[2]
    # At the very narrow hook and chin the raised medial ridge spreads
    # over the entire section, leaving the worn cap convex.
    ridge=lerp(bell(x*5.63),.594*(1.-x*x),smooth(.953,1.,t))
    gouge=bell((abs(x)-.615)*12.63)
    cut=bell((t-.773)*7.)*gouge
    delta=.049*ridge-.018*cut+.004*grain(x*5.217,t*6.17)
    # Carinate tip. Let the last crown rounds turn with the
    # cutting surface so its underside cannot fold over the beak.
    rolled=smooth(.616,.913,t)
    entry=smooth(.285,.519,t)*(1.-smooth(.681,.87,t))
    tang=bell((t-.829)*8.314)
    p[2]+=rolled*y*(.010+.029*tang)*smooth(1.012,.915,t)
    p[1]+=max(y,0.)*(delta*(1.-.77*rolled)+.034*(1.-t))
    p[1]-=.057*max(-y,0.)*(1.-abs(x))**2*bell((t-.629)*6.)
    flange=entry*smooth(-.518,-.931,y)
    p[1]-=.046*entry*smooth(.38,-.457,y)+.023*flange*abs(x)
    p[0]*=1.+.041*grain(x*1.27,t*8.283)-.041*gouge
    p[0]*=1.+.201*entry*smooth(.361,-.661,y)
    return p

def bill(p,t,a,x,y):
    stain=grain(5.43*x,6.741*t)
    color=lerp(SLATE,SHELL,.357+.242*sin(6.2*t)+.283*stain)
    crest=.37*bell(x*8.)*max(y,.0)
    wear=max(crest,.88*smooth(.74,.968,t))
    color=lerp(color,PALE,wear)
    color=lerp(color,Lip,.857*smooth(-.287,-.977,y)*(1.-smooth(.762,.948,t)))
    color=lerp(color,INK,.467*smooth(.834,1.,t))
    color*=1.-.37*smooth(-.078,-.827,y)*bell((t-.521)*5.742)
    return color*(.886+.157*stain+.127*sin(x*31.+5.35*t))

def rostrum(f):
    f.deck([(0,-.217,-.151,.144,.234),(0,-.076,-.122,.243,.347),
        (0,.128,-.103,.282,.367),(0,.29,-.108,.273,.338),
        (0,.467,-.128,.22,.254),(0,.641,-.143,.147,.194),
        (0,.791,-.164,.066,.129),(0,.873,-.183,-.045,.081),
        (0,.893,-.233,-.166,.043),(0,.885,-.298,-.277,.006)],
        bill,1,hook,shape=.787,count=((47,38),(22,18),(12,10)))
    for s in [-1.,1.]:
        def brow_tone(t,a,x,y):
            return lerp(SLATE,PALE,.211+.187*y+.184*grain(6.379*t,8.*x))
        f.tube([(s*.074,.227,.021,.061,.052),(s*.191,.181,.233,.071,.055),
            (s*.185,.138,.452,.049,.037),(s*.176,.064,.646,.023,.019),
            (s*.079,-.032,.789,.011,.018),(s*.012,-.146,.866,.003,.006)],
            brow_tone,1,sides=(11,8,5),rows=(29,14,7),power_shape=.744)
        # Recessed airways cut into the flanks of the rostrum.
        center=lateral(s,.193,.084,.597)
        fore=unit(lateral(s,-.34,-.419,1.))
        normal=unit(lateral(s,.914,.53,.418))
        cross=unit(np.cross(normal,fore))
        fore=unit(np.cross(cross,normal))
        def nares(t,a):
            ca,sa=cos(a*tau),sin(a*tau)
            r=.026+.974*smooth(.0,.814,t)
            depth=.021+.026*bell((t-.708)*5.87)-.082*smooth(.808,1.,t)
            vec=(.084*fore*ca+.034*cross*sa*(.75+.22*ca))
            p=center+vec*r+normal*depth
            n=normal*(.678-.397*t)+unit(vec)*.421*t
            dye=lerp(INK,lerp(RUST,PALE,.203+.214*sa),smooth(.376,.643,t))
            return p,n,dye,head(1),.103
        f.grid3(((9,22),(6,14),(4,7)),nares,True,False)

def lower_jaw(f):
    def lines(p,t,a,x,y,s):
        cap=smooth(.907,1.,t)
        p[1]-=.041*lerp(bell(x*4.14),.621*(1.-x*x),cap)*max(-y,.0)
        # Set the lingual face of the mandible under the tongue and
        # oral floor. Retain a raised cutting edge at the chin only.
        floor=smooth(.604,.819,t)
        bed=.046*(1.-.279*x*x)*smooth(.0,.196,t)
        p[1]+=lerp(-bed,.021*(1.-x*x),floor)*max(y,.0)
        p[1]+=.012*grain(x*2.61,t*8.371)*max(.0,-y)*(1.-cap)
        p[0]*=1.+.031*grain(4.29*x,3.67*t)
        return p
    def tint(p,t,a,x,y):
        stain=grain(2.61*x,t*7.933)
        c=lerp(SLATE,SHELL,.391+.178*stain+.191*bell((t-.471)*3.946))
        c=lerp(c,THROAT,.661*max(.0,-y)*(1.-t))
        return lerp(c,PALE,.632*smooth(.716,.972,t))*(.919+.178*stain+.096*cos(7.148*x+21.718*t))
    f.deck([(0.,-.284,-.277,-.102,.296),(0.,-.113,-.363,-.1,.356),
        (0.,.091,-.411,-.137,.354),(0.,.32,-.42,-.16,.319),
        (0.,.533,-.398,-.191,.251),(0.,.687,-.419,-.203,.154),
        (0.,.772,-.413,-.211,.109),(0.,.815,-.397,-.249,.073),
        (0.,.871,-.336,-.297,.011)],tint,3,lines,shape=.672,count=((38,36),(22,18),(10,10)))
    for side in [-1.,1.]:
        f.tube([(side*.273,-.16,-.148,.046,.087),(side*.357,-.238,.045,.058,.103),
            (side*.334,-.271,.261,.039,.067),(side*.221,-.312,.518,.047,.091),
            (side*.126,-.317,.739,.034,.049),(side*.036,-.299,.829,.009,.021)],
            lambda t,a,x,y:lerp(SHELL,GOLD,.114+.279*max(y,.0))*(.778+.162*grain(6.271*t,5.*x)),
            3,rows=(23,9,5),sides=(14,7,4),power_shape=.73)


def oral(f):
    def folds(p,t,a,x,y,s):
        p[1]+=.008*grain(x*2.293,t*13.879)
        return p
    def dye(p,t,a,x,y):
        c=lerp(VEIN,PALATE,.732*t+.264*grain(6.1*x,7.63*t))
        return c*(.821+.192*sin(46.07*t+7.979*x))
    f.deck([(0,-.127,-.192,-.064,.126),(0,.039,-.203,-.069,.283),
        (0,.213,-.181,-.073,.31),(0,.484,-.169,-.089,.213),
        (0,.647,-.186,-.11,.141),(0,.812,-.216,-.134,.051)],
        dye,1,folds,shape=.664,shine=.146,count=((32,18),(14,11),(8,6)))
    f.deck([(0.,-.12,-.341,-.111,.24),(0.,.109,-.287,-.142,.313),
        (0.,.31,-.349,-.165,.274),(0.,.597,-.326,-.201,.191),
        (0.,.701,-.314,-.209,.141),(0.,.826,-.366,-.272,.062)],
        dye,3,folds,shape=.659,shine=.171,count=((25,18),(11,11),(6,6)))
    # The gullet is a concave curtain blending from palate to mandible.
    def throat(t,a):
        x=(2.*a-1.)
        z=.139+.227*x*x+.057*cos(t*pi)+.016*grain(6.1*x,t*2.972)
        y=-.188-.091*t+.061*(1.-t)
        p=vec(.317*x,y,z)
        mul=.531+.451*x*x+.089*grain(x*7.217,8.942*t)
        return p,NOSE,VEIN*mul,join(t),.093
    f.grid3(((15,22),(9,14),(5,9)),throat,False,False)
    # Interior of the cheek stretches between jaws. Spaced, crimson rugae
    # drape over its inner surfaces as the jaw hinge opens.
    for side in [-1,1]:
        def cheek(t,a):
            v=sin(a*tau)
            n=cos(a*tau)
            z=.117+.25*v-.033*t
            x=.256+.089*n
            y=-.135-.121*t+.028*v
            p=lateral(side,x,y,z)
            dye=lerp(GUM,HIDE,smooth(.013,.951,n))
            return p,lateral(side,n,.0,v),dye,join(t),.074
        f.grid3(((8,16),(6,11),(3,8)),cheek)
        # Compress the double fold of cheek tissue into the jaw hinge.
        # Both ends tuck below the outer gum. Between the anchors the
        # curtain is pulled back, exposing a crease when the bill opens.
        def corner(t,u):
            a=tau*u
            sn,cn=sin(a),cos(a)
            bow=sin(pi*t)
            y=lerp(-.066,-.271,t)+.011*sn
            z=.231+.163*sn+.029*(1.-t)-.029*bow
            ridge=.031*bell((sn-.821)*7.)+.017*bell((sn-.433)*11.)
            x=.286+.058*cn+.023*(1.-sn)-.019*t+.018*bow+ridge*bow
            x+=.007*grain(4.732*sn,2.779*t)*bow
            y-=.031*sn+.007*cos(4.41*sn+9.13*t)*bow
            fold=.943+.157*cos(sn*12.84+2.743*t)-.203*bell((sn-.643)*11.)
            shade=lerp(PALATE,CORNER,smooth(-.496,.901,cn))
            shade=lerp(shade,Lip,.692*smooth(.627,.997,sn))
            return lateral(side,x,y,z),lateral(side,cn,.0,sn),shade*fold,join(t),.079
        f.grid3(((14,32),(7,17),(4,8)),corner)
        for k in range((7,4,1)[f.level]):
            u=k/7.
            path=[]
            for j in range(6):
                v=j/5.
                z=.209+.189*u+.017*sin(pi*v)
                x=.274+.039*sin(pi*u)-.043*v
                path.append((side*x,-.108-.157*v,z,.012*(1.+.404*sin(pi*v))))
            f.tube(path,lerp(GUM,SOFT,u*.534),
                   lambda t,a:join(t),up=NOSE,sides=(5,4,3),rows=(6,3,2),shine=.107)
    def muscle(p,t,a,x,y,s):
        center=bell(x*7.)-.367*bell(x*4.)
        end=smooth(.684,.941,t)
        p[1]-=(1.-end)*.028*max(y,.0)*center
        p[0]+=.016*sin(pi*t)*(1.-end)
        p[1]+=.0069*(1.-end)*grain(x*6.765,t*10.516)
        return p
    def shade(p,t,a,x,y):
        c=lerp(VEIN,SOFT,.351+.194*y+.132*t+.201*grain(x*4.23,t*6.153))
        return c*(1.-.246*bell(x*7.))
    f.deck([(0.,-.041,-.311,-.139,.104),(0.,.086,-.294,-.146,.223),
        (0.,.221,-.271,-.127,.236),(0.,.391,-.277,-.146,.184),
        (0.,.483,-.246,-.164,.136),(0.,.564,-.229,-.153,.097),
        (0.,.64,-.225,-.166,.046),(0.,.689,-.221,-.199,.015)],
        shade,45,muscle,shine=.179,count=((27,23),(13,11),(8,6)))

def teeth(f):
    for side in [-1.,1.]:
        for lower in [False,True]:
            bone=3 if lower else 1
            q=1. if lower else -1.
            def gum(t):
                z=.183+.578*t
                x=(.302+.024*sin(t*3.77)-.223*t**1.689)*side
                y=-.199-.018*t-.026*t*t if lower else -.136-.054*t
                y+=.0036*sin(39.4*t+.76*side+q)*sin(pi*t)
                return vec(x,y,z)
            # The horny edge of the bill grows over a vascular pad. It
            # doubles back inside to cradle the entire dental arcade.
            def wrap(t,u):
                a=tau*u
                sn,cn=sin(a),cos(a)
                p=gum(t)
                lip=smooth(.321,.948,sn)
                margin=bell((sn-.667)*7.)
                forward=smooth(.786,1.,t)
                angle=3.617*side+q
                reach=(1.-.271*smooth(.547,.853,t))*(1.-.839*forward)
                vein=sin(84.534*t+5.164*sn+angle)
                fold=.0034*grain(3.728*sn,t*16.41)+.0027*margin+.0024*vein
                pad=(.048+.017*(1.-t)+fold)*reach
                p[0]+=side*(.014+pad*power(sn,.716)-.047*forward)
                # Keratin grows over the gingiva. Draw the outer lip
                # into the skull at its roots on both sides of the bite.
                setback=1.-smooth(.0,.243,t)
                p[0]-=side*.045*setback
                p[0]-=side*.027*bell((t-.831)*4.517)*max(.0,sn)
                p[0]-=side*(.016+.014*smooth(.027,-.627,cn))*(1.-forward)
                p[0]+=side*fold*sn*.52*reach
                p[2]+=.032*t*t*sn*reach-.067*(1.-smooth(.0,.191,t))+.029*forward
                p[1]+=q*(-.026+((.031+.008*lip)*power(cn,.728)+fold)*reach-.052*forward)
                p[1]+=q*.005*t*sn-.012*q*bell((cn+.26)*7.1)*max(.0,sn)
                p[1]-=q*(.024 if lower else .041)*smooth(.039,-.979,cn)*reach
                p[1]-=q*.012*max(.0,sn)*bell((cn+.497)*4.74)
                p[1]+=q*.002*sn*sn*vein*reach
                color=lerp(GUM,SOFT,.111+.192*cn+.109*grain(sn*7.89,t*4.09))
                color=lerp(color,Lip,lip*.918)
                weather=.131*grain(sn*7.83+cn*.547,12.393*t)
                color=lerp(color,SHELL,.572*smooth(.72,1.,sn))
                color*=.791+.164*cn+.117*sin(23.47*sn+11.92*t)-.316*margin+.133*vein+weather
                return p,lateral(side,sn,q*cn,.0),color,head(bone),.044
            # The gumline dives through the hinge at its buried end.
            # Even out just the socket margin so it cannot turn inside out
            # at low resolution or expose its underside when the jaw opens.
            block=((47,19),(21,12),(11,7))
            first=len(f.points)
            f.grid3(block,wrap)
            rows,sides=block[f.level]
            surf=np.asarray(f.points[first:-2]).reshape(rows+1,sides,3)
            radius=np.arange(rows+1)/rows
            for i in range(2 if f.level==0 else 1):
                side_avg=(np.roll(surf,-1,axis=1)+np.roll(surf,1,axis=1))*.5
                along_avg=surf.copy()
                along_avg[1:-1]=(surf[2:]+surf[:-2])*.5
                end_weight=(.124+.548*np.exp(-radius*radius*172.)+.328*np.exp(-(radius-.92)**2*176.))[:,None,None]
                mix=(.169+.32*np.exp(-(radius-.92)**2*115.))[:,None,None]
                surf=surf+mix*(along_avg-surf)+end_weight*(side_avg-surf)
            # Flatten each hidden socket in its average plane.
            for i,j,e in [(0,1,-2),(-1,-2,-1)]:
                anchor=np.mean(surf[i],axis=0)
                norm=unit(np.mean(surf[j],axis=0)-anchor)
                surf[i]-=((surf[i]-anchor)@norm)[:,None]*norm[None,:]
                # Fit an ellipse for each hidden cap. Folded profiles at
                # the worn tip otherwise create a nonconvex triangle fan.
                theta=tau*np.arange(sides)/sides
                axes=np.column_stack((np.sin(theta),np.cos(theta)))
                surf[i]=anchor+axes@(axes.T@(surf[i]-anchor))*(2./sides)
                f.points[e]=anchor
            f.points[first:-2]=list(surf.reshape(-1,3))
            band=[]
            rim=[]
            for i in range(11):
                p=gum(i/10.)
                forward=smooth(.784,1.,i/10.)
                p[0]-=side*.048*forward
                p[1]-=q*.022*forward
                band.append((*p,(.04-.013*i/10.)*(1.-.72*forward),.025*(1.-.671*forward)))
                delta=side*(.027-.016*forward)
                lip=(.014 if lower else .012)+.011*sin(pi*(i+.318)/9.317)+.003*cos(1.464*i)
                rim.append((p[0]+delta*.859,p[1]+(-.019 if lower else .012),p[2],
                            (lip+.014)*(1.-.61*forward),(lip+.002)*(1.-.714*forward)))
            f.tube(band,lambda t,a,x,y:lerp(GUM,PALATE,.283*sin(t*43.)+.428),bone,
                   sides=(13,8,5),rows=(32,17,9),shine=.163)
            f.tube(rim,lambda t,a,x,y:lerp(Lip,GRIT,.191*y+.312+.233*grain(8.4*x,5.4*t)),bone,
                   sides=(13,7,5),rows=(24,14,8),power_shape=.793,shine=.079,
                   detail=lambda t,a,x,y: .981+.073*grain(x*4.73,t*7.73)+.039*cos(62.471*t))
            count=(14,12,9)[f.level]
            for j in range(count):
                t=(j+(.248 if lower else .705))/count
                p=gum(t)
                p[0]+=side*(.018 if not lower else -.009)
                size=(.091 if not lower else .068)*(.892+.644*bell((t-.719)*9.3)+.165*cos(j*4.766+side*.82))
                size*=(1.-.34*(1.-smooth(.036,.344,t)))*(1.-.297*smooth(.881,.998,t))
                p[0]+=side*((.003 if not lower else -.004)-.038*smooth(.784,1.,t))
                p[1]-=q*.003
                basis=vec(side*(.194-.186*float(lower)),q,-.179+.067*cos(2.882*j))
                path=[]
                span=.853+.232*bell((t-.718)*9.312)+.067*sin(6.914*j+side)
                for f0,r0 in zip([-.188,.012,.217,.469,.756,.919,1.],[.017,.021,.021,.018,.011,.006,.0018]):
                    v=p+size*(basis*f0+vec(-side*.253,.0,-.231)*f0*f0)
                    path.append((*v,r0*.823*span,r0*1.114*span))
                if f.level<2:
                    # Gingival cuff around the root of each exposed fang.
                    f.tube([(*(p-q*UP*.021),.023*span,.025*span),
                            (*p,.025*span,.026*span),(*(p+q*UP*.014),.019*span,.021*span),
                            (*(p+q*UP*.021),.016*span,.016*span)],
                           lambda u,a,x,y:lerp(GUM,FLESH,.33+.26*y+.216*cos(a*tau*2.+.471*j)),
                           bone,up=NOSE,sides=(9,5,4),rows=(6,3,2),shine=.157)
                def enamel(u,a,x,y):
                    prime=sin(23.714*a+.267*j+.627*u)
                    grit=grain(7.231*a,2.109*u)
                    bone_tone=lerp(ROOT,DENTIN,smooth(.024,.417,u))
                    color=lerp(bone_tone,TOOTH,smooth(.371,.869,u+.064*grit))
                    return color*(.941+.072*prime+.082*grit+.039*sin(3.671*j+side))
                first=len(f.points)
                f.tube(path,enamel,bone,up=NOSE,sides=(9,6,4),rows=(9,5,3),shine=.163,
                       detail=lambda u,a,x,y:1.+.041*cos(19.41*a+.914*u))
                for v in range(first,len(f.motion)):
                    a,b,c,d=f.motion[v]
                    # Keep the root planted while resizing the crown.
                    f.motion[v]=(a,b,c,2.+q*max(.0,q*(f.points[v][1]-p[1])))

def visor(armor):
    def patina(p,t,a,x,y):
        scorch=grain(x*5.186,t*7.92)
        band=.392+.26*scorch+.178*cos(18.3*t+x*7.671)
        c=lerp(SLATE,RUST,band)
        c=lerp(c,GRIT,.137+.291*grain(x*4.18,13.73*t))
        return lerp(c,PALE,.411*smooth(.799,1.,t)+.216*max(.0,1.-6.*abs(y)))
    def groove(p,t,a,x,y,s,w,h):
        crease=bell((abs(x)-.613+.114*t)*12.)
        crest=bell(x*7.74)
        lip=.542+.458*sin(t*42.76+8.93*x+.117*s)
        # A worn plate terminates in a shallow, solid bevel. Keep the
        # relief proportional to the available thickness, especially on
        # the overlapping cheek scales and the slender swept tips.
        bevel=smooth(.0,.136,t)*smooth(1.,.813,t)
        bed=smooth(.014,.097,h)
        cut=.031*crest-.016*crease+.011*lip+.006*grain(x*7.311,7.652*t)
        p[1]+=lerp(.011+.017*t*t*t*smooth(.039,.055,h),cut,bevel*bed)
        # Lateral scores stay small relative to the width of each
        # osteoderm, even along the outer edges of the skull.
        p[0]+=s*.024*w*bevel*grain(3.138*x,5.351*t)
        return p
    armor.deck([(0.,.617,.091,.148,.031),(0.,.477,.104,.229,.167),
            (0.,.331,.157,.363,.239),(0.,.148,.204,.417,.292),
            (0.,-.053,.244,.431,.317),(0.,-.231,.278,.477,.251),
            (0.,-.413,.367,.511,.174),(0.,-.561,.486,.541,.032)],
            patina,1,groove,dimensions=True,shape=.764,count=((34,29),(18,16),(11,11)))
    for s in [-1.,1.]:
        armor.deck([(.163,.493,.103,.116,.021),(.228,.408,.086,.189,.137),
            (.286,.314,.064,.244,.147),(.334,.228,.112,.311,.153),
            (.361,.091,.149,.327,.143),(.422,-.081,.159,.342,.118),
            (.509,-.231,.169,.373,.119),(.583,-.379,.199,.441,.089),
            (.656,-.521,.307,.424,.029),(.704,-.567,.417,.432,.011)],
            patina,1,groove,dimensions=True,shape=.684,side=s,count=((36,24),(19,16),(9,10)))
        # Lower cheek plates descend below the eye and point back along
        # the jaw. The opposing ledge keeps the eyeball recessed.
        for k in range(3):
            sink=.148*k
            retreat=.097*k
            seat=.839*sink
            armor.deck([(.282,.407-retreat,-.122-seat,-.071-seat,.031),
                (.314,.318-retreat,-.131-sink,.006-sink,.098),
                (.38,.183-retreat,-.143-sink,.028-sink,.097),
                (.406,.051-retreat,-.137-sink,.061-sink,.123),
                (.508,-.09-retreat,-.112-sink,.076-sink,.093),
                (.611,-.214-retreat,-.071-sink,.106-sink,.069),
                (.682,-.304-retreat,-.014-sink,.089-sink,.035),
                (.712,-.392-retreat,.076-sink,.107-sink,.008)],
                patina,1 if k==0 else join(.22 if k==1 else .76),groove,dimensions=True,
                shape=.572,side=s,count=((22,16),(11,9),(6,6)))
        # Small osteoderms bridge the jaw and occipital shield. Stagger
        # the tips diagonally across larger plates to break the edge.
        for k in range((5,3,1)[armor.level]):
            a=.108*k
            z=.187-a
            x=.381+.342*a
            y=.07-1.328*a+.619*a*a
            armor.deck([(x,z,y-.048,y-.012,.041),
                    (x+.058,z-.063,y-.092,y+.023,.079),
                    (x+.113,z-.176,y-.117,y+.022,.059),
                    (x+.211,z-.33,y-.022,y+.046,.018),
                    (x+.224,z-.37,y+.022,y+.051,.003)],
                    patina,1 if k==0 else join(.142*k),
                    groove,dimensions=True,shape=.686,side=s,count=((12,11),(8,8),(5,6)))
        for k in range((4,3,2)[armor.level]):
            a=.19*k
            spine=[(s*(.272+.154*a),.223,.237-a,.092,.079),
                   (s*(.347+.167*a),.251,.186-a,.136,.082),
                   (s*(.427+.19*a),.297,.094-a,.113,.091),
                   (s*(.491+.255*a),.334,.026-a,.054,.076),
                   (s*(.582+.21*a),.377+.086*a,-.132-a,.005,.008)]
            armor.tube(spine,lambda t,a,x,y:lerp(RUST,PALE,.109+.439*t**4+.112*grain(3.*x,4.*t)),
                      1,sides=(13,8,5),rows=(14,7,4),power_shape=.752)

def run():
    if not bpy.app.background:raise RuntimeError('Background Blender instance required')
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    sc=bpy.context.scene
    sc.name='Ridgeback • cranial plates and mouth'
    OUT.mkdir(parents=True,exist_ok=True)
    mats=[pigment_material('Horn',.668),pigment_material('Soft palate',.418)]
    for level,tag in enumerate(('Sculpt','Field','Long shot')):
        group=bpy.data.collections.new(tag)
        sc.collection.children.link(group)
        for label,fun,mat in [('bill',rostrum,0),('jaw',lower_jaw,0),('oral',oral,1),
                              ('dentition',teeth,1),('visor',visor,0)]:
            skin=Skin('ridgeback_'+label,level)
            fun(skin)
            skin.materialize(group,(0.,0.,0.),mats[mat])
        if level:
            group.hide_render=True
            group.hide_viewport=True
    bpy.data.texts.new('Export Ridgeback.py').write("""import bpy,runpy
from pathlib import Path
root=Path(bpy.data.filepath).resolve().parent.parent
export=runpy.run_path(str(root/'Blender'/'export_assets.py'))['export_component']
for ob in bpy.context.scene.objects:
    if ob.get('export_key','').startswith('ridgeback_'):
        export(ob,root/'Godot'/'art'/'fauna')
""")
    for screen in bpy.data.screens:
        for area in screen.areas:
            for space in area.spaces:
                if space.type=='VIEW_3D':
                    space.region_3d.view_distance=2.73
                    space.shading.color_type='VERTEX'
                elif space.type=='FILE_BROWSER' and space.params:
                    n=space.params.bl_rna.properties['directory'].length_max
                    space.params.directory=b' '*(n-1)
                    space.params.directory=b'//'
    bpy.ops.wm.save_as_mainfile(filepath=str(Path(__file__).with_name('Ridgeback.blend')),compress=True)

if __name__=='__main__':run()
