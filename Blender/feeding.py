"""Build articulated beaks, mandibles and prehensile mouthparts.

    blender -b --factory-startup --python-exit-code 1 --python Blender/feeding.py

The mouth root is a continuation of the skull in the animal's own
coordinates. Blender's colour attribute stores the preview. Coat, accent,
keratin and animation channels stay editable in the face attributes.
"""
from pathlib import Path
from math import sin,cos,sqrt,tau,pi,exp
import sys
import bpy
import numpy as np
sys.path.insert(0,str(Path(__file__).resolve().parent))
from ridgeback import Skin,head,join,ink,bell,smooth,lerp,grain,vec,UP,NOSE,RIGHT
from ridgeback import INK,Lip,THROAT,FOLD,SOFT,GUM,FLESH,PALATE,VEIN
from visage import commissure,WARM,BARK,LIGHT,THIN,LINING,DARK,CREAM,SALIVA,PURE,SHELL,GOLD,ENAMEL,IVORY
from paws import unit,spline,pigment_material,OUT,power
# Embedded cutting plates have a warmer mineral stain than exposed tusks.
DENTIN=ink(.399,.279,.178,.114,.04)

def dental(f,path,*args,**kw):
    """Pair a tooth with its axis so the jaw can grow without loose roots.

    Grid always ends in two cap vertices. Their order is preserved by
    export_component at all distances. A scalar between 1 and 2 indexes
    the root cap. No skinning channels are consumed by the growth axis.
    """
    start=len(f.points)
    f.tube(path,*args,**kw)
    root=len(f.points)-2
    assert root<32768
    for i in range(start,len(f.points)):
        anchor,other,weight,_=f.motion[i]
        f.motion[i]=(anchor,other,weight,1.+root/32768.)

def flex(t):
    if t<.326:return (1.,42.,smooth(.087,.326,t))
    if t<.536:return (42.,43.,smooth(.326,.536,t))
    return (43.,44.,smooth(.536,.747,t))

def trunk(f):
    # The bridge fully enters the forehead. On the underside two folds
    # emerge from the masseter and run to the muscular ends of the trunk.
    track=np.array([
        (-.081,.141,.208,.097),(.015,.143,.231,.126),
        (.107,.126,.231,.146),(.219,.103,.219,.152),
        (.331,.091,.196,.139),(.428,.071,.174,.132),
        (.533,.036,.149,.124),(.627,-.007,.13,.117),
        (.704,-.061,.117,.108),(.773,-.129,.112,.099),
        (.826,-.212,.102,.093),(.867,-.309,.092,.083),
        (.887,-.404,.079,.077),(.899,-.487,.077,.068),
        (.893,-.557,.071,.068),(.87,-.604,.072,.065),
        (.878,-.658,.081,.064),(.904,-.697,.079,.054),
        (.913,-.719,.057,.047)])
    rows=f.lod(134,48,19)
    sides=f.lod(38,18,10)
    frames=[]
    for j in range(rows+1):
        t=j/rows
        z,y,w,h=spline(track,t)
        direction=spline(track,t+.0001)-spline(track,t-.0001)
        up=unit(vec(.0,direction[0],-direction[1]))
        frames.append((vec(.0,y,z),up,w,h))
    def sample(t,u):
        center,up,w,h=frames[round(t*rows)]
        x,y=sin(tau*u),cos(tau*u)
        base=bell((t-.183)*7.93)
        side=abs(x)
        first=smooth(.071,.283,t)
        tip=smooth(.843,.969,t)
        upper=max(.0,y)
        lower=max(.0,-y)
        m=grain(4.273*x,8.516*t)
        field=t-.026*y-.004*sin(7.617*x+t*27.82)+.004*m
        pressure=(.591+.321*lower+.189*side)*first*(1.-.713*tip)
        squeeze=sin(field*161.583+1.71*sin(7.628*t)-3.813*y)
        pleat=pow(.5+.5*squeeze,4.5)*pressure
        ripple=sin(field*122.31-1.33*x)
        parting=bell(x*10.69)
        cord=bell((side-.376)*7.173)
        valley=bell((side-.607)*11.17)
        gap=bell((t-.239+.034*y)*23.93)
        blunt=bell((t-.83)*16.933)
        sx=power(x,.835)
        sy=power(y,.883)
        volume=1.+.032*ripple*pressure-.051*pleat+.021*m+.036*cord
        volume+=.063*lower*cord-.081*valley+.126*base*lower
        volume-=.061*parting-.109*blunt*upper
        volume*=1.-.073*gap*side
        n=(RIGHT*x+up*y)
        p=center+volume*(RIGHT*sx*w+up*sy*h)
        p[0]+=.0097*sin(8.483*t)*t*t+.0044*sin(14.6*t)*t
        p[1]+=(.018*cord-.027*parting)*upper*base
        fade=.347*first+.221*tip+.137*lower
        color=lerp(WARM,BARK,fade)
        color=lerp(color,LIGHT,.077*cord+.093*blunt)
        color=lerp(color,THROAT,.241*lower)
        color*=.979+.084*m-.129*pleat-.124*parting-.166*valley+.08*cord-.147*gap
        return p,n,color,flex(t),.027
    f.grid(rows,sides,sample)
    # Upper vestibule, palate and mandibular body. The jaw visibly tapers
    # under the lip and has a deep ridge for the tongue.
    def jaw(p,t,a,x,y,s):
        furrow=bell((abs(x)-.641)*9.67)
        crack=bell((t-.481+.039*x)*19.392)
        p[1]+=(.017*furrow-.021*bell((abs(x)-.383)*9.967)-.017*crack)*max(.0,-y)
        p[0]*=1.+.017*grain(7.391*t,x*7.126)-.043*furrow
        return p
    def gum(p,t,a,x,y):
        pigment=lerp(WARM,CREAM,.476+.391*max(.0,-y))
        pigment=lerp(pigment,LINING,smooth(.473,.927,y))
        return pigment*(.921+.081*grain(x*5.752,t*7.516))
    f.deck([(0,-.267,-.223,-.114,.113),(0,-.141,-.327,-.067,.211),
        (0,-.029,-.356,-.057,.247),(0,.104,-.338,-.086,.242),
        (0,.239,-.257,-.104,.228),(0,.315,-.223,-.113,.201),
        (0,.424,-.203,-.087,.159),(0,.502,-.191,-.071,.106),
        (0,.549,-.142,-.065,.027)],gum,3,jaw,.853,.027,
        count=((36,30),(16,13),(7,8)))
    f.deck([(0,.013,-.132,-.061,.159),(0,.132,-.174,-.058,.177),
        (0,.284,-.171,-.066,.156),(0,.42,-.151,-.054,.112),
        (0,.49,-.103,-.042,.021)],LINING,3,shape=.832,shine=.069,
        count=((18,16),(9,9),(5,6)))
    f.deck([(0,.069,-.132,-.061,.105),(0,.183,-.131,-.063,.129),
        (0,.295,-.116,-.049,.132),(0,.423,-.103,-.056,.094),
        (0,.487,-.074,-.054,.031)],PALATE,45,shape=.689,shine=.071,
        count=((18,16),(9,9),(5,6)))
    for side in [-1.,1.]:
        def mirror(path):return [(x*side,y,z,w,h) for x,y,z,w,h in path]
        def lip(t,a,x,y):
            return lerp(WARM,FOLD,.394+.271*max(.0,-y))*(.867+.144*grain(6.734*t,4.253*x))
        # Muscular upper lip rooted in the cheek, curling over the ivory.
        f.tube(mirror([(.106,-.033,.013,.061,.038),(.203,-.036,.134,.072,.103),
            (.212,-.043,.23,.077,.102),(.225,-.048,.329,.066,.113),
            (.242,-.061,.401,.057,.078),(.245,-.09,.471,.043,.069),
            (.232,-.116,.526,.021,.049)]),
            lip,1,sides=(17,10,6),rows=(31,13,6),power_shape=.776,shine=.025)
        f.tube(mirror([(.209,-.107,.043,.009,.021),(.247,-.125,.161,.023,.029),
            (.262,-.128,.289,.025,.028),(.264,-.127,.401,.021,.017),
            (.244,-.146,.491,.011,.009)]),
            LINING,1,sides=(10,7,5),rows=(21,9,5),power_shape=.813,shine=.081)
        dental(f,mirror([(.211,-.074,.229,.018,.034),(.243,-.082,.362,.047,.071),
            (.267,-.117,.472,.052,.059),(.29,-.151,.584,.043,.051),
            (.311,-.159,.709,.031,.041),(.32,-.148,.821,.017,.021),
            (.314,-.124,.887,.003,.004)]),
            lambda t,a,x,y:lerp(ENAMEL,IVORY,smooth(.14,.83,t))*(.946+.071*y+.086*grain(t*4.2,x*1.3)),
            1,sides=(19,11,7),rows=(32,14,7),power_shape=.814,shine=.123,
            detail=lambda t,a,x,y:1.+.033*grain(a*4.7,t*12.53))
        f.tube(mirror([(.009,-.651,.846,.018,.016),(.048,-.663,.861,.032,.046),
            (.061,-.714,.867,.023,.031),(.062,-.759,.885,.017,.022),
            (.043,-.787,.918,.008,.009)]),
            lip,44,sides=(12,8,6),rows=(15,9,6),up=RIGHT,shine=.023)
        def naris(t,u):
            sn,cn=sin(tau*u),cos(tau*u)
            radius=1.-t*.952
            y=.013-.038*t+.012*bell((t-.271)*6.)
            p=vec(.021*side+sn*.022*radius+.004,-.701-y-.019*cn*radius,.917+.026*cn*radius+.276*y)
            color=lerp(DARK,PURE,smooth(.23,.523,t))
            return p,unit(vec(.188*sn,-1.,.467+.141*cn)),color,head(44),.129
        f.grid(f.lod(11,6,4),f.lod(15,9,6),naris)


# Maxillary armor follows the tooth rows from the broad hinge to paired
# nostril bosses. The lower canines pass into notches in the upper lip.
def trap_jaws(f):
    maxilla=np.array([(0,-.059,-.177,.123,.156),
        (0,.067,-.193,.146,.242),(0,.176,-.17,.149,.254),
        (0,.282,-.128,.123,.262),(0,.392,-.147,.112,.253),
        (0,.488,-.139,.113,.227),(0,.603,-.129,.11,.192),
        (0,.709,-.136,.109,.186),(0,.797,-.132,.117,.158),
        (0,.893,-.132,.122,.147),(0,.953,-.169,.092,.122),
        (0,.983,-.173,.069,.072),(0,1.002,-.141,-.037,.016)])
    mandible=np.array([(0,-.267,-.224,-.114,.136),
        (0,-.121,-.347,-.092,.223),(0,.039,-.356,-.087,.233),
        (0,.184,-.351,-.152,.261),(0,.303,-.322,-.147,.262),
        (0,.419,-.289,-.162,.227),(0,.529,-.275,-.173,.204),
        (0,.641,-.268,-.159,.179),(0,.748,-.263,-.157,.168),
        (0,.847,-.248,-.16,.134),(0,.923,-.239,-.164,.118),
        (0,.963,-.223,-.166,.056),(0,.978,-.201,-.147,.013)])
    def planes(p,t,a,x,y,s):
        offset=cos(15.372*t+.93*y+3.78*x)
        side=abs(x)
        crest=bell((side-.743+.224*t)*7.463)
        valley=bell((side-.317)*13.267)
        notch=bell((p[2]-.424)*31.393)
        front=bell((p[2]-.891)*15.381)
        lower=max(.0,-y)
        upper=max(.0,y)
        m=grain(8.141*t,6.487*x)
        p[0]*=1.+.024*offset+.02*m-.121*notch
        p[1]+=upper*(.037*crest-.017*valley+.014*front)+.004*m
        p[1]+=lower*(.039*notch-.009*offset)+.009*m*side
        p[1]+=.011*bell(x*8.372)*upper
        return p
    def chin(p,t,a,x,y,s):
        side=abs(x)
        center=bell(x*15.44)
        fold=bell((side-.572)*11.871)
        wrinkle=bell((side-.37)*17.133)
        m=grain(12.814*t,3.829*x)
        p[0]*=1.+.031*m-.067*bell((p[2]-.514)*35.84)
        p[1]+=max(.0,-y)*(-.023*center-.018*fold+.014*wrinkle)
        p[1]+=.006*m
        return p
    def scales(p,t,a,x,y):
        grainy=grain(t*13.37,x*5.773)
        wash=.291+.411*max(.0,y)-.191*abs(x)
        c=lerp(BARK,WARM,wash)
        c=lerp(c,LIGHT,.173*max(.0,y)+.388*max(.0,-y))
        c=lerp(c,DARK,.853*max(.0,-y))
        return c*(.949+.148*grainy+.061*cos(18.473*x+7.1*t))
    def throat(p,t,a,x,y):
        c=lerp(CREAM,WARM,.297+.377*abs(x))
        c=lerp(c,LINING,.867*max(.0,y))
        return c*(.987+.138*grain(12.713*t,x*7.637))
    f.deck(maxilla,scales,1,planes,.747,.027,((71,32),(27,17),(13,9)))
    f.deck(mandible,throat,3,chin,.718,.027,((68,31),(25,17),(12,9)))
    f.deck([(0,.086,-.206,-.15,.139),(0,.247,-.201,-.137,.195),
        (0,.468,-.207,-.161,.154),(0,.663,-.218,-.155,.113),
        (0,.792,-.213,-.169,.073),(0,.882,-.193,-.161,.026)],PALATE,45,
        shape=.742,shine=.076,count=((27,19),(13,9),(6,6)))
    f.deck([(0,.071,-.183,-.107,.174),(0,.206,-.163,-.112,.199),
        (0,.394,-.169,-.105,.213),(0,.601,-.142,-.096,.144),
        (0,.811,-.146,-.097,.123),(0,.931,-.149,-.103,.047)],LINING,1,
        shape=.636,shine=.073,count=((28,17),(12,10),(6,6)))
    for side in [-1.,1.]:
        for upper,row in [(True,maxilla),(False,mandible)]:
            j=1 if upper else 3
            paths=[]
            for k in range(26):
                t=k/25.
                z=.094+.865*t
                w=np.interp(z,row[:,1],row[:,4])
                y=np.interp(z,row[:,1],row[:,2 if upper else 3])
                if upper:
                    w*=1.-.111*bell((z-.424)*31.393)
                    y+=.016+.035*bell((z-.424)*24.592)
                else:y-=.024
                dims=.013+.011*sin(t*pi)
                paths.append((w*.829*side,y,z,dims,1.262*dims))
            f.tube(paths,lambda t,a,x,y:lerp(LINING,WARM,.238+.167*y),j,sides=(10,6,4),
                   rows=(44,19,9),shine=.061,detail=lambda t,a,x,y:1.+.143*sin(73.917*t+2.471*x))
        for upper in [True,False]:
            sign=-1 if upper else 1
            row=maxilla if upper else mandible
            count=14 if upper else 12
            for k in range(count):
                if f.level==2 and k%2 and k not in [1,3,5,11,13]:continue
                angle=(k+.5)/count
                z=(.199 if upper else .221)+angle*.744
                z+=.007*cos(19.13*k+side*1.221)
                w=np.interp(z,row[:,1],row[:,4])*(.843 if upper else .931)
                y=np.interp(z,row[:,1],row[:,2 if upper else 3])
                y+=.018 if upper else -.015
                tooth=.067+.017*cos(5.31*k+side*.873)+.016*cos(k*2.621)
                if (upper and k in [2,6,11]) or (not upper and k in [3,7,11]):
                    tooth*=1.464
                if not upper and k==3:
                    w+=.009
                    tooth=.139
                if upper:w*=1.-.144*bell((z-.424)*29.91)
                width=.016+.123*(tooth-.052)
                path=[]
                for t in [.0,.184,.362,.553,.731,.923,1.]:
                    thick=.031+.911*pow(max(.0,1.-t),.732)+.186*bell((t-.211)*5.31)
                    path.append((side*(w+.006*t-.014*t*t),y+sign*tooth*t,
                                z+tooth*(.19*t-.381*t*t),width*thick,width*1.14*thick))
                def enamel(t,a,x,y):
                    tone=lerp(DENTIN,IVORY,smooth(.024,.639,t))
                    tone=lerp(tone,Lip,.691*(1.-smooth(.0,.26,t)))
                    return tone*(.907+.076*grain(3.91*t,4.37*a)+.039*sin(k*3.378))
                dental(f,path,enamel,1 if upper else 3,up=RIGHT,sides=(9,6,4),rows=(9,5,3),shine=.118)
        for depth in range(f.lod(2,1,0)):
            for k in range(f.lod(10,5,0)):
                z=.307+.067*k+.023*depth
                w=np.interp(z,maxilla[:,1],maxilla[:,4])
                y=np.interp(z,maxilla[:,1],maxilla[:,3])
                c=(.69 if depth==0 else .344)
                base=side*w*c
                y+=.014-.029*depth
                prominence=.021+.009*cos(k*1.533)
                width=.037-.01*depth
                def plate(p,t,a,x,v,s):
                    p[1]+=prominence*.7*max(.0,v)*bell(x*4.73)*sin(t*pi)
                    return p
                f.deck([(base,z-.058,y-.03,y-.019,.004),
                        (base,z-.028,y-.024,y+prominence,width*.977),
                        (base,z+.011,y-.026,y+.009,width),
                        (base,z+.029,y-.034,y-.009,.011)],
                        lambda p,t,a,x,y:lerp(BARK,LIGHT,.187+.464*t)*(.816+.127*y),
                        1,plate,.791,.042,((7,9),(4,5),(3,4)))



# The ring maw is a muscular oral disc edged with overlapping denticles.
# Its soft valves and outer barbels articulate left and right independently.
def borer(f):
    def cup(t,u):
        a=u*tau
        x,y=sin(a),cos(a)
        path=np.array([(.136,.134,.104,.872),(.241,.224,.207,.851),
            (.274,.249,.302,.914),(.257,.23,.388,.774),
            (.227,.202,.464,.603),(.234,.216,.509,.493),
            (.217,.208,.562,.681),(.193,.184,.59,.475),
            (.171,.164,.574,.19),(.143,.136,.534,.117),
            (.132,.122,.481,.079),(.101,.093,.436,.037),
            (.044,.037,.297,.003),(.016,.011,.203,.001)])
        width,depth,z,g=spline(path,t)
        forward=smooth(.247,.421,t)
        outside=1.-smooth(.537,.735,t)
        pleat=.56*cos(16.*a+1.277*t)+.31*sin(33.*a+.472*t)+.17*sin(41.*a+2.1*t)
        roughness=grain(8.631*u,9.641*t)
        stretch=1.+(.052*pleat+.024*roughness+.037*cos(5.*a))*forward
        p=vec(x*width*stretch,-.076+y*depth*stretch,z+.014*pleat*forward+.016*y)
        n=unit(vec(x*(2.*outside-1.),y*(2.*outside-1.),.16+bell((t-.528)*7.1)))
        c=lerp(LINING,WARM,g)
        c=lerp(c,VEIN,.427*bell((t-.611)*13.644))
        c=lerp(c,PURE,smooth(.56,.798,t))
        c*=.949+.166*pleat+.093*roughness
        return p,n,c,head(1),.027 if outside>.492 else .069
    f.grid3(((38,67),(18,38),(10,22)),cup)
    f.deck([(0,-.191,-.199,-.107,.145),(0,-.09,-.319,-.124,.223),
            (0,.069,-.36,-.079,.219),(0,.172,-.349,-.118,.229),
            (0,.306,-.309,-.181,.178),(0,.399,-.291,-.22,.067)],THROAT,3,
            shape=.757,shine=.025,count=((23,22),(11,12),(5,7)))
    for rank in range(f.lod(2,2,1)):
        count=19 if not rank else 14
        for k in range(count):
            angle=tau*(k+.21*rank)/count
            x,y=sin(angle),cos(angle)
            seed=k*11.168+rank*3.13
            w=.182-.047*rank
            tall=.128-.049*rank+.017*sin(seed)
            lip=.524-.046*rank
            half=.024-.011*rank+.0031*sin(7.*seed)
            path=[]
            for t in [.0,.216,.419,.623,.813,1.]:
                offset=tall*(1.19*t-.47*t*t)
                ring=w+.014*bell((t-.363)*4.1)-.069*t*t
                a=angle+.104*t*t+.037*t*sin(seed)
                r=half*(1.+.292*sin(4.23*t))*pow(max(.001,1.-t),.834)
                path.append((ring*sin(a),-.076+ring*cos(a),lip+offset+.018*y,r,.714*r))
            def tooth(t,a,x,y):
                color=lerp(Lip,DENTIN,smooth(.017,.539,t))
                color=lerp(color,IVORY,.871*smooth(.393,.981,t))
                return color*(.819+.133*sin(angle*3.478+seed)+.089*grain(t*3.33,a*4.72))
            dental(f,path,tooth,1,sides=(10,6,4),rows=(10,6,3),up=vec(-y,x,.0),shine=.114)
    for side in [-1.,1.]:
        for k in range(f.lod(5,4,2)):
            track=[]
            for t in [.0,.163,.34,.514,.733,.874,1.]:
                w=.061*(1.-.963*t)
                x=.169+.104*bell((t-.446)*2.7)+.044*t
                y=.089-.074*k-.088*t*t
                z=.216+.372*t-.041*k*t
                track.append((x*side,y,z,w,w*.784))
            def vibrissae(t,a,x,y):
                return lerp(BARK,SHELL,.613*t)*(.926+.106*y+.188*grain(t*7.,a*6.))
            f.tube(track,vibrissae,
                   lambda t,a:(1.,41. if side>0 else 40.,smooth(.117,.811,t)),
                   sides=(11,7,5),rows=(15,8,4),shine=.057,
                   detail=lambda t,a,x,y:1.+.089*sin(57.124*t+2.127*x))

# Upper and lower rhamphotheca meet along a curved occlusal seam. A thin
# exposed cutting margin follows a series of raised growth lamellae.
def bill(f,kind):
    short=kind=='nut'
    long=kind=='pick'
    strainer=kind=='sieve'
    base=[
        (0,-.091,-.169,.118,.156),(0,.017,-.186,.149,.206),
        (0,.143,-.146,.197,.233),(0,.253,-.111,.219,.236),
        (0,.361,-.106,.226,.219),(0,.471,-.107,.201,.192),
        (0,.574,-.093,.165,.154),(0,.675,-.077,.098,.119),
        (0,.739,-.059,.035,.083),(0,.803,-.139,-.019,.059),
        (0,.841,-.214,-.088,.038),(0,.849,-.267,-.171,.021),
        (0,.844,-.289,-.251,.007)]
    if long or strainer:
        base=base[:4]+[
            (0,.367,-.123,.113,.202),(0,.471,-.126,.086,.154),
            (0,.576,-.131,.074,.107),(0,.663,-.132,.049,.078),
            (0,.737,-.122,.015,.044),(0,.809,-.101,-.049,.006)]
    lower=[
        (0,-.176,-.249,-.094,.178),(0,-.092,-.311,-.097,.221),
        (0,.026,-.352,-.111,.234),(0,.156,-.343,-.14,.218),
        (0,.263,-.339,-.139,.216),(0,.384,-.331,-.125,.21),
        (0,.519,-.298,-.125,.176),(0,.61,-.249,-.114,.142),
        (0,.684,-.181,-.098,.089),(0,.731,-.112,-.069,.039),
        (0,.766,-.094,-.073,.011)]
    def refine(path):
        shaped=[]
        for x,z,b,h,w in path:
            m=smooth(.116,.773,z)
            y0=-.113
            k=1.
            if short:
                w*=1.+.19*m
                z-=.034*m
                k=1.+.287*m
            elif long:
                w*=1.-.274*m
                z+=.574*m
                k=1.-.639*m
            elif strainer:
                w+=.174*m*(1.-smooth(.756,.824,z))
                z+=.141*m
                k=1.-.341*m
            shaped.append((x,z,lerp(y0,b,k),lerp(y0,h,k),w))
        return np.array(shaped)
    upper=refine(base)
    lower=refine(lower)
    def shape(p,t,a,x,y,s):
        center=bell(x*10.)
        crest=bell((abs(x)-.573)*10.392)
        ridge=bell((abs(x)-.781)*11.)
        fracture=sin(114.2*t+.871*x+2.129*y)
        p[0]*=1.+.043*crest-.086*ridge+.009*fracture
        p[1]+=max(y,.0)*(.032*center-.024*ridge+.027*crest)*bell((t-.437)*4.8)
        p[1]+=.004*grain(x*4.31,t*8.63)
        # Laminar keratin breaks at the lower cutting edge. A shallow
        # central cleft continues to the posterior origin of the jaw.
        arm=smooth(.104,.37,p[2])*(1.-smooth(.559,.797,p[2]))
        ramus=bell((abs(x)-.583+.037*cos(7.1*t))*7.143)
        ridge=bell((abs(x)-.86)*9.13)
        chin=smooth(-.143,-.219,p[1])
        p[1]-=(.012*ramus-.006*center+.005*ridge)*arm*chin
        p[0]*=1.+.014*arm*ramus*(.5*fracture+.87)
        return p
    def tone(p,t,a,x,y):
        wear=.5+.5*sin(36.312*t+4.418*y+.174*x)
        pith=lerp(BARK,GOLD,.38 if not long else .252)
        c=lerp(pith,SHELL,.57*smooth(.063,.65,t))
        c=lerp(c,ENAMEL,.283*max(.0,-y)+.363*smooth(.817,.99,t))
        c*=.868+.15*wear+.147*grain(x*8.63,t*17.4)
        return c
    def jaw(p,t,a,x,y):
        tone=lerp(CREAM,BARK,smooth(.196,.637,t))
        return lerp(tone,DARK,.731*max(.0,y))*(.937+.087*grain(8.783*t,4.63*x))
    def keratin_layer(first,zmax):
        for i in range(first,len(f.points)):
            x,y,z=f.points[i]
            t,v,_=f.uv[i]
            a,b,c,enamel=f.motion[i]
            u=max(.0,min(1.,(z+.041)/(zmax+.041)))
            f.motion[i]=(a,b,c,4.+round(1000.*u)+.91*v)
    start=len(f.points)
    f.deck(upper,tone,1,shape,.806,.083,((68,32),(31,16),(14,9)))
    keratin_layer(start,upper[-1,1])
    start=len(f.points)
    f.deck(lower,jaw,3,shape,.819,.076,((57,28),(26,13),(11,8)))
    keratin_layer(start,lower[-1,1])
    red=refine([(0,.023,-.196,-.107,.095),(0,.203,-.202,-.119,.161),
              (0,.317,-.213,-.11,.159),(0,.468,-.186,-.119,.137),
              (0,.568,-.164,-.114,.1),(0,.69,-.133,-.098,.022)])
    f.deck(red,PALATE,45,shape=.736,shine=.087,count=((24,17),(11,9),(5,5)))
    for side in [-1.,1.]:
        for deck,hinge,tag in [(upper,1,2),(lower,3,3)]:
            path=[]
            for k in range(24):
                t=k/23.
                z=lerp(.113,deck[-1,1]*(.841 if tag==2 and not long else .947),t)
                w=np.interp(z,deck[:,1],deck[:,4])
                y=np.interp(z,deck[:,1],deck[:,tag])
                height=np.interp(z,deck[:,1],deck[:,3]-deck[:,2])
                r=.009+.016*sin(t*pi)
                # Embed the cutting margin into the elliptic wall. At
                # 70% width the surface rises by 10% of the bill height.
                y+=(1. if tag==2 else -1.)*(.099*height-.004)
                path.append((side*w*.707,y,z,r,.887*r))
            def keratin(t,a,x,y):
                return lerp(DARK,ENAMEL,.344+.354*t+.117*y)*(.973+.159*grain(t*8.367,7.21*x))
            start=len(f.points)
            f.tube(path,keratin,hinge,sides=(9,6,4),rows=(33,14,7),shine=.113)
            keratin_layer(start,deck[-1,1])
        for j in range(2):
            path=refine([(0,.031,.013,.149,.172),(0,.168,.038,.213,.187),
                         (0,.276,.083,.197,.183),(0,.346,.127,.169,.174),
                         (0,.419,.149,.181,.133)])
            if long or strainer:path=path[:3]
            def cheeks(t,a,x,y):
                return lerp(WARM,BARK,.182+.376*t)*(.964+.097*grain(4.17*t,x*3.51))
            f.tube([(s*(.741-.198*j)*side,h-.029*j,z,.037-.005*t,.051-.008*t)
                    for t,(_,z,b,h,s) in enumerate(path)],cheeks,1,
                    sides=(10,6,4),rows=(14,9,4),shine=.027)



def forks(f,rake=False):
    # A paired hinge articulates about the jaw at each side of the skull.
    # Maxillary palps protect the softer membrane of the tooth bed.
    f.deck([(0,-.182,-.234,-.126,.168),(0,-.072,-.328,-.119,.189),
            (0,.057,-.318,-.104,.207),(0,.16,-.305,-.106,.214),
            (0,.281,-.251,-.117,.171),(0,.379,-.209,-.113,.148),
            (0,.439,-.174,-.131,.034)],THROAT,3,
            shape=.718,shine=.025,count=((31,20),(12,11),(5,7)))
    f.deck([(0,-.043,-.176,.049,.183),(0,.072,-.186,.117,.246),
            (0,.185,-.151,.141,.241),(0,.279,-.121,.117,.217),
            (0,.356,-.073,.083,.174),(0,.431,-.034,.043,.121),
            (0,.468,-.032,.014,.047)],WARM,1,
            shape=.737,shine=.027,count=((28,21),(13,11),(7,7)))
    f.deck([(0,.044,-.174,-.088,.105),(0,.217,-.153,-.097,.116),
            (0,.288,-.15,-.103,.105),(0,.341,-.143,-.111,.071),
            (0,.396,-.135,-.117,.037)],LINING,45,
            shape=.832,shine=.064,count=((19,13),(9,7),(5,5)))
    for side in [-1.,1.]:
        joint=41 if side>0 else 40
        def hinge(t,a):
            return 1.,float(joint),smooth(.071,.363,t)
        # A cutting flange takes a turn of almost 150 degrees. Sections
        # stay perpendicular to its tangent even as the tip turns back.
        # Left/right share one right-handed curve, mirrored after lofting.
        if rake:
            path=[
                (.115,-.109,-.069,.057,.059),
                (.182,-.095,.023,.094,.097),(.213,-.087,.112,.109,.102),
                (.255,-.077,.194,.111,.101),(.276,-.069,.282,.092,.073),
                (.287,-.078,.406,.077,.068),(.296,-.073,.559,.062,.061),
                (.288,-.068,.706,.051,.049),(.271,-.064,.829,.043,.046),
                (.226,-.061,.907,.037,.039),(.171,-.044,.939,.026,.029),
                (.126,-.019,.933,.016,.021),(.091,.017,.911,.003,.0034)]
        else:
            path=[
                (.111,-.091,-.101,.056,.052),
                (.178,-.081,.009,.087,.076),(.226,-.078,.102,.091,.082),
                (.254,-.089,.176,.099,.079),(.279,-.083,.252,.088,.072),
                (.301,-.079,.354,.071,.052),(.326,-.107,.494,.058,.061),
                (.324,-.133,.622,.055,.069),(.288,-.148,.733,.047,.067),
                (.226,-.145,.797,.043,.061),(.145,-.121,.823,.031,.044),
                (.077,-.083,.809,.017,.027),(.023,-.033,.763,.0016,.002)]
        points=np.asarray(path)
        def frame(t):
            center=spline(points,t)
            facing=unit(spline(points,t+.0005)[:3]-spline(points,t-.0005)[:3])
            external=unit(np.cross(UP,facing))
            return center[:3],external,np.cross(facing,external),center[3],center[4]
        rows,sides=[(46,23),(19,13),(11,7)][f.level]
        frames=[frame(j/rows) for j in range(rows+1)]
        # Chitin is compressed along the biting edge, often fluted
        # along the exterior. Pigment bands follow each successive molt.
        shell=ink(.088,.051,.024,.204,.022,.102)
        edge=ink(.309,.213,.119,.083,.053,.061)
        black=ink(.015,.011,.009,.077,.013,.032)
        def cuticle(t,a):
            center,outward,up,width,height=frames[round(rows*t)]
            x,y=sin(tau*a),cos(tau*a)
            tip=smooth(.848,.988,t)
            heel=bell((t-.276)*10.683)
            sharp=abs(min(0.,x))
            front=smooth(.212,.496,t)
            rim=bell((x-.206-.109*sin(9.381*t))*9.749)
            keel=bell((y-.187+.138*sin(6.771*t))*8.979)*max(.0,x)
            growth=t+.013*x+.036*y+.015*sin(9.48*t+3.792*y)
            fold=bell((growth-.391)*48.33)+.764*bell((growth-.327)*59.366)
            chip=.807*grain(t*17.74+y*4.719,x*2.19+y*5.129)+.21*cos(86.582*growth)
            mass=1.+(.038*chip+.147*keel-.133*fold+.066*heel)*(1.-tip)
            dx=power(x,.854)*width*mass*(1.+.318*max(.0,-x)*front)
            dy=power(y,1.112)*height*mass*(1.-front*.492*sharp)
            dy+=.164*height*max(.0,y)*rim
            p=center+outward*dx+up*dy
            n=outward*x+up*y
            p[0]*=side
            n[0]*=side
            c=lerp(BARK,shell,front)
            c=lerp(c,black,.657*smooth(.621,.944,t)+.21*fold)
            c=lerp(c,edge,.826*sharp**5+.172*keel+.119*rim)
            c*=.733+.213*chip+.143*y+.071*rim+.104*heel
            return p,n,c,hinge(t,a),2048.+round(1000.*t)+.91*a
        f.grid(rows,sides,cuticle)
        # Individual gnathobases have dark sockets and a distinct bevel.
        # In a strainer these extend inwards like the tines of a comb.
        teeth=19 if rake else 7
        for i in range(teeth):
            if f.level==2 and i%2:continue
            u=i/(teeth-1)
            t=.408+(.333 if rake else .396)*u
            center,external,up,w,h=frame(t)
            root=center-.77*w*external-up*h*(.216+.087*cos(1.86*i))
            reach=.102+.029*cos(i*2.744)+.041*bell((u-.709)*11.341)
            height=.096 if rake else .026
            width=.009 if rake else .027*(1.+.166*cos(i*2.62)-.332*u)
            if rake:reach=.181+.038*cos(i*.473)-.037*u
            # The final teeth lie on a curved flange. They point back
            # towards the throat so that opposing teeth never cross.
            direction=unit(-external+vec(-.197,0,-.348))
            if rake:height=.158
            path=[]
            for q in [.0,.271,.476,.694,.893,1.]:
                pad=bell((q-.233)*11.575)
                r=(1.091-1.049*q)*width*(1.+.287*pad)
                loc=root+q*reach*direction+up*(.025*q-height*q*q)
                loc[2]-=.026*q*q
                path.append((loc[0]*side,loc[1],loc[2],r,r*(.697 if rake else .833)))
            def enamel(t,a,x,y):
                c=lerp(black,DENTIN,smooth(.147,.475,t))
                c=lerp(c,IVORY,smooth(.311,.846,t))
                return c*(.754+.073*y+.093*cos(2.*i+.73*t))
            dental(f,path,enamel,joint,sides=(7,5,4),rows=(8,5,3),shine=.122)
        for j in range(f.lod(5,4,2) if rake else f.lod(3,2,1)):
            # Each labial palp has a socket embedded in the ventral lip,
            # a recurved outer phalanx and a soft tapered sensillum.
            q=j/(4. if rake else 2.)
            roots=.122-.031*q
            outer=.305+.031*q
            end=.271-.088*q
            back=.114-.084*q
            reach=(.69 if rake else .621)-.171*q
            drop=.247+.119*q
            stations=[
                (roots,-.196,back,.018),(.17,-.203-.035*q,back+.054,.031),
                (.215+.017*q,-.211-.087*q,back+.119,.032-.006*q),
                (.254+.035*q,-.216-.107*q,back+.186,.023),
                (outer-.013,-drop+.018,reach-.198,.018),
                (outer,-drop,reach-.127,.015),
                (lerp(outer,end,.344),-drop-.011,reach-.058,.0096),
                (end,-drop+.016,reach,.0016)]
            path=[(side*x,y,z,w,w*.783) for x,y,z,w in stations]
            def palp(t,a,x,y):
                joint=bell((t-.486)*21.97)+bell((t-.731)*31.69)
                c=lerp(BARK,shell,smooth(.247,.743,t))
                c=lerp(c,edge,.526*smooth(.804,.988,t)+.148*abs(y))
                return c*(1.068+.174*y-.417*joint)
            f.tube(path,palp,lambda t,a:(3.,float(joint),smooth(.197,.597,t)),
                   sides=(11,7,4),rows=(23,9,5),shine=.071)


LIBRARY={'sip':trunk,'croc':trap_jaws,'borer':borer,'shears':forks,'raker':lambda f:forks(f,True)}
for m in ['beak','nut','pick','sieve']:LIBRARY[m]=lambda f,kind=m:bill(f,kind)


def run():
    if not bpy.app.background:raise RuntimeError('Background Blender instance required')
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    sc=bpy.context.scene
    sc.name='Feeding • skull, lips, mandibles and palate'
    OUT.mkdir(parents=True,exist_ok=True)
    material=pigment_material('Jaw hinge',.591)
    for level,tag in enumerate(('Sculpt','Field','Long shot')):
        group=bpy.data.collections.new(tag)
        sc.collection.children.link(group)
        for i,(label,fun) in enumerate(LIBRARY.items()):
            skin=Skin('feeding_'+label,level)
            fun(skin)
            commissure(skin,label)
            skin.materialize(group,(i*1.439,.0,.0),material)
        if level:
            group.hide_render=True
            group.hide_viewport=True
    bpy.data.texts.new('Export Jaws.py').write("""import bpy,runpy
from pathlib import Path
root=Path(bpy.data.filepath).resolve().parent.parent
export=runpy.run_path(str(root/'Blender'/'export_assets.py'))['export_component']
for ob in bpy.context.scene.objects:
    if ob.get('export_key','').startswith('feeding_'):
        export(ob,root/'Godot'/'art'/'fauna')
""")
    for screen in bpy.data.screens:
        for area in screen.areas:
            for space in area.spaces:
                if space.type=='VIEW_3D':
                    space.region_3d.view_distance=2.693
                    space.shading.color_type='VERTEX'
                elif space.type=='FILE_BROWSER' and space.params:
                    n=space.params.bl_rna.properties['directory'].length_max
                    space.params.directory=b' '*(n-1)
                    space.params.directory=b'//'
    bpy.ops.wm.save_as_mainfile(filepath=str(Path(__file__).with_name('Feeding.blend')),compress=True)

if __name__=='__main__':run()
