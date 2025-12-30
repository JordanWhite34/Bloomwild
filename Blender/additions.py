"""Freely positionable anatomy. Components use +Y away from the attachment.
Joint channels 0..3 drive independent limbs, mandibles and flexible tissue.
"""
import numpy as np, math, random
from math import sin,cos,pi,tau,sqrt,exp
from mathutils import Vector

def inventory(Brush):
    rng=random.Random(783548)
    skin=(.843,.027,.056)
    dark=(.304,.016,.097)
    glow=(.139,.143,.766)
    horn=(.092,.852,.067)
    fat=(.474,.451,.068)
    null=(0.,0.,0.)
    def coat(b,p,col=skin,tip=dark,bone=0,grain=.051,n=14,step=4,base=null,shine=0):
        b.loft(p,col,tip,n,step,grain,bone,base,shine)
    def orb(b,where,r,colors=(skin,fat),bone=0,base=null,n=18,s=12,shine=0,grain=0):
        x,y,z=where
        p=[]
        for j in range(s+1):
            t=pi*(j/s-.5)
            p.append((x,y+r[1]*sin(t),z,r[0]*cos(t),r[2]*cos(t)))
        coat(b,p,*colors,bone,grain,n,1,base,shine)
    def talon(b,x,y,z,k=1,bone=0,forward=1,dx=.0):
        profile=[(x+dx*t,y+k*v,z+k*w*forward,k*a,k*c) for v,w,a,c,t in
              [(-.045,-.023,.039,.034,0),(.037,.009,.061,.047,.11),(.129,.056,.049,.037,.29),(.218,.141,.036,.027,.56),(.244,.211,.017,.012,.83),(.245,.267,0,0,1)]]
        coat(b,profile,(.29,.04,.057),(.137,.79,.087),bone,.074,14,4,shine=.11)
    def joint(b,start,end,lo,hi,index):
        for j in range(start,end):
            row=list(b.verts[j])
            t=max(0,min(1,(row[1]-lo)/(hi-lo)))
            row[10:13]=[index,index+1,t*t*(3-2*t)]
            b.verts[j]=tuple(row)
    def leg(b,arm=False):
        # Continuous contours across shoulder, elbow, hock, palm.
        profile=[(0,-.171,-.028,.061,.084),(-.011,-.048,-.017,.183,.218),(.021,.083,.027,.211,.224),
         (.047,.219,.077,.189,.201),(.077,.333,.144,.142,.156),(.086,.425,.167,.109,.133),
         (.093,.473,.166,.108,.107),(.099,.536,.116,.097,.097),(.114,.612,.032,.101,.11),
         (.124,.727,-.092,.072,.072),(.125,.793,-.151,.069,.061),(.127,.847,-.171,.076,.078),
         (.121,.898,-.149,.061,.071),(.105,1.026,-.072,.061,.065),(.092,1.103,.004,.081,.083),
         (.082,1.146,.052,.084,.094),(.073,1.182,.086,.03,.057)]
        if arm:
            profile=[(x,y,z,w*.73,d*.811)for x,y,z,w,d in profile]
        coat(b,profile,skin,dark,grain=.044,n=19,step=4)
        for j,v in enumerate(b.verts):
            row=list(v)
            y=v[1]
            t=max(0,min(1,sin((y+.16)*pi)*.17+.09*cos(y*31.017)))
            row[6:9]=np.array(row[6:9])*(1-t)+np.array(glow)*t
            b.verts[j]=tuple(row)
        for j in [-1,1]:
            x=j*.087
            coat(b,[(x*.77,.213,.114,.055),(x+.047,.289,.141,.048),(x+.069,.342,.146,.031),(x+.096,.447,.161,0)],dark,glow,grain=.034,n=11)
        # Raised spur on the outward facing hock.
        coat(b,[(.135,.759,-.114,.049),(.167,.822,-.201,.046),(.209,.868,-.274,.023),(.241,.879,-.337,0)],dark,horn,bone=1,n=11)
        for i,row in enumerate(b.verts):
            y=row[1]
            if y<=.65:joint(b,i,i+1,.376,.556,0)
            elif y<=1.009:joint(b,i,i+1,.759,.912,1)
            else:joint(b,i,i+1,1.068,1.182,2)
        orb(b,(.082,1.16,.059),(.143,.086,.126),(dark,skin),3)
        if arm:
            for j in [-1,1]:
                coat(b,[(.087,1.116,.038,.067),(.093+j*.081,1.206,.049,.079),(.093+j*.104,1.314,.063,.058),(.093+j*.108,1.397,.106,.046),(.093+j*.097,1.473,.155,.033)],skin,glow,3)
                coat(b,[(.093+j*.102,1.372,.098,.033),(.093+j*.088,1.481,.16,.037),(.093+j*.041,1.56,.179,.022),(.093-j*.026,1.62,.148,0)],dark,horn,3)
            coat(b,[(.057,1.14,-.023,.063),(.071,1.201,-.091,.068),(.078,1.255,-.12,.057),(.081,1.296,-.115,0)],dark,skin,3)
            talon(b,.084,1.268,-.116,.77,3)
        else:
            for j in range(-1,2):
                x=.081+.098*j
                z=.221-abs(j)*.039
                coat(b,[(.08,1.092,.052,.035,.048),(x,1.127,z*.56,.057,.099),(x,1.18,z*.83,.058,.102),(x,1.222,z,.041,.061),(x,1.235,z,.004,.003)],skin,dark,3)
                coat(b,[(x,1.179,z+.041,.042),(x,1.173,z+.091,.031),(x,1.193,z+.129,.021),(x,1.222,z+.167,.005)],dark,horn,3,n=11)
    b=Brush()
    leg(b)
    yield "detail_strider",b.data()
    b=Brush()
    leg(b,True)
    yield "detail_pincer",b.data()
    b=Brush()
    talon(b,0,0,0,1.45)
    yield "detail_talon",b.data()
    b=Brush()
    coat(b,[(0,-.126,0,.038,.048),(0,-.04,0,.092,.073),(0,.086,.017,.088,.062),(.023,.197,.026,.063,.045),(.044,.293,.008,.041,.037),(.05,.39,-.031,.021,.019),(.047,.482,-.101,0,0)],(.447,.151,.069),(.038,.911,.061),0,.067,21,5)
    yield "detail_fang",b.data()
    b=Brush()
    for j in [-1,1]:
        x=.177*j
        coat(b,[(0,-.082,.001,.046,.051),(x*.448,.034,.03,.103,.048),(x*.879,.234,.047,.059,.031),(x*.949,.313,.035,.04,.019),(x,.421,.004,0,0)],dark,skin,n=13)
    for l in range(-3,4):
        x=l*.047
        coat(b,[(0,-.073,-.011,.066,.032),(x*.451,.133,.014,.092,.039),(x*.772,.32,.028,.048,.031),(x*.993,.414+.09*(3-abs(l))*.33,.021,.035,.021),(x*1.09,.423+.03*(3-abs(l)),.015,.0,.0)],skin,glow,n=13)
    yield "detail_web",b.data()
    b=Brush()
    # Leaf-shaped ear. Color follows the thin rim at its edge.
    outline=[(0,-.142,-.019,.042,.047),(0,.009,0,.142,.077),(.066,.12,.001,.143,.062),(.126,.224,.006,.119,.043),(.161,.349,-.012,.072,.031),(.187,.456,-.052,.025,.016),(.173,.515,-.093,0.,0.)]
    coat(b,outline,skin,dark,grain=.043,n=24,step=6)
    coat(b,[(x,y,z+d*.768,w*.816,d*.343)for x,y,z,w,d in outline],(.234,.016,.24),(.408,.348,.186),n=19)
    for j in range(7):
        x=.173+rng.uniform(-.025,.025)
        coat(b,[(x,.413,-.044,.012),(x+rng.uniform(0,.028),.486,-.073,.016),(x+rng.uniform(-.024,.031),rng.uniform(.582,.671),rng.uniform(-.186,-.088),0.)],dark,skin,n=6,step=2)
    yield "detail_earfin",b.data()
    b=Brush()
    coat(b,[(0,-.116,0,.063),(.021,.006,.008,.096),(.037,.131,.026,.062),(.042,.246,.062,.053),(.016,.394,.084,.061),(-.012,.493,.081,.049)],skin,dark,n=16)
    orb(b,(0,.508,.081),(.123,.136,.106),(skin,dark))
    orb(b,(0,.568,.141),(.089,.086,.081),(null,null),base=(.116,.102,.084),shine=.37)
    orb(b,(0,.613,.181),(.069,.067,.048),(glow,(.17,.34,.531)),shine=.441)
    orb(b,(0,.643,.207),(.019,.054,.027),(null,null),base=(.022,.019,.017),shine=.47)
    orb(b,(.032,.667,.217),(.012,.013,.011),(null,null),base=(1,.91,.78),shine=-.39,n=8,s=5)
    yield "detail_stalk",b.data()
    b=Brush()
    coat(b,[(0,-.134,0,.066),(0,.033,.006,.116),(.048,.146,-.032,.09),(.097,.354,-.077,.071),(.084,.565,-.198,.048),(.046,.726,-.331,.033),(.031,.842,-.487,.014),(.064,.858,-.579,.001)],skin,glow,grain=.129,n=17,step=6)
    for j in range(6):
        q=j/6
        x=.054+.034*sin(3*q)
        y=.241+.46*q
        z=-.089-.268*q*q
        orb(b,(x,y,z+.038),(.039-.022*q,.061-.041*q,.028-.013*q),(dark,fat),n=11,s=7)
    yield "detail_tendril",b.data()

    b=Brush()
    p=[(0,-.131,.022,.101),(0,.032,.006,.148),(0,.213,.019,.126),(0,.337,.12,.092),(0,.456,.23,.061),(0,.621,.283,.045),(0,.723,.278,.037),(0,.817,.236,.044),(0,.856,.179,.053),(0,.881,.137,.049)]
    coat(b,p,dark,skin,grain=.124,n=16)
    for j in [1,2,4,6,8]:
        x,y,z,r=p[j]
        orb(b,(x,y,z),(r*1.14,r*.644,r*1.125),(skin,glow),n=11,s=7)
    orb(b,(0,.881,.135),(.045,.038,.053),(dark,dark))
    yield "detail_proboscis",b.data()
    b=Brush()
    coat(b,[(0,-.144,0,.069),(0,.014,0,.121),(.018,.146,.036,.156),(.041,.274,.021,.1),(.041,.311,0,.0)],dark,skin,n=19)
    for j in range(9):
        a=j*tau/9
        t=rng.uniform(.13,.251)
        k=rng.uniform(.042,.072)
        orb(b,(.122*cos(a),t,.117*sin(a)),(k,k*.986,k*.881),(skin,glow),n=13,s=9,shine=-.218)
    coat(b,[(0,.22,.004,.081),(.027,.303,-.033,.072),(.044,.364,-.063,.048),(.052,.401,-.099,0.)],dark,horn,grain=.088,n=13)
    yield "detail_bladder",b.data()
    for mode in ("maw","beaklet"):
        b=Brush()
        # Upper palate and mobile mandible have independent joint channels.
        arched=mode=="beaklet"
        coat(b,[(0,-.207,0,.108,.082),(0,-.092,0,.274,.162),(0,.071,.056,.261,.149),(0,.199,.062,.218,.106),(0,.324,.049,.181,.085),(0,.434,.031,.144,.059),(0,.472,.021,.076,.028),(0,.49,.02,0.,0.)],skin,dark,n=22)
        coat(b,[(0,-.121,-.014,.191,.087),(0,.016,-.049,.228,.111),(0,.209,-.068,.19,.082),(0,.38,-.092,.146,.064),(0,.432,-.093,.091,.027),(0,.462,-.086,0.,0.)],dark,fat,1,n=22)
        coat(b,[(0,.027,-.009,.214,.032),(0,.147,-.016,.189,.029),(0,.301,-.045,.146,.031),(0,.411,-.061,.081,.024),(0,.429,-.052,0.,0.)],null,null,1,base=(.29,.093,.101),n=15)
        for side in [-1,1]:
            for sign in [-1,1]:
                row=[(side*x*sign1,y,z,.011+.008*sin(y*7.1))for x,y,z,sign1 in [(.212,.06,-.024,1),(.205,.188,-.037,1),(.17,.298,-.052,1),(.126,.393,-.063,1),(.036,.451,-.05,1.03)]]
                if sign>0:row=[(x,y,z+.044,w)for x,y,z,w in row]
                coat(b,row,dark,skin,int(sign<0),grain=.04,n=8)
                if not arched:
                    for j in range(9):
                        t=j/9
                        y=.138+.326*t
                        x=.214-.111*t*t-.019*t
                        length=.133 if sign>0 and j==5 else .055+.039*rng.random()
                        k=.027 if j==5 else .016
                        z=-.03-.026*t
                        coat(b,[(side*x,y,z+.043*sign,k),(side*(x+.012),y+.008,z+.017*sign,k),(side*(x+.01),y+.014,z-.016*sign,k*.767),(side*(x+.016),y-.011,z-length*sign,k*.04)],(.46,.211,.102),horn,int(sign<0),n=8,step=2)
            coat(b,[(side*.169,.021,.032,.066),(side*.213,.144,.048,.064),(side*.194,.284,.041,.026),(side*.13,.342,.036,0)],skin,glow,n=13)
        if arched:
            coat(b,[(0,.209,.043,.129,.112),(0,.321,.059,.187,.134),(0,.461,.038,.162,.108),(0,.547,-.026,.088,.071),(0,.568,-.1,.049,.048),(0,.532,-.204,0.,0.)],glow,dark,n=19)
            coat(b,[(0,.233,-.074,.14,.043),(0,.376,-.072,.157,.059),(0,.486,-.083,.109,.038),(0,.531,-.071,.0,.0)],dark,glow,1,n=16)
        else:
            for side in [-1,1]:
                orb(b,(side*.082,.417,.065),(.046,.061,.046),(dark,dark))
                orb(b,(side*.082,.437,.089),(.031,.039,.03),(null,null),base=(.042,.033,.031))
        yield "detail_"+mode,b.data()
    b=Brush()
    # Bent radius and digits with a striated, scalloped membrane.
    wrist=(.114,.936,.036)
    coat(b,[(0,-.226,.011,.081,.061),(0,.039,.017,.171,.153),(.01,.308,.068,.131,.118),(.081,.59,.115,.092,.107),(*wrist,.076,.081),(.136,1.29,-.069,.061,.054),(.174,1.553,-.211,.033,.029),(.186,1.692,-.382,.002,.001)],skin,dark,n=15)
    tips=[]
    wrist=Vector(wrist)
    for j in range(7):
        t=j/6
        endpoint=Vector((.163-.319*t,1.68-1.497*t*t,-.389-1.023*sin(t*pi*.519)))
        tips.append(endpoint)
        q=wrist.lerp(endpoint,.621)
        coat(b,[(*wrist,.042),(*q,.031),(*wrist.lerp(endpoint,.924),.017),(*endpoint,.002)],skin,horn,n=9,step=3)
        if j==0:continue
        grid=[]
        for a in range(9):
            u=a/8
            edge=tips[-2].lerp(endpoint,u)
            root=wrist.lerp(Vector((.014,.037,-.237)),.799*((j-1+u)/6)**3)
            row=[]
            for k in range(10):
                v=k/9
                p=root.lerp(edge,v-.097*sin(pi*u)*v**3)
                p.x-=.046*sin(u*pi)*sin(v*pi)
                t=v*v*(.816-.174*cos(pi*u*2))+.046*sin(u*31.)
                col=np.array(dark)*(1-t)+np.array(glow)*t
                row.append(b.add(p,col))
            grid.append(row)
        for a in range(8):
            for k in range(9):
                w,x,y,z=grid[a][k],grid[a][k+1],grid[a+1][k],grid[a+1][k+1]
                b.faces.extend([(w,x,y),(x,z,y)])
    yield "detail_membrane",b.data()

