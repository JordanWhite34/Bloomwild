"""Articulated feeding and respiratory surfaces for the Starfall bestiary.

All cages use right, up and forward coordinates in the neutral skull.
Bone 1 supports the cranium, bone 3 opens the palate, 40/41 drive twin
maxillae, 42..44 the distal tip of the trunk and 45 the tongue.
"""
import math
from math import pi,sin,cos,exp,tau,sqrt
import numpy as np
from mathutils import Vector
from random import Random

skin=(.92,.022,.031)
bone=(.027,.946,.061)
dark=(.247,.023,.047)
gold=(.09,.109,.808)
middle=(.589,.193,.126)
umber=(.162,.227,.415)
muted=(.54,.02,.32)
edge=(.45,.407,.04)
pale=(.026,.54,.436)
zero=(0,0,0)
teeth=(.91,.792,.617)
gums=(.18,.053,.041)
pitch=(.025,.019,.022)
rng=Random(361915)

def forms(Brush):
    def reset():
        nonlocal b
        b=Brush()
    b=Brush()
    def shell(path,start,end,bind=1,step=3,n=16,grit=.019,shine=.0,base=zero):
        b.loft([(*p,p[-1]) if len(p)==4 else p for p in path],start,end,n,step,grit,bind,base,shine)
    def flesh(path,start=skin,end=middle,bind=1,step=3,n=16,grit=.019,shine=.0,base=zero):
        shell(path,start,end,bind,step,n,grit,shine,base)
    def drop(path,color,bind=1,shine=.023,n=10,s=3,emboss=.021):
        shell(path,zero,zero,bind,s,n,emboss,shine,color)
    def vent(x,y,z,normal,width,height,bind=1,c=skin,axis=None,angle=0):
        # A folded lip and a recessed pigmented chamber, aligned to the skin.
        outward=Vector(normal).normalized()
        ref=Vector((0,1,0)) if axis is None else Vector(axis)
        right=ref.cross(outward).normalized()
        up=outward.cross(right).normalized()
        rx=right*cos(angle)+up*sin(angle)
        ry=-right*sin(angle)+up*cos(angle)
        center=Vector((x,y,z))
        prev=[]
        count=19
        for j,(radius,depth) in enumerate(((1.236,-.591),(1.143,-.057),(.933,.283),(.846,.401),(.711,.278),(.624,.156),(.401,-.48),(.0,-.997))):
            row=[]
            for i in range(count):
                t=tau*i/count
                u,v=sin(t),cos(t)
                pt=center+radius*(rx*(width*u*(1+.17*v))+ry*height*v)+outward*(height*(depth+.053*sin(2.83*t)*radius))
                pigment=[dark,c,edge,c,middle,dark,zero,zero][j]
                row.append(b.add(pt,pigment,.19 if j<6 else .078,pitch if j>=6 else zero,bind))
            if prev:
                for i in range(count):
                    a,bb,cc,d=prev[i],prev[(i+1)%count],row[i],row[(i+1)%count]
                    b.faces.extend(((a,cc,bb),(cc,d,bb)))
            prev=row
        pt=center+outward*.12*height
        drop([(*(pt-outward*.18*height),.556*width,.411*height),(*pt,.723*width,.711*height),(*(pt+outward*.117*height),.002,.001)],pitch,bind,.157,n=12,s=1)
    def tooth(x,y,z,dx,dy,dz,w,bind=1):
        a=(x,y,z,w*1.086,w)
        b0=(x+.14*dx,y+.284*dy,z+.132*dz,w*.982,w*.871)
        c=(x+.673*dx,y+.789*dy,z+.67*dz,w*.426,w*.482)
        d=(x+dx,y+dy,z+dz,.0003,.0003)
        shell([a,b0,c,d],(.271,.07,.05),(.566,.71,.391),bind,2,9,.037,.196,(.31,.294,.246))
    def seam(path,bind=1,width=.014):
        drop([(*p,width)for p in path],(.069,.041,.041),bind,.21,8,2)
    def lower(stop=.52,w=.203,h=.116,hy=-.206):
        # Three dimensional tongue, adductors and gums extend into the throat.
        flesh([(0,-.114,-.281,.092,.097),(0,-.171,-.184,.224,.167),(0,-.233,.008,.274,.157),
          (0,-.232,.888*stop*.5,w*1.044,h),(0,hy,.77*stop,.863*w,.69*h),
          (0,hy,stop,.51*w,.428*h),(0,hy,1.046*stop,.001,.001)],middle,bone,3,n=21)
        drop([(0,-.153,-.024,.134,.053),(0,-.162,.157,w,.078),(0,-.164,stop*.86,w*.862,.045),
          (0,-.17,stop*.993,w*.48,.01)],(.117,.041,.047),3,.116,15,3)
        drop([(0,-.137,.071,.086,.029),(0,-.116,stop*.54,w*.571,.033),
          (0,-.123,stop*.791,w*.641,.029),(0,-.154,stop*.975,.01,.003)],(.543,.207,.182),45,.184,16)
    # Dorsal and lateral breathing adaptations.
    for mode in ['pit','snub','valve','leaf','tubes','high']:
        reset()
        if mode=='snub':
            flesh([(0,-.043,.422,.119,.081),(0,-.041,.602,.172,.122),(0,-.026,.691,.198,.131),
               (0,-.018,.742,.182,.122),(0,-.017,.756,.13,.093),(0,-.019,.774,.061,.048),(0,-.024,.771,.002,.004)],
               skin,muted,1,4,29,.032,.198)
            for s in (-1,1):
                vent(s*.094,-.017,.762,(s*.232,.28,1),.05,.068,1,skin,angle=-s*.374)
            seam([(0,-.129,.736),(0,-.073,.767),(0,-.014,.773)],1,.008)
        elif mode=='tubes':
            for s in (-1,1):
                flesh([(s*.047,-.044,.501,.038),(s*.112,.003,.554,.074),(s*.174,.078,.654,.049),
                   (s*.18,.137,.738,.052),(s*.183,.171,.771,.027)],skin,gold,1,4,17,.047,.112)
                vent(s*.183,.159,.761,(s*.041,.536,.791),.061,.055,1,gold)
                for q in range(4):
                    a=q*.016
                    flesh([(s*.129,.033+a,.627+a,.051),(s*.143,.045+a,.637+a,.058),(s*.162,.058+a,.647+a,.046)],dark,middle,1,2,10)
        elif mode=='high':
            for s in (-1,1):
                flesh([(s*.023,.13,.177,.017,.024),(s*.086,.125,.274,.084,.051),
                     (s*.107,.086,.355,.086,.034),(s*.103,.08,.42,.015,.021)],skin,middle,n=14,step=3)
                vent(s*.118,.117,.311,(s*.523,.733,.449),.087,.029,1,skin,(0,0,1),angle=.912*s)
        elif mode=='valve':
            for s in (-1,1):
                flesh([(s*.015,-.064,.36,.011),(s*.101,-.033,.482,.102,.064),(s*.131,-.026,.581,.084,.078),
                     (s*.101,-.053,.636,.038,.02)],skin,dark,n=13,step=3)
                vent(s*.159,.008,.528,(s*.615,.706,.347),.081,.05,1,middle,angle=.689*s)
                for j in range(4):
                    d=j*.039
                    flesh([(s*(.186-d),-.043,.522+d,.034),(s*(.202-.6*d),-.016,.507+d,.024),
                      (s*(.178-.64*d),-.013,.546+d,.006)],skin,muted,n=7,step=2)
        elif mode=='leaf':
            for s in (-1,1):
                flesh([(s*.069,-.021,.462,.046,.058),(s*.091,.044,.526,.077,.066),
                     (s*.134,.159,.558,.046,.059),(s*.242,.238,.516,.025,.042),
                     (s*.267,.296,.434,.003,.008)],middle,gold,n=21,step=4)
                flesh([(s*.113,-.078,.511,.033),(s*.154,.021,.598,.062),(s*.157,.078,.641,.034),
                     (s*.132,.154,.615,.007)],dark,edge,n=12)
                vent(s*.144,.044,.647,(s*.27,.196,.9),.046,.088,1,edge,angle=-s*.352)
        elif mode=='pit':
            # Heat-sensitive pits and folded scales inset along the rostrum.
            for s in (-1,1):
                flesh([(s*.102,-.057,.453,.016,.047),(s*.132,-.026,.573,.051,.054),
                   (s*.119,-.026,.634,.049,.045),(s*.091,-.044,.666,.018,.021)],skin,muted,n=11)
                vent(s*.14,.004,.606,(s*.67,.56,.48),.063,.029,1,skin,angle=.075)
                for j in range(5):
                    k=j/4
                    v=Vector((s*1.0,.27+k*.227,.29))
                    vent(s*(.217-.034*k),-.079+.026*k,.392+.164*k,v,.012+.003*k,.007+.006*k,c=muted)
        yield "nose_"+mode,b.data()

    # Wide articulated maxillae with inward-facing serrations.
    reset()
    lower(.412,.197,.131)
    flesh([(0,.011,.212,.089,.021),(0,.041,.296,.191,.126),(0,-.038,.392,.203,.103),
        (0,-.068,.482,.131,.092),(0,-.036,.518,.006,.006)],dark,skin,1,4,21,.088)
    for s in [-1,1]:
        joint=40 if s==-1 else 41
        flesh([(s*.174,-.028,.169,.064,.047),(s*.242,-.039,.301,.124,.129),
            (s*.319,-.024,.427,.110,.152),(s*.332,-.038,.552,.081,.121),
            (s*.239,-.074,.699,.071,.086),(s*.088,-.158,.797,.031,.061),
            (s*.026,-.186,.804,.003,.003)],dark,gold,joint,4,21,.081,.24)
        for j in range(5):
            t=j/5
            x=.294-.106*t
            tooth(x*s,-.036-.071*t,.443+.283*t,-s*.111,-.071,-.063,.039-.017*t,joint)
        for j in range(3):
            d=.063*j
            flesh([(s*(.211+d),-.041,.224+d,.028),(s*(.311+d*.61),-.064,.26+d,.033),
                (s*(.376+d*.42),-.084,.34+d,.019),(s*(.32+d*.56),-.098,.459+d,.0)],
                skin,gold,joint,3,9,.043,.144)
        flesh([(s*.108,-.183,.321,.049),(s*.134,-.226,.478,.047),(s*.206,-.267,.58,.031),
            (s*.191,-.194,.701,.021),(s*.137,-.121,.747,.002)],dark,middle,3,3,13,.039,.171)
        flesh([(s*.134,.098,.248,.023),(s*.196,.188,.377,.024),(s*.254,.251,.459,.012),
            (s*.411,.334,.524,.011),(s*.439,.322,.518,.003)],skin,gold,joint,4,9,.021,.118)
    yield "rostrum_shears",b.data()

    # Shovel-bill. Each tooth-like ridge is a soft keratinous lamella.
    reset()
    lower(.374,.24,.096)
    flesh([(0,.006,.169,.118,.054),(0,-.059,.296,.207,.128),(0,-.08,.426,.179,.078),
        (0,-.105,.649,.229,.056),(0,-.107,.821,.263,.063),(0,-.142,.935,.187,.055),
        (0,-.154,.978,.081,.039),(0,-.147,.996,.002,.002)],skin,gold,1,4,28,.021,.174)
    flesh([(0,-.223,.162,.177,.053),(0,-.238,.351,.205,.058),(0,-.214,.624,.218,.051),
        (0,-.199,.831,.249,.046),(0,-.214,.931,.178,.031),(0,-.219,.977,.01,.002)],dark,pale,3,4,25,.019,.13)
    for s in [-1,1]:
        arc=[]
        for j in range(22):
            t=j/22
            x=s*(.178+.073*sin(t*2.)-.05*(1-t)*t)
            y=-.169-.018*t
            z=.43+.467*t
            arc.append((x,y,z))
            flesh([(x*.947,y+.007,z-.007,.008),(x,y-.014,z,.011),(x*.963,y-.037,z+.002,.002)],dark,edge,1,1,6)
        seam(arc,1,.012)
        flesh([(s*.146,.033,.293,.016),(s*.163,-.011,.396,.021),
          (s*.193,-.076,.617,.012),(s*.211,-.089,.801,.004)],skin,gold,1,3,10,.032,.231)
    yield "rostrum_sieve",b.data()

    # Hooked crushing beak with a deep lower plate and bright bevel.
    reset()
    lower(.471,.204,.117)
    flesh([(0,.004,.14,.147,.101),(0,.033,.283,.221,.194),(0,.036,.472,.197,.221),
        (0,.001,.622,.124,.183),(0,-.123,.749,.072,.133),(0,-.268,.754,.038,.064),
        (0,-.322,.692,.002,.006)],dark,gold,1,5,27,.027,.2)
    flesh([(0,-.201,.11,.17,.083),(0,-.229,.326,.203,.127),(0,-.25,.459,.194,.124),
        (0,-.197,.599,.117,.073),(0,-.158,.647,.008,.011)],skin,umber,3,4,21,.019,.167)
    for s in (-1,1):
        seam([(s*.199,-.149,.273),(s*.197,-.162,.407),(s*.153,-.133,.547),(s*.111,-.144,.634)],width=.015)
        for q in range(4):
            t=q*.031
            flesh([(s*.181,-.143+t,.365,.004),(s*(.197-t*.016),-.069+t,.459,.011),
                (s*.127,-.024+t,.605,.009),(s*.063,-.063+t,.704,.003)],umber,gold,1,3,7,.032,.237)
    yield "rostrum_nut",b.data()

    # Narrow predatory upper bill. The cutting edge projects over a segmented
    # lower mandible. The axes match the palate and tongue in the other jaws.
    reset()
    lower(.469,.193,.107)
    flesh([(0,.027,.064,.131,.114),(0,.016,.219,.234,.154),
        (0,.018,.361,.232,.18),(0,.034,.528,.187,.161),
        (0,.017,.664,.146,.137),(0,-.053,.789,.087,.106),
        (0,-.158,.836,.048,.057),(0,-.245,.827,.016,.036),
        (0,-.291,.801,.0006,.002)],middle,dark,1,6,24,.014,.229)
    for s in (-1,1):
        flesh([(s*.076,-.119,.194,.078,.043),(s*.161,-.133,.312,.083,.041),
              (s*.162,-.112,.476,.068,.023),(s*.144,-.094,.571,.044,.019),
              (s*.128,-.121,.654,.033,.022),(s*.083,-.113,.716,.029,.016),
              (s*.017,-.176,.829,.009,.004)],bone,muted,1,5,11,.023,.141)
        flesh([(s*.031,.119,.183,.067,.028),(s*.063,.138,.295,.104,.041),
              (s*.063,.156,.394,.081,.047),(s*.031,.165,.51,.051,.033),
              (s*.011,.147,.635,.003,.007)],skin,gold,1,5,14,.021,.171)
        seam([(s*.191,-.134,.288),(s*.179,-.128,.41),(s*.132,-.113,.562),
             (s*.101,-.133,.679),(s*.051,-.128,.744)],width=.014)
    flesh([(0,-.198,.072,.141,.064),(0,-.23,.239,.232,.111),
          (0,-.22,.37,.218,.118),(0,-.183,.487,.18,.091),
          (0,-.143,.666,.123,.059),(0,-.134,.736,.022,.021),
          (0,-.143,.761,.001,.001)],bone,dark,3,4,21,.031,.173)
    drop([(0,-.156,.232,.149,.025),(0,-.131,.563,.132,.021),
         (0,-.115,.692,.038,.012)],gums,45,.239,12)
    yield "rostrum_beak",b.data()

    # Lance bill with a raised culmen and an offset spear tip.
    reset()
    lower(.41,.19,.118)
    flesh([(0,.058,.189,.108,.103),(0,.017,.33,.196,.154),(0,-.047,.527,.117,.089),
        (0,-.074,.763,.069,.043),(0,-.101,1.143,.036,.047),(0,-.124,1.344,.012,.044),
        (0,-.142,1.432,.003,.004)],skin,pale,1,4,15,.019,.094)
    flesh([(0,-.184,.177,.131,.07),(0,-.19,.354,.179,.092),(0,-.141,.498,.129,.054),
        (0,-.153,.769,.076,.052),(0,-.162,1.116,.051,.03),(0,-.159,1.309,.013,.011),
        (0,-.158,1.397,.001,.002)],dark,gold,3,4,15,.014,.189)
    for s in (-1,1):
        seam([(s*.212,-.139,.273),(s*.165,-.138,.393),(s*.096,-.117,.651),
            (s*.066,-.141,.872),(s*.039,-.148,1.12),(s*.014,-.152,1.381)],1,.008)
    yield "rostrum_pick",b.data()


    # A prehensile trunk, from the frontal vault to two tactile lobes.
    reset()
    lower(.468,.223,.127)
    def trunk(t):
        return (0,.036+.079*cos(pi*t)-.632*t*t,.263+.573*sin(1.874*t)+.074*t,
                .062+.137*(1-t)**2+.033*exp(-((t-.941)*14)**2))
    path=[]
    for j in range(37):
        t=j/36
        x,y,z,w=trunk(t)
        w*=1+.046*cos(20*pi*t)
        path.append((x,y,z,w,w*1.08))
    flesh(path,skin,muted,1,2,23,.043,.207)
    for j in range(18):
        t=.143+j*.044
        x,y,z,w=trunk(t)
        d=t+.006
        p=[]
        axis=Vector(trunk(t+.001)[:3])-Vector(trunk(t-.001)[:3])
        v=axis.normalized().cross(Vector((1,0,0)))
        for i in range(8):
            a=(i/7-.5)*3.436
            u=1.08*w*cos(a)
            p.append((x+1.012*w*sin(a),y+v.y*u,z+v.z*u,.002+.0056*cos(a)))
        flesh(p,skin,middle,1,2,6,0,.134)
    x,y,z,w=trunk(1.)
    for s in [-1,1]:
        flesh([(s*.026,y+.046,z,.036),(s*.041,y-.021,z,.058),
            (s*.066,y-.064,z+.011,.035),(s*.091,y-.112,z+.061,.006)],muted,edge,n=12)
        vent(s*.034,y-.066,z+.011,(s*.17,-.97,.16),.029,.037,1,muted,(0,0,1))
    # Bind along the curve instead of along the local world axes.
    for j,vert in enumerate(b.verts):
        if vert[10]!=1:continue
        q=list(vert)
        y=q[1];z=q[2]
        t=max(0,min(1,.711*(z-.364)+.932*(.07-y)))
        index=[1,42,43,44]
        v=min(t*3.625,2.999)
        i=int(v)
        a=v-i
        q[10:13]=[index[i],index[i+1],a*a*(3.-2.*a)]
        b.verts[j]=tuple(q)
    for s in [-1,1]:
        flesh([(s*.171,-.104,.206,.076),(s*.186,-.157,.333,.081),
           (s*.194,-.223,.461,.051),(s*.239,-.311,.677,.033),
           (s*.312,-.381,.758,.016),(s*.371,-.39,.794,.003)],middle,bone,n=14,step=4,grit=.021,shine=.171)
    yield "rostrum_sip",b.data()

    # Radial rasp and cilia with a recessed mouth. The two halves dilate.
    reset()
    lower(.376,.214,.114)
    shell([(0,-.082,.209,.174,.149),(0,-.077,.341,.246,.231),(0,-.076,.449,.244,.211),
       (0,-.072,.456,.176,.15),(0,-.061,.461,.066,.037),(0,-.071,.464,.001,.001)],
       dark,zero,1,4,30,.051,.177,(.053,.026,.05))
    for j in range(22):
        a=tau*j/22
        v=cos(a);u=sin(a)
        radius=.247+.027*cos(a*6)
        bind=40 if u<0 else 41
        p=[]
        for q,(r,z,w) in enumerate([(1.01,.291,.043),(1.063,.411,.073),(1.09,.544,.048),
              (.991,.591,.037),(.871,.573,.022),(.812,.526,.006)]):
            p.append((u*r*radius,-.076+v*r*radius*.932,z+.021*sin(a*9),w))
        flesh(p,skin,gold,bind,3,12,.043,.211)
        tooth(u*.212,-.076+v*.204,.544,-u*.084,-v*.084,-.029,.021,bind)
        tooth(u*.153,-.076+v*.154,.479,-u*.091,-v*.082,.041,.017,bind)
        if j%2==0:
            flesh([(u*.211,-.071+v*.211,.357,.016),(u*.323,-.077+v*.306,.511,.023),
               (u*.381,-.079+v*.41,.477,.009),(u*.394,-.115+v*.438,.355,.003)],skin,pale,bind,4,9,.016,.175)
    yield "rostrum_borer",b.data()

    # Cranial keel, high nasal valves and two interdigitating rows of teeth.
    reset()
    lower(.42,.229,.111)
    flesh([(0,-.011,.182,.12,.126),(0,-.035,.308,.242,.149),
       (0,-.061,.534,.206,.113),(0,-.086,.739,.169,.109),(0,-.089,.876,.158,.084),
       (0,-.097,.966,.093,.054),(0,-.106,.989,.002,.005)],skin,muted,n=25,step=4,grit=.04)
    flesh([(0,-.231,.131,.16,.071),(0,-.247,.346,.237,.089),(0,-.251,.567,.213,.053),
       (0,-.228,.767,.166,.071),(0,-.21,.895,.158,.046),(0,-.201,.964,.007,.011)],middle,bone,3,4,20,.023)
    drop([(0,-.183,.257,.217,.043),(0,-.194,.495,.208,.043),(0,-.163,.733,.166,.056),
       (0,-.164,.887,.156,.06),(0,-.166,.964,.032,.024)],(.118,.069,.044),3,.121,21)
    drop([(0,-.162,.148,.089,.026),(0,-.145,.394,.141,.048),
       (0,-.139,.732,.113,.034),(0,-.168,.921,.016,.006)],(.396,.138,.132),45,.233,18)
    for s in (-1,1):
        vent(s*.094,-.011,.868,(s*.71,.744,.397),.069,.024,c=dark,angle=.224*s)
        seam([(s*.247,-.144,.241),(s*.229,-.147,.36),(s*.201,-.158,.528),
            (s*.169,-.166,.7),(s*.146,-.126,.902),(s*.061,-.115,.966)],width=.021)
        for j in range(14):
            t=j/14
            x=(.23-.098*t+.011*sin(9*t))*s
            y=-.136-.029*sin(t*3.25)
            z=.28+.681*t
            length=.07+.066*(j in (2,3,9,12))+rng.uniform(-.021,.028)
            tooth(x,y,z,.019*s,-length,-.026,.022)
            tooth(x-.005*s,y-.109,z+.029,.016*s,length*.74,-.036,.017,3)
            x=(.187-.128*t)*s
            y=.046-.094*t+.024*cos(3*t)
            z=.235+.626*t
            flesh([(x,y,z-.041,.014),(x,y+.036,z-.03,.042),(x,y+.034,z+.01,.033),
                (x,y-.007,z+.057,.003)],skin,muted,n=9,step=2,grit=.04)
    yield "rostrum_croc",b.data()

    # Amphibian lip shield with mobile barbels and exposed gill rakers.
    reset()
    lower(.447,.277,.164)
    flesh([(0,.012,.124,.17,.049),(0,-.037,.266,.314,.147),(0,-.054,.423,.356,.144),
       (0,-.092,.586,.324,.083),(0,-.141,.672,.216,.052),(0,-.138,.69,.022,.032)],
       skin,muted,n=31,step=4,grit=.023)
    flesh([(0,-.226,.193,.251,.099),(0,-.274,.389,.343,.146),(0,-.302,.53,.309,.122),
       (0,-.264,.684,.183,.052),(0,-.239,.746,.058,.032),(0,-.234,.753,.003,.004)],skin,edge,3,4,23)
    drop([(0,-.209,.201,.182,.061),(0,-.193,.399,.339,.056),(0,-.187,.601,.302,.051),
       (0,-.206,.704,.132,.031),(0,-.21,.726,.049,.007)],(.098,.053,.057),3,.137,24)
    for s in [-1,1]:
        for j in range(9):
            t=j/9
            x=s*(.318+.052*sin(t*4)-.107*t)
            y=-.115-.034*t
            z=.299+.391*t
            flesh([(x,y-.034,z,.017),(x+s*.052,y-.021,z-.061,.036),
              (x+s*.057,y-.156,z-.083,.027),(x+s*.038,y-.242,z-.071,.003)],skin,pale,1,3,8,.029,.112)
        for j in range(4):
            base=.223+.092*j
            length=1.-j*.126
            flesh([(s*base*.88,-.126,.646-.064*j,.023),(s*base,-.114,.699-.069*j,.029),
              (s*(base+.142*length),-.064-.07*j,.879-.075*j,.027),
              (s*(base+.34*length),-.117-.126*j,.929-.149*j,.021),
              (s*(base+.44*length),-.334-.17*j,.931-.177*j,.013),
              (s*(base+.51*length),-.442-.174*j,.926-.187*j,.002)],muted,gold,40 if s<0 else 41,4,10,.01,.243)
    yield "rostrum_raker",b.data()

    # Nictitating rims for auxiliary eyes.
    reset()
    for s in (-1,1):
        for j in range(3):
            width=[.067,.047,.024][j];height=[.053,.031,.022][j]
            x=s*(.343+j*.009)
            y=.172
            z=-.104+j*.013
            profile=[(x,y,z-.022,width*.319,height*.66),(x+.013*s,y,z,width,height),
                (x+.026*s,y,z+.041,width*.431,height*.779),(x+.027*s,y,z+.051,.002,.004)]
            shell(profile,*( [(dark,muted),(muted,gold),(zero,zero)][j]),1 if j==0 else 2,3,15,.01,.20 if j<2 else .291,pitch)
    yield "rostrum_satellite",b.data()

