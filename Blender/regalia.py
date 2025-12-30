"""Build the editable display organs in Blender.

    blender -b --factory-startup --python-exit-code 1 --python Blender/regalia.py

A rack of swept horn cores, ears, quill fans and sensory filaments in
head space. Purchased parts use the same profiles around a local origin
with +Y as their growth axis. Every island carries its own pigment and
bone weights. The 'Export Display Organs.py' text rebuilds the BIO files.
"""
from pathlib import Path
from math import sin,cos,sqrt,tau,pi,exp
import sys
import bpy
import numpy as np
sys.path.insert(0,str(Path(__file__).resolve().parent))
from ridgeback import Skin,head,ink,bell,smooth,lerp,grain,vec,UP,NOSE,RIGHT
from paws import unit,spline,pigment_material,OUT,power
HIDE=ink(.026,.019,.018,.623,.087,.073)
NECK=ink(.029,.025,.019,.729,.113,.057)
UMBER=ink(.051,.034,.025,.296,.039,.081)
BRONZE=ink(.128,.091,.056,.327,.111,.211)
JET=ink(.066,.053,.042,.079,.019,.091)
TINE=ink(.218,.176,.124,.162,.131,.187)
IVORY=ink(.473,.389,.287,.06,.237,.136)
CHALK=ink(.612,.547,.429,.013,.207,.051)
FOLLICLE=ink(.041,.022,.012,.298,.011,.191)
RUSSET=ink(.237,.093,.057,.109,.063,.346)
WINE=ink(.163,.062,.049,.143,.041,.146)
FLESH=ink(.312,.151,.117,.106,.087,.041)
BLOOD=ink(.111,.029,.027,.231,.027,.173)
TIP=ink(.067,.043,.038,.214,.081,.682)
SILK=ink(.093,.074,.056,.206,.467,.149)
BRASS=ink(.238,.163,.08,.078,.111,.393)
INNER=ink(.088,.032,.037,.149,.044,.047)
BLAZE=ink(.082,.063,.037,.027,.067,.831)


def growth(t,a,phase):
    # Interrupted annuli broken by long flutes in the keratin.
    x,y=cos(tau*a),sin(tau*a)
    zone=smooth(.085,.171,t)*(1.-smooth(.534,.862,t))
    groove=cos(64.763*t+2.156*x+phase+y*.693+.926*sin(12.68*t+phase))
    twist=17.113*t+phase
    flute=cos(tau*8*a+1.416*cos(7.316*t)+phase)
    notch=.77*bell((flute+1.)*4.173)+.23*bell((groove+1.)*4.217)
    weather=.53*cos(22.76*x+18.43*y+twist)+.47*sin(15.683*t+5.487*x-8.131*y)
    return zone,groove,flute,notch,weather


def horn(f,knots,seed=0,bone=1,width=1.,tine=False,rows=(66,25,14),sides=(23,12,8),axis=RIGHT):
    def mantle(t,a,x,y):
        zone,annulus,flute,breaks,weather=growth(t,a,seed)
        mature=lerp(UMBER,TINE if tine else BRONZE,.186+.419*t+.067*weather)
        dye=lerp(HIDE,mature,smooth(.006,.182,t))
        shell=IVORY if tine else TINE
        dye=lerp(dye,shell,smooth(.356,.94,t)*(.821+.112*flute))
        dye=lerp(dye,CHALK if tine else IVORY,smooth(.767,.986,t)*(.668+.154*weather))
        return dye*(.931+.091*weather+.074*flute+.162*zone*annulus-.133*breaks)
    def relief(t,a,x,y):
        zone,annulus,flute,breaks,weather=growth(t,a,seed)
        flare=.14*bell((t-.147)*18.31)-.051*bell((t-.211)*29.154)
        sweep=.018*cos(7.371*t+seed+1.415*x)-.038*sin(8.519*t+seed+3.18*y)
        return width*(1.+sweep+flare+zone*(.031 if tine else .052)*annulus+.026*flute+.017*weather-.026*breaks)
    first=len(f.points)
    f.tube(knots,mantle,bone,sides=sides,rows=rows,up=axis,power_shape=.806 if tine else .887,detail=relief,shine=.083)
    # Rigid islands have two identical joints, leaving their blend factor
    # available for the longitudinal axis of the keratin relief.
    for i in range(first,len(f.points)):
        t,a,_=f.uv[i]
        f.motion[i]=(bone,bone,max(.0,min(1.,t)),5.+sin(tau*a))


def sway(curve,side=1.,base=(0.,0.,0.),scale=1.,x_splay=0.):
    c=np.array(curve,dtype=float)
    c[:,:3]*=scale
    c[:,3:]*=scale
    c[:,0]*=side
    c[:,:3]+=np.array(base)
    if side<0.:
        p=np.linspace(0.,1.,len(c))[:,None]**1.847
        c[:,:3]+=p*np.array([x_splay,.0231,-.0317])*scale
    return c


# A nasal horn with a secondary angular boss above each temple.
def trident(f):
    horn(f,[(0,.021,.097,.135,.151),(0,.191,.132,.149,.168),(.008,.277,.161,.161,.139),
        (.014,.391,.218,.126,.124),(.021,.541,.297,.1,.103),(.026,.689,.348,.084,.078),
        (.017,.867,.372,.057,.051),(.002,1.009,.348,.036,.029),(-.009,1.098,.303,.003,.004)],
        seed=.788)
    for side in [-1.,1.]:
        horn(f,sway([(.143,.046,.031,.135,.114),(.212,.116,-.064,.142,.124),
            (.241,.178,-.178,.116,.091),(.281,.287,-.304,.097,.081),
            (.311,.348,-.414,.073,.064),(.339,.417,-.531,.057,.046),
            (.392,.478,-.643,.036,.031),(.481,.496,-.748,.003,.004)],side,x_splay=-.041),
            seed=.329*side,rows=(41,17,10),sides=(17,9,5))
        if f.level>1:continue
        horn(f,sway([(.102,.109,-.148,.081,.057),(.131,.191,-.202,.087,.082),
            (.159,.254,-.279,.061,.057),(.184,.323,-.41,.03,.023),(.208,.376,-.569,.003,.004)],side),
            seed=1.186*side,rows=(17,8,5),sides=(11,7,4))


def tine(f,curve,seed=1.,bone=1,parent=None):
    start=len(f.points)
    horn(f,curve,seed=seed,bone=bone,tine=True,rows=(18,9,5),sides=(11,7,4))
    if parent is None:return
    # A fork starts with the same material as the beam it leaves.
    # Carry the local mix of coat, markings and ivory across the joint
    # before returning to the new tine's own patina at its tip.
    core=np.array(f.points[parent])
    pigment=np.array(f.pigments[parent])
    for i in range(start,len(f.points)):
        t=f.uv[i][0]
        if t>.647:continue
        r=core-f.points[i]
        dist=np.sum(r*r,axis=1)
        influence=np.exp((dist.min()-dist)/.00127)
        shade=influence@pigment/influence.sum()
        coverage=1.-smooth(.193,.647,t)
        f.pigments[i]=lerp(f.pigments[i],shade*(1.23-.369*t),coverage)
    own=slice(start,len(f.points))
    fuse(f,parent,own,.047 if max(curve[0][3:])>.019 else .023)
    return own


def fuse(f,parent,child,size):
    # Forks thicken gradually where a tine leaves the beam. Sculpt a
    # rounded fillet on both surfaces while keeping their own growth
    # coordinates, cap layout and mounting triangles unchanged.
    def displace(here,there):
        p=np.array(f.points[here])
        n=np.array(f.hints[here])
        q=np.array(f.points[there])
        m=np.array(f.hints[there])
        delta=np.zeros_like(p)
        for j,x in enumerate(p):
            if np.linalg.norm(n[j])>2.:continue
            r=x-q
            dist=np.sum(r*r,axis=1)
            if dist.min()>size*size*1.6:continue
            mix=np.exp((dist.min()-dist)/(.39*size)**2)
            mix/=mix.sum()
            axis=unit(mix@m)
            distance=np.dot(axis,mix@r)/size
            dot=np.dot(axis,n[j])
            if dot<-.49 or distance<-.72:continue
            collar=.241*size*(1.-min(1.,max(-.15,distance)))**2
            collar*=smooth(-.72,-.097,distance)*smooth(-.49,.031,dot)
            delta[j]=collar*(axis+n[j])/(1.+dot)
        return p+delta
    p=displace(parent,child)
    q=displace(child,parent)
    f.points[parent]=p
    f.points[child]=q


def rack(f):
    # Corking ridges of the early growth, a brow tine, double fork and
    # divergent lamella along the far side of the posterior tine. Each
    # root starts inside its beam and flares toward the exposed fork.
    for side in [-1.,1.]:
        offset=.04 if side==1. else -.09
        start=len(f.points)
        horn(f,sway([(.144,.017,-.049,.111,.079),(.184,.153,-.083,.111,.108),
             (.241,.258,-.147,.086,.096),(.314,.368,-.223,.071,.073),(.389,.427,-.364,.064,.072),
             (.454,.478,-.504,.054,.069),(.49,.516,-.673,.041,.068),(.551,.637,-.804,.037,.049),
             (.599,.733,-.955,.021,.027),(.632,.839,-1.014,.004,.004)],side,x_splay=.033),
            seed=side*.176,tine=True,rows=(47,21,10),sides=(17,10,6))
        beam=slice(start,len(f.points))
        tine(f,sway([(.274,.298,-.178,.031,.032),(.316,.375,-.203,.057,.053),
            (.345,.459,-.172,.041,.029),(.388,.511,-.097,.027,.022),(.458,.652+offset,.023,.004,.005)],side),1.38+side,parent=beam)
        branch=tine(f,sway([(.447,.469,-.494,.033,.037),(.462,.545,-.531,.053,.047),
            (.481,.683,-.515,.039,.034),(.452,.802,-.431,.018,.017),
            (.396,1.004+offset,-.407,.004,.005)],side),2.16+side,parent=beam)
        tine(f,sway([(.503,.546,-.712,.027,.028),(.591,.611,-.749,.041,.041),
            (.701,.678,-.742,.029,.026),(.838,.814,-.666+offset,.004,.004)],side),.918+side,parent=beam)
        if f.level>1:continue
        tine(f,sway([(.477,.632,-.519,.017,.016),(.483,.701,-.584,.027,.022),
            (.474,.766,-.619,.02,.016),(.443,.862+offset,-.624,.003,.004)],side),2.717+side,parent=branch)
        tine(f,sway([(.212,.207,-.112,.031,.034),(.337,.251,-.117,.053,.045),
            (.43,.274,-.13,.019,.029),(.484,.311,-.108,.004,.004)],side),3.67+side,parent=beam)


def hood(f):
    # Small hooked casque. Concentric growth lamellae terminate in an
    # overhanging brow, with soft connections above the jaw hinges.
    def pattern(p,t,a,x,y):
        stain=grain(3.619*t,2.801*x)
        ridge=.25*bell(x*5.)+.27*smooth(.717,.92,t)
        shine=lerp(BRONZE,TINE,ridge+.126*stain)
        edge=smooth(.87,.948,t)
        return lerp(lerp(UMBER,shine,smooth(-.49,.417,y)),IVORY,.511*edge)*(.84+.159*stain)
    def scallop(p,t,a,x,y,s):
        ridge=.051*bell(x*7.38)*sin(3.1416*t)
        groove=.017*bell((abs(x)-.386)*16.)
        web=.0078*cos(34.4*x+11.881*t+cos(2.83*x))
        p[1]+=(ridge-groove+web)*max(y,.0)
        p[2]+=.046*x*x*smooth(.423,.934,t)
        return p
    f.deck([(0,.194,.117,.128,.057),(0,.103,.127,.276,.211),
            (0,-.056,.106,.338,.282),(.004,-.179,.091,.391,.316),
            (.008,-.268,.169,.404,.381),(.023,-.36,.258,.412,.421),
            (.013,-.444,.309,.403,.393),(.004,-.501,.32,.402,.249),
            (.005,-.563,.376,.383,.033)],
            pattern,1,scallop,shape=.787,count=((33,32),(16,18),(9,10)))
    for s in (-1.,1.):
        for j in range(3):
            z=-.03-.093*j
            horn(f,sway([(.134,.115+.019*j,z+.096,.104,.079),
                    (.254,.123+.021*j,z,.116,.087),
                    (.326+.034*j,.11+.04*j,z-.091,.081,.091),
                    (.397+.026*j,.116+.057*j,z-.209,.057,.041),
                    (.429+.034*j,.161+.071*j,z-.264,.009,.007)],s),
                    s*.414+j*.673,rows=(19,8,5),sides=(11,7,4))


def ear(f,kind,tall=False,attachment=False):
    # Profiles of the helical rim, with a folded base, thinner tip and
    # broad cupped scapha. Lobes, antihelix and velvety hairs are separate
    # islands so they can be edited without retopologising the auricle.
    styles={
        'point':[(.137,.057,-.081,.051,.044),(.209,.13,-.128,.094,.047),
            (.265,.201,-.196,.119,.05),(.308,.284,-.257,.118,.037),
            (.347,.373,-.321,.106,.031),(.371,.468,-.391,.084,.028),
            (.407,.55,-.493,.064,.02),(.452,.627,-.566,.033,.011),
            (.466,.684,-.649,.003,.002)],
        'round':[(.149,.074,-.088,.056,.046),(.207,.163,-.143,.086,.05),
            (.276,.236,-.174,.124,.044),(.33,.304,-.217,.134,.047),
            (.358,.376,-.264,.146,.046),(.379,.467,-.317,.123,.034),
            (.398,.518,-.376,.093,.031),(.403,.553,-.431,.049,.018),
            (.401,.571,-.459,.007,.004)],
        'swept':[(.136,.068,-.057,.057,.049),(.191,.137,-.139,.093,.059),
            (.216,.194,-.216,.123,.044),(.293,.256,-.327,.127,.041),
            (.342,.281,-.469,.119,.031),(.361,.308,-.593,.091,.027),
            (.379,.346,-.706,.061,.021),(.421,.391,-.809,.039,.016),
            (.469,.421,-.897,.003,.002)]}
    for s in ([1.] if attachment else [-1.,1.]):
        c=sway(styles[kind],s,x_splay=-.022)
        ear_root=vec(.226*s,.16,-.166)
        if not tall:
            c[:,:3]=ear_root+(c[:,:3]-ear_root)*np.array([.821,.533,.777])
            c[:,3:]*=[.924,.887]
        if attachment:
            c[:,:3]=(c[:,:3]-ear_root)*np.array([.721,1.296,.419])
        flick=lambda t,a:(1.,4. if s<0 else 5.,smooth(.043,.397,t)) if not attachment else (0.,0.,.0)
        def point(t,h,k):
            p=spline(c,t)
            d=unit(spline(c,t+.001)[:3]-spline(c,t-.001)[:3])
            ref=vec(.492*s, .753 if kind=='swept' else .372,.941)
            across=unit(np.cross(d,ref))
            front=unit(np.cross(across,d))
            if s<.0:across*=-1.
            fold=smooth(.011,.314,t)*(1.-smooth(.861,1.,t))
            outer=abs(h)
            rim=bell((outer-.887)*10.527)
            channel=bell((h+.633)*11.317)+bell((h-.748)*13.36)
            concha=bell((t-.438)*6.321)*bell((h-.126)*1.667)
            inner=.041*rim-.013*channel-.024*concha
            relief=fold*(.081*h*h+inner*max(k,.0)+.019*h-.044)
            waves=1.+fold*(.038*cos(24.641*t+h*2.067)+.012*cos(t*82.317+5.317*h+1.378*s))
            p0=p[:3]+p[3]*h*waves*across+(p[4]*power(k,.816)+relief)*front
            n=unit(across*h+front*k)
            inner_colour=lerp(BLOOD,FLESH,.427+.216*h+.313*t)
            inner_colour=lerp(inner_colour,FOLLICLE,.654*concha)
            tone=lerp(NECK,UMBER,smooth(.686,.987,t))
            dye=lerp(tone,inner_colour,smooth(.094,.591,k)*(.191+.569*fold))
            dye=lerp(dye,SILK,rim*(.273+.162*fold))
            return p0,n,dye*(.949+.097*waves-.139*channel),flick(t,h),.051
        def shell(t,a):
            return point(t,sin(tau*a),cos(tau*a))
        f.grid3(((36,34),(18,18),(9,10)),shell)
        for j in range(2 if f.level!=2 else 1):
            verts=[]
            for i in range(11):
                a=i/10.
                t=.096+a*(.471 if j else .379)
                h=(-.273-.421*a+.127*sin(a*6.13)) if j==1 else (.622-.414*sin((a+.19)*pi))
                p,n,*_=point(t,h,sqrt(1-h*h))
                q=p-.0014*n
                width=(.017 if j else .023)*(1.-.912*a**1.867)
                verts.append((*q,width,.747*width))
            f.tube(verts,lambda t,a,x,y:lerp(FLESH,SILK,.152+.613*t),
                   lambda t,a:flick(.096+.41*t,a),sides=(8,5,4),rows=(12,7,4),up=RIGHT,shine=.049)
        # The tiny hairs are seeded in the inside rim and lean towards the
        # tip, with an irregular fringe on the shadowed half of the ear.
        count=f.lod(47,14,0)
        for j in range(count):
            q=j*31.474+s*1.114
            t=.213+.671*(j+.412*sin(q))/max(1,count)
            h=(.71 if j%3 else -.786)+.133*cos(1.344*q)
            if j%6==0:h*=.512
            p,n,*_=point(t,h,sqrt(1-h*h))
            d=unit(spline(c,t+.02)[:3]-spline(c,t-.02)[:3])
            pull=unit(n+.471*d-.417*h*RIGHT)
            length=(.051+.017*cos(q))*(1. if tall else .834)
            strand=(.0041+.0014*cos(q*2.511))*(1 if not f.level else 1.539)
            f.tube([(*(p-.007*n),strand),(*(p+.47*length*pull),.853*strand),
                    (*(p+(pull+.372*d)*length),.00035)],
                lambda t,a,x,y:lerp(UMBER,SILK,t),lambda z,a:flick(t,a),
                sides=(4,3,3),rows=(3,2,2),up=RIGHT,shine=.029)


def heavy(f):
    horn(f,[(0,-.124,.013,.111,.132),(0,.014,-.028,.154,.167),
        (.008,.141,-.071,.133,.137),(.019,.263,-.114,.102,.119),
        (.008,.392,-.147,.089,.106),(-.017,.509,-.156,.074,.084),
        (-.026,.613,-.153,.056,.049),(-.017,.709,-.168,.03,.024),
        (.001,.763,-.206,.003,.004)],1.839,0)


def curl(f):
    horn(f,[(0,-.171,.041,.146,.087),(.076,.021,-.031,.161,.129),(.154,.233,-.129,.161,.106),
        (.237,.424,-.332,.146,.153),(.24,.487,-.541,.142,.134),
        (.268,.443,-.654,.131,.126),(.314,.299,-.73,.114,.103),
        (.416,.198,-.682,.104,.094),(.468,.153,-.529,.089,.078),
        (.499,.229,-.331,.079,.071),(.461,.414,-.213,.063,.06),(.425,.604,-.232,.047,.063),
        (.399,.699,-.298,.027,.041),(.366,.787,-.311,.018,.021),
        (.339,.849,-.311,.004,.005)],.631,0,rows=(94,41,23),sides=(22,12,7))


def branch(f):
    horn(f,[(.0,-.158,-.021,.117,.097),(.027,.063,-.041,.136,.126),
        (.064,.21,-.053,.115,.105),(.146,.419,-.047,.086,.093),
        (.211,.671,-.069,.074,.079),(.206,.852,-.118,.076,.064),
        (.229,1.054,-.217,.043,.052),(.261,1.219,-.26,.027,.031),(.256,1.319,-.234,.004,.005)],
        .832,0,tine=True,rows=(51,22,11),sides=(17,10,6))
    tine(f,[(.194,.561,-.052,.071,.057),(.201,.647,-.104,.082,.086),
        (.181,.724,-.267,.061,.06),(.197,.789,-.461,.049,.047),
        (.238,.936,-.644,.03,.033),(.267,.975,-.802,.004,.005)],1.49,0)
    tine(f,[(.207,.687,-.071,.049,.049),(.222,.802,-.024,.069,.053),
        (.26,.977,.037,.042,.053),(.276,1.101,.121,.021,.026),
        (.266,1.213,.181,.004,.005)],.828,0)
    tine(f,[(.091,.309,-.058,.047,.036),(.097,.41,.032,.046,.05),
        (.054,.571,.124,.029,.036),(-.017,.727,.138,.004,.005)],1.139,0)
    tine(f,[(.202,.795,-.445,.047,.036),(.168,.861,-.467,.041,.049),
        (.123,.954,-.474,.019,.026),(.037,1.057,-.531,.004,.004)],1.571,0)
    if f.level<2:
        tine(f,[(.198,.781,-.119,.041,.026),(.136,.858,-.137,.042,.038),
            (.079,.97,-.142,.018,.023),(.057,1.111,-.106,.003,.003)],1.497,0)


def spines(f):
    for j in range(3):
        b=(j-1)*.152
        r=1. if j==1 else .84 if j==0 else .646
        x=(j-1)*.041
        horn(f,[(x,-.133,b,.097*r,.067*r),(x,.031,b-.036,.126*r,.107*r),
            (x-.014,.124*r,b-.114,.089*r,.088*r),(x-.032,.219*r,b-.204,.061*r,.069*r),
            (x-.029,.321*r,b-.263,.048*r,.049*r),(x-.034,.394*r,b-.243,.023*r,.03*r),
            (x-.039,.472*r,b-.205,.004,.004)],j*.614,0,rows=(29,13,6),sides=(15,8,5))


def tuft(f,stiff=False):
    # Three staggered sheaves shade a smaller, splayed fleece at the base.
    # Guard hairs reach beyond the larger bundles. All anchor in the hide
    # and lean into the airflow above the shafts.
    count=f.lod(54,31,14) if not stiff else f.lod(41,19,11)
    for i in range(count):
        a=i*2.39731
        x,z=sin(a),cos(a)
        ring=sqrt((i+.17)/count)
        seed=3.3691*i
        out=vec(x,0,z)
        swing=vec(z,0,-x)
        start=out*(.046+.116*ring)+vec(-.006,-.064,-.019)
        height=(.552 if stiff else .341)*(1.-ring*.342)*(.923+.138*cos(7.333*seed))
        end=start+height*UP+out*(.047+.036*ring)+.028*cos(seed)*swing
        end+=NOSE*(-.291+.071*ring if stiff else -.035-.024*ring)
        if i==0:
            end=vec(-.056,.511,-.364) if stiff else vec(-.002,.331,-.009)
        if i==1:
            end=vec(.073,.476,-.291) if stiff else vec(.063,.304,-.037)
        root=lerp(start,end,.232)+.012*UP
        mid=lerp(root,end,.497)+.045*UP-.019*out
        crest=lerp(mid,end,.481)+.013*UP+.017*sin(seed)*swing
        span=(.032 if stiff else .047)*(.936+.196*sin(seed))*f.lod(1.,1.153,1.286)
        if i%4==3:span*=.491
        c=[(*start,span*.839,span*.619),(*root,span,span*.731),(*mid,.767*span,.557*span),
            (*crest,span*.362,span*.202),(*end,.00077,.00051)]
        def pigment(t,a,x,y):
            edge=TIP if i%4 else SILK
            base=lerp(HIDE,UMBER,.491+.271*sin(seed))
            dye=lerp(base,edge,smooth(.221,.876,t)*(.767+.205*cos(7.419*seed)))
            dry=smooth(.797,.982,t)*(.61 if stiff else .378)
            return lerp(dye,IVORY,dry)*(.833+.118*y+.097*sin(12.717*a+.471*t+seed))
        f.tube(c,pigment,0,rows=(9,6,4),sides=(6,5,4),up=swing,power_shape=.766,shine=.064)
        if f.level or stiff and i%2:continue
        for k in range(1 if stiff else 2):
            edge=(.67 if not k else -.87)*span*swing
            p2=mid+.831*edge
            p3=crest+1.24*edge-.009*UP
            p4=end+1.257*edge+.018*out+UP*.013
            f.tube([(*root,.007),(*p2,.0063),(*p3,.0034),(*p4,.00034)],
                pigment,0,rows=(5,3,2),sides=(3,3,3),up=swing,shine=.041)


def vane(f,curve,seed,bone=0,narrow=1.,crest=False):
    # Feather barb roots line up along the hollow rachis. Opposing vanes
    # point towards the distal end, with slits in the longest barbs.
    c=np.asarray(curve,dtype=float)
    rows,sides=((31,14),(14,10),(8,6))[f.level]
    if crest:rows=max(6,int(rows*.79))
    stations=[]
    for j in range(rows+1):
        t=j/rows
        p=spline(c,t)
        tip=unit(spline(c,t+.001)[:3]-spline(c,t-.001)[:3])
        lateral=unit(RIGHT-tip*tip[0])
        normal=unit(np.cross(tip,lateral))
        stations.append((p[:3],narrow*p[3],tip,lateral,normal))
    def dye(t,a,x,y):
        spot=bell((t-.773)*9.917)
        streak=.129*cos(79.424*t+3.07*seed)
        outer=lerp(UMBER,TIP,.321+.284*spot+.221*cos(6.28*t))
        base=lerp(FOLLICLE,outer,smooth(.014,.478,t))
        return lerp(base,SILK,.246*spot+.114*smooth(.453,.97,t)+.142*max(.0,y))*(.933+streak)
    def barb(t,a):
        center,r,d,across,n=stations[round(t*rows)]
        x,y=sin(tau*a),cos(tau*a)
        cut=smooth(.141,.46,t)*(.5+.5*cos(51.826*t+3.217*seed+1.597*x))**8
        lateral=x*r*(1.-.197*cut*x*x)
        spine=.006*(1.-.83*t)
        bow=.126*x*x
        rise=(.127*y+.146*abs(x)+.243*bow)*r+spine*y
        p=center+lateral*across+(abs(lateral)*.706)*d+n*rise
        return p,(y*n+.396*x*across),dye(t,a,x,y),head(bone),.061
    first=len(f.points)
    f.grid(rows,sides,barb)
    for i in range(first,len(f.points)):
        t,a,_=f.uv[i]
        f.motion[i]=(bone,bone,max(.0,min(1.,t)),2.+sin(tau*a))
    q=[(*p[:3],.0141*(1.-.949*i/(len(c)-1))) for i,p in enumerate(c)]
    f.tube(q,lambda t,a,x,y:lerp(BRONZE,SILK,.841*t)*(.916+.066*x),bone,
        rows=(17,9,6),sides=(6,4,4),up=RIGHT,shine=.094)
    count=f.lod(18 if not crest else 7,7 if not crest else 0,0)
    for j in range(count):
        q=(j+.38)/count
        t=.157+q*.773
        p,w,d,across,n=stations[round(t*rows)]
        side=(-1. if j%2 else 1.)
        edge=p+w*(.817*across*side+d*.527+n*.157)
        end=p+w*(side*(1.029+.173*cos(j*6.789))*across+d*(.871+.083*cos(seed*5.477+j))+.193*n)
        roots=[(*(p+w*(.37*side*across+.376*d)),.005),(*edge,.0037),(*end,.00041)]
        f.tube(roots,lambda a,b,x,y:dye(t,b,x,y),bone,rows=(3,2,2),sides=(3,3,3),up=n,shine=.041)


def plume(f,single=False):
    c=[(.0,-.083,.0,.009),(.0,.03,-.019,.02),(.017,.182,-.066,.063),(.026,.317,-.108,.084),
        (.017,.463,-.183,.086),(.008,.583,-.238,.054),(.011,.681,-.259,.004)]
    if single:
        vane(f,c,2.13)
        return
    curve=[(.0,-.083,.0,.009),(.016,.037,-.024,.019),(.031,.192,-.081,.072),(.051,.338,-.153,.076),
        (.057,.483,-.224,.07),(.034,.639,-.331,.067),(.018,.747,-.382,.044),(.0,.849,-.374,.004)]
    vane(f,curve,.631)
    for i in ([-1,1] if f.level else [-2,-1,1,2]):
        points=np.array(c)
        a=.53 if abs(i)>1 else .827
        points[:,2]*=1.66-.04*i
        points[:,2]-=.074*abs(i)
        points[:,1]*=a
        points[:,0]+=np.linspace(.0,.128*i,len(points))
        vane(f,points,i*1.413,.0,.731,True)


def frill(f):
    for s in [-1.,1.]:
        for j in range(5 if f.level<2 else 3):
            t=j/4.
            offset=s*.173*t
            c=[(.147,.011+.091*t,-.074,.013),(.247,.057+.073*t,-.191,.065),
                (.302,.036+.069*t,-.263,.089),(.406,-.054+.201*t,-.317-.114*t,.071),
                (.479,-.127+.22*t,-.403-.121*t,.067),
                (.529,-.197+.201*t,-.452-.214*t,.047),(.57,-.296+.221*t,-.538-.218*t,.004)]
            points=sway(c,s,x_splay=.016)
            points[:,0]+=np.linspace(0.,offset*.471,len(c))
            points[:,1]-=.107*(1.-t)*np.linspace(0.,1.,len(c))
            vane(f,points,j*1.861+s,4 if s<0 else 5,.897,True)


def mane(f):
    for j in range(f.lod(11,7,4)):
        k=j*3.186
        wrap=cos(k)
        t=j/f.lod(11,7,4)
        base=vec(.089*wrap,.184-.051*abs(wrap),-.116-.312*t)
        length=.437-.18*t+.087*sin(5.37*k)
        turn=.083*wrap
        curve=[(*base,.02),(*(base+vec(.0,.051,-.011)),.041),(*(base+vec(.019*wrap,.103,-.097)),.048),
            (*(base+vec(turn,.158,-.256)),.037),(*(base+vec(.761*turn,.174+.047*cos(k),-length)),.001)]
        vane(f,curve,1.539*j,1,.863,True)


def sensor(f):
    curve=np.array([(0,-.098,.011,.071,.051),(0,.038,-.011,.067,.061),(-.007,.182,-.046,.041,.038),
        (.02,.328,-.117,.029,.029),(.039,.464,-.145,.023,.021),(.023,.563,-.086,.021,.019),
        (.009,.628,-.023,.034,.026),(.004,.654,.044,.031,.027),(.0,.634,.133,.004,.004)])
    f.tube(curve,lambda t,a,x,y:lerp(UMBER,RUSSET,.891*t)*(.939+.096*x+.094*cos(74.34*t+.73*y)),
        0, (13,8,5),(47,22,10),up=RIGHT,shine=.056,
        detail=lambda t,a,x,y:1.+.067*cos(68.193*t+.71*y)+.037*sin(28.246*a+7.19*t))
    rows,spokes=((11,7),(8,5),(5,4))[f.level]
    for j in range(rows):
        t=.647+.324*(j+.5)/rows
        p=spline(curve,t)[:3]
        d=unit(spline(curve,t+.001)[:3]-spline(curve,t-.001)[:3])
        across=unit(np.cross(d,RIGHT))
        for k in range(spokes):
            a=tau*(k+.219*j)/spokes
            normal=RIGHT*sin(a)+across*cos(a)
            edge=.677+.114*cos(k*.867+j*3.911)+.246*bell((t-.873)*6.12)
            tip=p+(.059*normal+.021*d)*edge
            radius=.0117*edge*(1.+.113*f.level)
            shape=[(*p,radius),(*(p+.041*normal),radius*.958),(*tip,.001)]
            f.tube(shape,lambda t,a,x,y:lerp(BLOOD,lerp(TIP,IVORY,.478),smooth(.141,.811,t)),
                  0,sides=(5,4,3),rows=(5,4,3),up=d,shine=.091)


def blossom(f):
    # Staggered, cupped papillae form a rosette around a central pore.
    for rank in range(3 if f.level<2 else 2):
        n=[11,9,7][rank]
        for j in range(n):
            a=tau*(j+.384*rank)/n
            axis=vec(cos(a),0.,sin(a))
            side=vec(-sin(a),0.,cos(a))
            growth=.316-.083*rank+.027*cos(16.781*j+3.661*rank)
            lift=.086+.047*rank+.016*cos(j*4.183)
            width=.084-.018*rank
            scale=1.+.094*f.level
            def petal(t,u):
                x,y=sin(u*tau),cos(u*tau)
                w=(.116+.884*max(.0,sin(pi*t**1.347))**.831)*width
                base=(.028+t*growth)+.014*x*x
                rise=-.036+lift*(2.*t-t*t)+(.013+.019*rank)*t*t*t
                r=vec(.0,rise,.0)+axis*base+side*(x*w+.021*t*sin(4.61*t+1.863*j))
                fin=.012*(1.-.71*t)*scale
                r[1]+=y*fin+.21*x*x*w+.011*cos(6.731*t+j)*w
                dye=lerp(UMBER,lerp(TIP,RUSSET,.261*rank),smooth(.046,.711,t))
                dye=lerp(dye,SILK,.63*smooth(.791,.997,t))
                return r,y*UP+x*side,dye*(.868+.114*cos(17.39*x+.846*j)),head(0),.067
            f.grid3(((12,9),(8,6),(4,4)),petal)
    for j in range(f.lod(11,7,4)):
        a=j*2.394
        p=vec(.052*cos(a),.0,.052*sin(a))
        stem=[(*p,.021),(*(p+UP*.124),.023),(*(p*.78+UP*(.186+.013*cos(j*7.67))),.009)]
        f.tube(stem,lambda t,a,x,y:lerp(BLOOD,BRASS,.978*t),0,
            sides=(5,4,3),rows=(5,4,3),up=RIGHT,shine=.121)


LIBRARY={'crest_horn':trident,'crest_antlers':rack,'crest_cap':hood,'crest_frills':frill,'nape':mane,
 'horns':heavy,'ram':curl,'branch':branch,'spikes':spines,
 'tufts':tuft,'bristles':lambda f:tuft(f,True),'feather':lambda f:plume(f,True),'plumes':plume,
 'feelers':sensor,'flowers':blossom,'earfin':lambda f:ear(f,'point',True,True)}
for kind in ['round','point','swept']:
    for tall in [False,True]:
        LIBRARY['ears_'+('tall_' if tall else 'short_')+kind]=lambda f,k=kind,v=tall:ear(f,k,v)


def run():
    if not bpy.app.background:raise RuntimeError('Background Blender instance required')
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    sc=bpy.context.scene
    sc.name='Regalia • horn, pinna and sensory structures'
    OUT.mkdir(parents=True,exist_ok=True)
    material=pigment_material('Keratin and pigment',.591)
    for level,tag in enumerate(('Sculpt','Field','Long shot')):
        group=bpy.data.collections.new(tag)
        sc.collection.children.link(group)
        for i,(label,fun) in enumerate(LIBRARY.items()):
            skin=Skin('regalia_'+label,level)
            fun(skin)
            skin.materialize(group,(i%6*1.948,i//6*1.889,.0),material)
        if level:
            group.hide_render=True
            group.hide_viewport=True
    bpy.data.texts.new('Export Display Organs.py').write("""import bpy,runpy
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
                    space.region_3d.view_distance=2.693
                    space.shading.color_type='VERTEX'
                elif space.type=='FILE_BROWSER' and space.params:
                    n=space.params.bl_rna.properties['directory'].length_max
                    space.params.directory=b' '*(n-1)
                    space.params.directory=b'//'
    bpy.ops.wm.save_as_mainfile(filepath=str(Path(__file__).with_name('Regalia.blend')),compress=True)

if __name__=='__main__':run()
