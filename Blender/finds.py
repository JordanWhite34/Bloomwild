"""Field finds • Blender originals fitted to the game's existing pick-up points.

Materials in the second texture coordinate are shared by the animal caches,
the brood sites and flowers. Real lips, shafts and shell ridges stay visible
in silhouette. Pigment, pores, barbules and nacre live in the surface shader.
"""
from botany import *

EXTRA=('fallen','scallop','quill','fossil_field')
SHELL,PEARL,BONE,HIDE,POLLEN,BARB,MINERAL,STRAW=16,18,20,22,24,26,28,30

def make(key):
    g=Field(key)
    g.growing=True
    return g

def stem(g,path,radii,col,end,n=7,band=BONE,gloss=.14,bend=0,groove=.036,w0=.0,w1=.0):
    start=len(g.v)
    g.cane(path,radii,col,end,n,w0,w1,True,groove,gloss,bend)
    # Bark UVs follow the tangent of the branch, even around a joint.
    for i in range(start,len(g.v)):
        v=g.v[i]
        g.v[i]=(*v[:-1],v[-1]+band-4.)

def windfall(g,p,h,axis=up,lux=-.213,stored=False):
    # Seven twisted ribs like the fruit on the living bramble. Depressions
    # at both poles, corky stigma, dry recurved sepals and a woody stump.
    r=g.r.uniform
    axis=axis.normalized()
    left=axis.cross(front if abs(axis.z)<.8 else right).normalized()
    around=axis.cross(left)
    def radial(a):return left*cos(a)+around*sin(a)
    dark,red,golden=map(pigment,('852015','eb5b11','ffc949'))
    n,m=(24,12) if stored else (56,27)
    for k in range(m+1):
        t=k/m
        b=len(g.v)
        for i in range(n+1):
            u=i/n
            a=tau*u
            ridge=.105*cos(7*a+t*.782)+.028*cos(14*a+t*.425)
            radius=sin(.007+(pi-.014)*t)*(.883+ridge-.101*cos(pi*t)+.021*sin(3*a+t))
            y=-cos(pi*t)*(1.-.063*exp(-148*(1.-t)**2)-.056*exp(-216*t*t))
            y+=.019*sin(6*a-.874)*sin(t*pi)
            q=p+(axis*y+radial(a)*radius+left*(t*t*.041))*h
            color=mix(dark,red,ease(sat(t*1.62+ridge)))
            color=mix(color,golden,ease(sat(t*1.415-.597+ridge+.047*cos(a*3.))))
            g.pt(q,color*(.937+ridge*.753),.0,u,12+t*.999,lux)
        if k:g.strip(b-n-1,n+1)
    top=p+(axis*.937+left*.041)*h
    for i in range(7):
        a=tau*i/7-.106
        side=radial(a)
        t=radial(a+pi*.5)
        turn=r(-.112,.094)
        d=side+axis*r(.326,.63)+t*turn
        length=r(.57,.938)
        g.blade(top,d,length*h,h*r(.132,.179),'453617',g.r.choice(['a48a37','949938','c99641']),
                r(-.47,.51),-.664*h*(length/.757),4 if stored else 8,.362,.0,.0,2,.167,
                turn*h,.673,chart=7 if i%3==0 else 4)
    stalk=[top-axis*.061*h,top+axis*.094*h,top+(axis*.25+left*.042)*h,
           top+(axis*.302+left*.086)*h,top+(axis*.333+left*.143)*h]
    g.cane(stalk,[.142*h,.108*h,.083*h,.077*h,.018*h],
           '412d19','af8546',6 if stored else 11,.0,.0,True,.149,.065,1.206)
    base=p-axis*.944*h
    for i in range(5 if stored else 11):
        spoke=radial(i*gold)
        tip=base-spoke*.113*h
        g.awn([base,tip-axis*.029*h,tip-spoke*.069*h-axis*r(.027,.061)*h],
              .021*h,'733519','bf9968',.0,.0,axis,STRAW)
    if stored:return
    for i in range(15):
        a=gold*i
        tangent=radial(a+pi*.5)
        d=radial(a)
        start=top+axis*h*.048+d*.027
        g.awn([start,start+axis*.027+d*.031,start+axis*.036+d*.054,
               start+axis*r(.026,.078)+d*.073+tangent*r(-.019,.023)],
              .0062,'a16a2c','d39647',0,0,tangent,STRAW)

def fruit():
    g=make('sunfruit')
    windfall(g,up*.414,.416,up,-.276)
    return g.data()

def shell(g,o,size=1.,azimuth=.0,open_shell=True):
    """Fan shell with a folded mantle, beaded rim and eyes in the shadow
    of the valve. The two lips share an actual hinge in world space.
    """
    r=g.r.uniform
    transform=Quaternion(up,azimuth)
    def coord(x,y,z):return o+transform@Vector((x,y,z))*size
    for lid in range(2 if open_shell else 1):
        s=1. if lid else -1.
        tilt=Quaternion(right,-.784 if lid else .079)
        n,m=(88,17) if open_shell else (28,7)
        rim=[]
        for i in range(m+1):
            t=i/m
            b=len(g.v)
            row=[]
            for j in range(n+1):
                u=j/n
                a=(u-.5)*2.48
                rib=.736*cos(32.*a)+.217*cos(64.*a-.283)+.035*sin(18.*a)
                edge=1.+.02*rib+.019*cos(8.1*a)-.143*abs(a)**1.61+.016*sin(6.6*a)
                scale=.061*(1.-t)+t*edge
                arc=(.136+.031*rib)*sin(pi*t)
                h=s*(arc+(.01+.021*t)*rib*t+.038*abs(a)*t)
                x=sin(a)*.862*scale
                z=(.864*cos(a)+.106*a*a)*scale
                at=tilt@Vector((x,h,z))
                pt=coord(*at)
                # Warm colour of the outside counts against the mint nacre
                # at the open lip. Older hinge ridges have lost their gloss.
                c=pigment('23212d').lerp(pigment('715446'),.39*t+.113*rib)
                c=mix(c,pigment('387364'),sat(t*1.47-.217-.267*rib))
                if lid:c=mix(pigment('2e3643'),pigment('69a697'),t**.633+.117*rib)
                c*=.971+.168*rib+.041*cos(32*t+.617*rib)
                if t>.911:c=mix(c,pigment('e9d79e'),(t-.911)*11.2)
                g.pt(pt,c,.0,u,PEARL+.999*t,.76 if lid else .52)
                row.append(pt)
            if i:g.strip(b-n-1,n+1,False,bool(lid))
            if i==m:rim=row
        stem(g,rim,[r(.008,.012)*size for _ in rim],'af8759','d8bd88',4 if not open_shell else 5,PEARL,.56)
        if not open_shell:continue
        for side in [-1.,1.]:
            # Small ears emerge to each side of the hinge.
            for j in range(7):
                b=len(g.v)
                t=j/6
                for i in range(8):
                    u=i/7
                    x=side*(.038+.213*t+.074*t*u)
                    z=.174*u*(1.-.41*t)-.027*t
                    y=s*(.012+.042*sin(t*4.7)+.026*u)
                    pt=coord(*(tilt@Vector((x,y,z))))
                    c=mix(pigment('493333'),pigment('b29375'),.593*t+.336*u)
                    g.pt(pt,c,.0,u,PEARL+t*.999,.318)
                if j:g.strip(b-8,8)
    if not open_shell:return
    # Flesh rests on the lower lid so it cannot slip as the model pitches.
    g.pod(coord(.0,-.101,.437),(.403,.113,.317),'6a331e','c57b32',23,11,.413,0,up,5)
    g.pod(coord(.066,.003,.373),(.187,.114,.191),'a36644','ddc294',20,10,.463,0,up,2,PEARL)
    stem(g,[coord(-.186,-.051+.123*sin(t*.5),.353+.03*t) for t in range(9)],
         [.031,.053,.079,.077,.068,.061,.046,.029,.012],'9d4621','cb6b24',11,HIDE,.481)
    mantle=[]
    tips=[]
    for j in range(45):
        a=(j/44-.5)*2.626
        tip=coord(sin(a)*.433,-.091+.014*cos(24.4*a)+.031*abs(a),cos(a)*.467+.215)
        mantle.append(tip)
        v=transform@Vector((sin(a),r(.214,.573),cos(a)))
        tip2=tip+v*r(.048,.083)
        stem(g,[tip,tip+v*.039+up*.024,tip2],[ .008,.005,.002],
             '643324','b88048',4,PEARL)
        if j%3==0:tips.append(tip2)
    stem(g,mantle,[r(.017,.031) for _ in mantle],'94552f','b28b5e',7,PEARL,.42)
    for pt in tips:
        g.pod(pt,.0091,'111d25','4c8b8f',7,4,.743,.0)

def scallop():
    g=make('tidal eyes')
    shell(g,up*.181-front*.347)
    return g.data()

def feather(g,o,axis,across,length,width,base,edge,band,blue,
            bends=(.18,.2),broad=True,flex=.0,quality=1.):
    """Asymmetric, arched remex with individually sprung primary barbs.

    Most vanes zip to their neighbours. A small separation opens where a
    barb starts a new bank or breaks shorter than its neighbours.
    """
    r=g.r.uniform
    axis=axis.normalized()
    across=(across-axis.dot(across)*axis).normalized()
    outward=across.cross(axis).normalized()
    base,edge,band,blue=map(colour,(base,edge,band,blue))
    def core(t):
        return o+length*(axis*t+(across*bends[0]+outward*bends[1])*t*t)
    def radius(t):return length*(.016*(1.-t)**.743+.0013)
    m,n=(42,9) if broad else (10,5)
    path=[core(i/m) for i in range(m+1)]
    stem(g,path,[radius(i/m) for i in range(m+1)],'744924','f7ce89',n,BONE,.261,.378,w1=flex)
    count=int((90 if broad else 21)*quality)
    for side in (-1.,1.):
        for j in range(count):
            t=j/count
            root=.128+t*.867
            down=t<.186
            roll=.256*t+.193*sin(5.82*t+.427)
            wing=across*cos(roll)+outward*sin(roll)
            h=wing*side
            # Reverse the curl at the leading edge. Keep regular barring,
            # interrupted tips and iridescence on both sides of the shaft.
            spread=width*(.947+.135*side)*sin(pi*(t**.873))**.658
            spread*=.982+.048*sin(t*47.651+side)+r(-.019,.019)
            slipped=(j%17==5 and t>.27) or j in (13,27,28,74)
            split=slipped or down
            if split:spread*=r(.662,.936)
            if down:spread=spread*.577+.126*width
            if not broad and j==0:spread=.137*width
            offset=r(-.047,.031) if split else .011*cos(14.11*t)
            sweep=min(1.01-root,(.41+.27*t+.102*side+offset)*spread/length)
            pitch=axis*length*sweep
            amount=7 if broad else 3
            tint=base.lerp(edge,t*.541)
            if down:tint=mix(tint,band,.264+.318*t)
            fade=r(.882,1.069)
            for k in range(amount+1):
                u=k/amount
                q=root+.768*sweep*u+.211*sweep*u*u
                delta=spread*u
                lift=(-.162*u*u+.151*sin(pi*u)+.118*sin(6.9*t+.717*side)*u)*spread
                shift=.233*offset*u*u if split else .0
                pos=core(root)+h*delta+pitch*(.771*u+.229*u*u)+outward*lift+axis*(shift*length)
                if down:pos+=outward*r(-.028,.031)*spread
                c=mix(tint,edge,u*.931)
                pale=.5+.5*cos(46.33*t+1.627*u+.331*cos(t*13.433))
                c=mix(c,band,sat((pale-.793)*3.11)*(.376+.567*u))
                field=sat((t-.752-.049*cos(pi*u)-.023*side)*17.)
                c=mix(c,blue*(.486+.471*u+.151*cos(t*33.6)),field)
                c*=fade
                w=length*(.502 if split else .717)/count
                w*=.929-.764*u*u if split else 1.+.357*(1.-u)-.166*u**7
                b=g.pt(pos-axis*w,c*.916,flex*q,u,BARB+.999*sat(t),.312)
                g.pt(pos+axis*w,c,flex*q,u,BARB+.999*sat(t+.823/count),.452)
                if k:g.strip(b-2,2,False,side<0)
            if broad and (down or slipped or j%8==2):
                start=core(root)
                tip=start+h*spread*.531+pitch*.539
                g.awn([start,tip+outward*r(-.034,.018),tip+h*.042+pitch*.498+outward*.018],
                      .0029,tint,band,flex*root,flex*q,outward,BARB)
    if not broad:return
    # Underplume at the calamus.
    for j in range(43):
        a=gold*j
        t=r(.066,.189)
        d=across*cos(a)+outward*sin(a)
        pt=core(t)
        l=r(.08,.201)
        end=pt+axis*l+d*r(.032,.111)
        g.awn([pt,pt+d*.026+axis*l*.357,end-d*.014,end+axis*.067+d*.022],
              r(.0028,.0061),base,band,.0,.0,d,BARB)

def quill():
    g=make('wind remex')
    d=Vector((0.,1.17,.38))
    feather(g,up*.033,d,right,d.length,.264,'4a2517','ce6d28','e8b87b','157679',(.171,.217))
    return g.data()


def cobble(g,p,scale,a,dark='352c25',light='877560',n=8):
    """A worn piece of alluvium. Erode the same facets from top to bottom."""
    r=g.r.uniform
    x,y,z=scale
    yaw=Quaternion(up,a)
    shape=[r(.818,1.196) for _ in range(n)]
    phase=r(.0,6.2)
    for k,(radius,h) in enumerate(((.11,-.862),(.83,-.54),(1.,.119),(.84,.731),(.348,.988),(.051,1.))):
        b=len(g.v)
        for j in range(n+1):
            t=k/5
            q=j/n*tau
            width=shape[j%n]*radius
            rift=.085*sin(2.*q+phase)+.09*sin(3.*q+phase*.76)
            d=Vector(((width*cos(q)+.214*t)*x,(h+rift*radius)*y,width*sin(q)*z))
            c=mix(colour(dark),colour(light),t+rift)
            g.pt(p+yaw@d,c,.0,j/n,MINERAL+t*.999,.017)
        if k:g.strip(b-n-1,n+1,False,True)
    center=g.pt(p+yaw@Vector((x*.214,y,0)),light,.0,.5,MINERAL+.999,.018)
    for j in range(n):g.tri.extend((center,b+j+1,b+j))

def fossil(low=False):
    """A weathered ammonite laid into the bank, with one mineralised lip.
    A logarithmic centreline keeps each succeeding whorl flush to the last.
    The ribs bifurcate at the point where they cross the outer margin.
    """
    g=make('phosphor marl')
    r=g.r.uniform
    for i in range(11):
        a=gold*i
        w=r(.113,.243)
        p=flat(a)*r(.291,.444)+up*.034
        if not low or i<6:cobble(g,p,(w,w*r(.472,.86),w*1.227),i,'372e27','93826e',5 if low else 8)
    base=Vector((-.006,.503,.023))
    turn=Euler((-.154,.176,-.423),'XYZ').to_quaternion()
    n,m=(9,74) if low else (24,192)
    def model(t,v,l=1.):
        a=-(1.-t)*tau*2.612
        w=.381*exp(.1235*a)
        radius=w*.412+.002
        # An umbilical rise distinguishes the two nacre faces from a tube.
        lift=sin(v)*(1.+.153*cos(v)+.357*sin(v)**4)
        outward=cos(v)
        stripe=30.7*t*t+17.4*t-.163*sin(v)**2+.101*cos(v)
        branch=.414+.586*(.5+.5*outward)**2
        rib=.68*cos(tau*stripe)+.328*branch*cos(2*tau*stripe+.431)
        dist=l*radius*(1.+.102*rib+.079*exp(-12.*v*v))
        at=w+outward*dist
        e=right*cos(a)+up*sin(a)
        return base+turn@(e*at+front*lift*dist),rib,stripe
    g.pod(base,(.054,.054,.029),'402e1c','827051',9,6,.02,.0,up,0,MINERAL)
    for i in range(m+1):
        b=len(g.v)
        t=1.-(1.-i/m)**1.23
        for j in range(n+1):
            v=(j/n-.5)*tau
            pt,rib,stripe=model(t,v)
            pale=pigment('b4a083').lerp(pigment('d8c399'),.42+.296*rib)
            c=mix(pigment('493b31'),pale,.437+.309*t+.293*rib+.091*cos(v))
            seam=.5+.5*cos(3.11*v+2.1*t)
            c=mix(c,pigment('538571'),.583*seam)
            c*=.823+.113*t+.111*rib
            g.pt(pt,c,.0,j/n,PEARL+.999*t,.431)
        if i:g.strip(b-n-1,n+1)
    # Folded shell wall, aperture and umber mineral filling.
    for k in range(5):
        b=len(g.v)
        scale,t=[(.978,1.),(.89,.999),(.8,.994),(.667,.988),(.198,.99)][k]
        for j in range(n+1):
            pt,rib,_=model(t,(j/n-.5)*tau,scale)
            c=pigment(['f5dfb1','abcca6','684c37','234343','143236'][k])*(.913+.091*rib)
            g.pt(pt,c,.0,j/n,PEARL+.999*k/4,.393)
        g.strip(b-n-1,n+1)
    point=g.pt(model(.989,0.,.0)[0],'326467',.0,.5,PEARL+.999,.387)
    for i in range(n):g.tri.extend((b+i,b+i+1,point))
    for side in (-1.,1.):
        # Luminous mineral replacement along the old siphuncle.
        seam=[]
        count=41 if low else 144
        for j in range(count):
            t=.23+.769*j/(count-1)
            seam.append(model(t,side*(1.623+.039*cos(23.77*t)),1.006)[0])
        stem(g,seam,[.002+.007*(j/(count-1))**1.57 for j in range(count)],
             '328884','9df9cd',3 if low else 5,PEARL,-.373)
    for i in range(7):
        a=gold*i
        p=flat(a)*r(.328,.482)+up*r(.054,.166)
        e=flat(a)
        for j in range(g.r.randint(2,5)):
            d=dirs(a+r(-.794,1.081),r(.928,1.892))
            h=r(.051,.231)
            if low and j>0:continue
            stem(g,[p-up*.087,p,p+d*h*.719,p+d*h],
                 [.018,.029,.023,.0013],'283c31','4b9d7d',5,MINERAL,-.094,.387)
        for j in range(4):
            q=dirs(a+gold*j,r(.341,1.273))
            length,width=r(.151,.323),r(.022,.046)
            if low and j>0:continue
            g.blade(p-up*.042,q,length,width,
                    '2e331e','837140',.22,-.083,3,.39,.0,.023,chart=4)
    return g.data()

def remains():
    """A wind-dried rib saddle in the grass. The sternum, shoulder blade
    and rib tips give the cache a readable outline from any direction.
    """
    g=make('winter larder')
    r=g.r.uniform
    def segment(t):
        at=right*((t-.5)*1.196)+up*(.107+.089*sin(2.48*t))+front*(.068*sin(5.74*t))
        width=sin(.008+t*(pi-.016))**.594
        return at,width
    n,m=23,20
    for i in range(m+1):
        t=i/m
        p,w=segment(t)
        b=len(g.v)
        for j in range(n+1):
            a=tau*j/n
            skin=.049*sin(5*a+4.11*t)+.038*cos(11*a+9.*t)+.059*sin(18.56*t+.763*cos(a))
            q=p+(up*(.194*cos(a))+front*(.322*sin(a)))*w*(1.+skin)
            color=mix(pigment('492623'),pigment('ac4831'),.412+.391*cos(a)+.862*skin)
            color=mix(color,pigment('b6895e'),.133+.391*sat(sin(a+2.*t)))
            g.pt(q,color,.0,j/n,HIDE+t*.999,.214)
        if i:g.strip(b-n-1,n+1)
    # Pale shoulder and a spine of six short knuckled vertebrae.
    dark,light='64503c','c4ac83'
    for j in range(7):
        t=.187+.102*j
        p,w=segment(t)
        start=p+up*(.163*w)-front*.149*w
        d=(right+front*.13*sin(t*6.)).normalized()
        g.pod(start,(.068,.094,.052),dark,light,9,6,.194,.0,d,3,BONE)
        tip=start+up*r(.069,.132)-front*.038
        stem(g,[start,start+up*.038,tip-right*.029,tip],
             [.048,.042,.021,.008],dark,light,6)
        # Cusped ribs emerge at the spine. The pair on the end is broken.
        count=12 if j<5 else 7 if j==5 else 5
        points=[]
        for k in range(count+1):
            u=k/12
            a=-.568+u*(2.201+.18*sin(1.417*j))
            pt=p+up*(.23*cos(a)*w)+front*(.316*sin(a)*w)+right*(.127*u-.061*sin(pi*u)+.038*u*cos(2.731*j))
            if k==0:pt=start
            points.append(pt)
        stem(g,points,[(.032-.017*i/12,.041-.019*i/12) for i in range(count+1)],
             light,'9f795a',7,BONE,.152,.824)
    # A split shank sits at only one end. The other recedes into the pelt.
    path=[Vector(v) for v in ((-.363,.16,.113),(-.477,.14,.141),(-.611,.095,.201),
                              (-.691,.081,.27),(-.746,.081,.291))]
    stem(g,path,[.092,.064,.041,.064,.034],dark,light,10)
    for side in (-1.,1.):
        end=path[-1]+front*.053*side
        g.pod(end,(.062,.082,.056),'8f785e','dfc89d',10,6,.132,.0,right,2,BONE)
    for j in range(48):
        a=j*gold
        p=Vector((.569*cos(a),.044,.311*sin(a)))
        g.awn([p-up*.059,p,p+flat(a)*.073+up*.093,p+flat(a)*.139+up*r(.037,.18)],
              r(.003,.012),'392d1e','967843',.0,.012,flat(a+1.2),STRAW)
    return g.data()

def produce(key):
    if key=='fossil_field':return fossil(True)
    f={'fallen':fruit,'quill':quill,'scallop':scallop,'meat':remains,'fossil':fossil}
    if key in f:return f[key]()
    return None
