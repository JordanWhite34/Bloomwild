"""Four living landmarks. Each grows a different inflorescence and seed.
The detached seed turns about its stem at the original interaction height.
"""
from botany import *
import finds

# bark, young wood, bract, leaf, throat, petal, margin, pollen, crest
COLORS={
    'grove':('30251f','756242','26311e','747d3e','5a274e','96608b','c899c2','e4ad4d','b589d9'),
    'tide': ('242e2b','557064','203837','517867','295764','589c9a','b4d4bd','ac9b53','6fd7d8'),
    'ember':('32231f','735340','302419','784729','66201c','b9391a','eb7935','e9a12c','e8742d'),
    'star': ('3b3025','886d3f','3b391c','898044','8c4620','ca8930','f0cb76','e6bc43','f8db78')
}

def seed(kind):
    """Folded bracts surround a suspended pollinium. Fine hairs on the
    column catch the wind and give its rotation a changing silhouette.
    """
    g=finds.make('drift '+kind)
    ca,cb,c1,c2,deep,veil,rim,pollen,lit=map(colour,COLORS[kind])
    r=g.r.uniform
    count={'grove':5,'tide':7,'ember':4,'star':8}[kind]
    # Longitudinal ridging and taper on the seed body.
    n=count*6
    m=18
    for i in range(m+1):
        t=i/m
        b=len(g.v)
        y=-.431+.847*t
        for j in range(n+1):
            u=j/n
            a=tau*u
            rib=.5+.5*cos(count*a+2.111*t)
            w=(.009+.221*sin(pi*t)**.71)*(1.116-.278*t)*(.837+.193*rib)
            p=up*y+flat(a)*w
            c=mix(deep,lit,.279+.426*sin(pi*t)+.231*rib)
            c=mix(c,rim,.257*t)
            g.pt(p,c,.0,u,finds.POLLEN+.999*t,-.354-.214*rib)
        if i:g.strip(b-n-1,n+1,False,True)
    # Twisted sepals emerge from the basal plate. The angles echo the
    # bracts of the parent inflorescence.
    for j in range(count):
        a=tau*j/count
        curve=r(.634,.981)*(-1 if kind=='tide' else 1)
        h=r(.753,1.018)
        path=[]
        widths=[]
        for i in range(12):
            t=i/11
            d=flat(a+curve*t)
            radial=.284*sin(pi*t)**.637+.143*t+.061
            if kind=='ember':radial*=.872
            path.append(d*radial+up*(-.377+h*t-.109*sin(pi*t)))
            widths.append(.006+(.143 if count<6 else .096)*sin(pi*t)**.693)
        g.curved(path,widths,deep,lit,.0,.636,6,.561,-.196,10 if kind!='ember' else 9)
        # One hem with a small pendant nectar drop.
        g.cane(path,[.013-.009*i/11 for i in range(12)],veil,rim,4,.0,.0,False,.03,-.343)
        rt=path[6]
        tip=rt+flat(a+curve*.84)*.158+up*r(-.219,.173)
        mid=rt.lerp(tip,.461)+up*.084
        g.awn([rt,mid,tip],.008,veil,pollen,0,0,front,finds.POLLEN,-.172)
        g.pod(tip,(.021,.054,.018),veil,lit,6,5,-.418,0,up,3)
    for j in range(count*3):
        a=j*gold
        d=flat(a)
        top=j%5!=0
        k=1 if top else -1
        start=up*.331*k
        tip=up*r(.461,.641)*k+d*r(.044,.281)
        g.awn([start,start+up*.088*k+d*.017,tip*.896+d*.036,tip],
              r(.004,.01),deep,lit,.0,.0,d,finds.POLLEN,-.293)
        if j%2:g.pod(tip,(.013,.03,.013),pollen,rim,6,4,-.263,0,up,3)
    return g.data()

def raceme(g,p,scale,a,colors,wind,fall=True):
    """Lateral flower spike and orchid raceme. Young buds at the growing
    tip, open flowers nearer the base.
    """
    ca,cb,c1,c2,deep,veil,rim,pollen,lit=colors
    r=g.f.uniform
    d=flat(a)
    path=[]
    for i in range(10):
        t=i/9
        h=(-.782*t+.152*sin(1.3*pi*t) if fall else .854*t-.047*t*t)
        path.append(p+scale*(up*h+d*(.247*t+.119*sin(t*4.53))))
    g.cane(path,.021*scale,c1,c2,4,wind,wind+.041)
    for j in range(2,10):
        t=j/9
        weight=wind+.041*t
        d=dirs(a+gold*j,-.546 if fall else .697)
        h=scale*(.212-.094*t)
        at=path[j]
        if j>=7:
            g.pod(at+d*h*.263,(h*.312,h*.739,h*.287),deep,rim,6,4,.241,weight,d,3,12,.128)
            continue
        side=d.cross(up).normalized()
        vertical=side.cross(d)
        for i in range(5):
            a2=i*tau/5+.326
            v=side*cos(a2)+vertical*sin(a2)+d*.739
            g.blade(at,v,h,h*.56,deep,rim,.071,-.193*h,3,.421,weight,
                    weight+.014,6,.316,.011,.637,facing=d,chart=11)
        g.pod(at+d*.416*h,(.241*h,.351*h,.258*h),veil,pollen,6,4,-.136,weight,d,5)
        g.blade(at+d*.113*h,d-up*.387,h*1.173,h*.423,deep,rim,.0,-h*.374,3,.431,
                weight,weight+.023,6,.427,.013,.658,facing=up,chart=8)

def petal(g,o,a,length,width,angle,drop,twist,curve,ca,cb,edge,
          weight,chart,frills=1.,n=9,band=6):
    """Ruffled lip on a cupped, curling surface. Give the midrib a different
    set of normals from the two outer rolls. The outline remains vascular.
    """
    r=g.detail.uniform
    ca,cb,edge=map(colour,(ca,cb,edge))
    bias=r(.899,1.094)
    spring=r(.018,.143)
    rows=7
    for i in range(n+1):
        t=.5-.5*cos(pi*i/n)
        b=len(g.v)
        arch=sin(t*pi)
        pivot=a+curve*t
        lean=flat(pivot)*cos(angle)+up*sin(angle)
        origin=o+lean*(length*t)+up*(length*(drop*t*t+arch*spring))
        tangent=lean+up*(2.*drop*t+pi*spring*cos(pi*t))+flat(pivot+pi*.5)*(curve*t*cos(angle))
        tangent.normalize()
        side=tangent.cross(up if abs(tangent.y)<.99 else flat(pivot))
        side.normalize()
        side=Quaternion(tangent,twist*(t-.184))@side
        normal=side.cross(tangent)
        span=.011+arch**.394
        cover=.023+1.189*span*(.838+.281*t)
        for j in range(rows):
            u=j/(rows-1)*2.-1.
            w=u*width*cover
            if u<0:w*=bias
            crease=.476*u*u+.11*exp(-41*u*u)-.163
            ruffle=frills*(.133*sin(4.76*pi*t+3.21*u)+.093*cos(11.76*pi*t+.439*u))
            h=width*cover*(crease+.716*ruffle*u*u+.189*u*u*t*t)
            p=origin+side*w+normal*h
            c=mix(ca,cb,ease(sat(1.27*t)))
            c=mix(c,edge,sat(t*t*.783+.157*u*u+.091*ruffle))
            c*=.941+.103*(1.-abs(u))+.081*arch+.067*ruffle
            chart_u=2.5+2*chart+.5*cover*u
            g.pt(p,c,weight+.028*t,chart_u,band+.999*t,.341)
        if i:g.strip(b-rows,rows)


def approach(g,kind,colors):
    """A pair of flanking organisms forms the high silhouette of each site.
    Old wood in the grove, wave-shaped leaves in the shallows, branching
    black spurs in the ash and a curtain of golden seedheads at Starfall.
    """
    ca,cb,c1,c2,deep,veil,rim,pollen,lit=colors
    r=g.r.uniform
    g.woody=True
    for sign in (-1,1):
        angle=pi if sign<0 else .0
        at=Vector((sign*r(1.913,2.167),-.143,r(-1.041,-.562)))
        d=right*sign
        tip=r(4.127,4.516)
        if kind=='tide':
            for j in range(4):
                a=angle+r(-1.238,1.096)
                h=tip*r(.541,1.) if j else tip
                path=[]
                widths=[]
                for i in range(19):
                    t=i/18
                    bend=sin(2.47*pi*t+j*.616)
                    p=at+up*h*t+flat(a)*(.389*t+.38*bend*t)+front*(.271*t*t-.229*sin(6.2*t))
                    path.append(p)
                    widths.append((.49+.067*j)*(.049+sin(pi*t)**.692))
                g.curved(path,widths,c1,c2.lerp(rim,.374),.123,.79+1.21*j,2,.36,.461,15)
                g.cane(path,[.127*(1.-i/18)+.004 for i in range(19)],c1,veil,6,.0,.123)
                if j==0:
                    for k in (10,13,15):
                        raceme(g,path[k],r(.743,1.013),-angle-.541,colors,.069)
            continue
        ember=kind=='ember'
        grove=kind=='grove'
        path=[at,at+up*.543-d*.113,at+up*1.147+d*.059,
              at+up*1.612+d*.371-front*.241,at+up*2.329+d*.274-front*.311,
              at+up*2.848-d*.079-front*.332,at+up*3.462-d*.377-front*.283,
              at+up*(tip-.461)-d*.563-front*.32,at+up*tip-d*.721-front*.398]
        if ember:
            # Jagged forks at increasingly acute angles.
            for index in range(4,len(path)):
                path[index]+=d*.216*(index-4)+front*r(-.263,.237)
        elif not grove:
            for index in range(3,len(path)):
                path[index]+=d*.373*(index-3)/5.+front*r(-.116,.213)
        if sign<0:
            for index in range(2,len(path)):
                path[index]+=Vector((r(-.213,.146),r(-.149,.217),r(-.137,.118)))
        rad=[.418,.311,.241,.232,.219,.179,.132,.074,.011]
        g.cane(path,rad,ca,cb,12,.0,.023,True,.197,.071,.934)
        # Corky burls and winding live strands soften each exposed bend.
        if grove:bark_growth(g,path,rad,ca,cb)
        for j in range(6):
            q=flat(j*gold)
            root=at+up*.73+q*.118
            g.cane([root,at+up*.442+q*.368,at+q*.763+up*.196,at+q*1.073-up*.147],
                   [.135,.138,.097,.013],ca,cb,6,0,0,True,.194)
        for j in range(2,8):
            p=path[j]
            a=angle+r(-2.041,2.669)
            height=r(.516,1.039)*(.739 if ember else 1.)
            turn=dirs(a,r(.391,1.217))
            peak=p+turn*height
            if j>=6:peak.y=min(peak.y,tip-.09)
            middle=p.lerp(peak,.541)+flat(a+.784)*.109
            g.cane([p,p+turn*.116,middle,peak],[.111,.087,.061,.008],
                   ca,cb,7,.018*j/8,.044,True,.191,.034,.291)
            for i in range(6 if not ember else 3):
                t=i/5
                o=middle.lerp(peak,t)
                q=dirs(a+i*gold,r(.136,1.312))
                l=r(.274,.617)
                chart=7 if ember else g.r.choice([2,24,27]) if grove else 6
                g.blade(o,q,l,l*r(.067,.293),c1,c2,r(-1.23,1.179),-.317*l,4,.34,
                        .023+.021*t,.083,2,.223,.066,.761,chart=chart)
            if grove:
                if j%2==1:raceme(g,peak,r(.761,1.123),a,colors,.044)
                else:shelf(g,p+front*rad[j]*.76,1.337,.194)
                if j==6:g.falling(peak,.128,1.247,.157,c1,c2,14,.044,False,a)
            elif ember:
                for i in range(3):
                    a2=a+gold*i
                    q=dirs(a2,r(.678,1.236))
                    l=r(.231,.517)
                    g.blade(peak,q,l,l*.247,deep,rim,r(-1.417,1.341),
                            .042,6,.342,.044,.079,6,.239,.071,.858,chart=9)
                    tip2=peak+q*l*.733
                    g.cane([peak,peak+q*l*.477,tip2],[.053,.027,.002],
                           ca,lit,5,.044,.071,False,.144,-.176)
            else:
                for i in range(3):
                    o=middle.lerp(peak,i*.5)
                    length=r(.393,1.3)
                    g.falling(o,.107,length,.132,deep,pollen,10,.044,True,a+i*gold)
        for i in range(5):
            line=[]
            for j in range(1,8):
                a=i*1.247+.271*j+angle
                line.append(path[j]+flat(a)*(rad[j]*1.004))
            g.cane(line,[.089,.067,.057,.044,.037,.028,.006],
                   ca,cb,4,.0,.018,True,.134)
            if i==1:
                for j,o in enumerate(line[2:]):
                    q=flat(angle+.183+j*.638)
                    g.pod(o+q*.024,(.047,.116,.041),deep,lit,7,4,-.17,.017,up,4)

def underplant(g,kind,colors):
    ca,cb,c1,c2,deep,veil,rim,pollen,lit=colors
    r=g.r.uniform
    # A skirt of old leaves and stone hides the root flare on steep banks.
    for i in range(19):
        a=i*gold
        w=r(.199,.419)
        at=flat(a)*r(.791,1.697)
        finds.cobble(g,at-up*.071,(w*1.13,w*r(.669,1.341),w),a,'332e28',
                     '54675d' if kind=='tide' else '5d5148' if kind=='ember' else '786b4d')
        if i%3==2:fernlet(g,at,a,r(.471,.836),c1,c2,7)
        for j in range(6):
            turn=dirs(a+gold*j,r(.361,1.441))
            l=r(.231,.846)
            tissue=c2*r(.69,1.194)
            chart=6 if j%2 else 7
            if j==2:chart=19
            g.blade(at,turn,l,l*r(.077,.186),c1,tissue,r(-.869,.814),
                    -.34*l,3,.293,.0,.061,2,.262,r(-.118,.139),.916,chart=chart)
    # Twisted caudex and channels follow the growing segments.
    path=[-up*.311,up*.242,up*.812+right*.023,up*1.281+front*.093,
          up*1.663+right*.138,up*1.81+right*.047,up*2.032,up*2.181]
    radii=[.558,.481,.373,.279,.239,.351,.491,.311]
    g.cane(path,radii,ca,c2,16,.0,.019,True,.131,.086,1.41)
    for i in range(12):
        a=i*tau/12
        branch=[]
        for j,origin in enumerate(path):
            v=flat(a+j*.348)
            branch.append(origin+v*radii[j]*(1.318 if j<2 else 1.037))
        g.cane(branch,[.189,.169,.092,.074,.069,.087,.096,.014],
               ca,veil if i%3==1 else c2,7,.0,.019,True,.11,.076,.47)
        # Put the glowing scar along the terminal shoot, not on a hovering orb.
        trail=[p+flat(a+j*.348)*.078 for j,p in enumerate(branch)]
        g.cane(trail[2:],[.012,.017,.023,.017,.011,.002],deep,lit,4,.0,.018,False,.036,-.136)
        for k in range(2):
            d=dirs(a+.971*k,r(.39,1.419))
            l=r(.831,1.491)
            o=branch[1+k]
            chart={'grove':4,'tide':15,'star':6,'ember':7}[kind]
            width=l*r(.149,.316)
            g.blade(o,d,l,width,c1,c2,r(-.81,.819),-.464*l,8,.43,.009,.077,
                    2,.317,.186*sin(a),2.33,chart=chart)
        if i%3==2:raceme(g,branch[4],.669,a,colors,.016,False)
    return path[-1]


def coronet(g,kind,o,colors):
    ca,cb,c1,c2,deep,veil,rim,pollen,lit=colors
    r=g.r.uniform
    # Variations distinguish a five-lobed iris, aquatic double lotus,
    # recurved fire lily and a single broad yellow ray head.
    presets={
        'grove':[(5,1.978,.669,.318,-.427,10),(5,1.531,.513,.637,-.291,10),
                 (5,1.191,.377,1.174,-.319,11)],
        'tide':[(9,1.739,.433,.376,-.317,11),(7,1.493,.429,.641,-.24,8),
                (7,1.216,.383,.913,-.248,11),(5,.964,.391,1.237,-.314,8)],
        'ember':[(9,1.744,.246,.692,-.79,9),(6,1.597,.314,.914,-.561,10),
                 (5,1.344,.252,1.267,-.303,9)],
        'star':[(17,1.774,.173,.193,-.318,9),(16,1.438,.207,.316,-.238,9),
                (13,1.291,.194,.523,-.191,9)]
    }
    for j in range(13):
        a=gold*j
        start=o+flat(a)*.113-up*r(.123,.248)
        petal(g,start,a,r(.793,1.449),r(.197,.329),.181,-.541,.241,.144,
              ca,c1,c2,.019,14,.77,7,2)
    for j,(count,length,width,angle,drop,chart) in enumerate(presets[kind]):
        for i in range(count):
            a=gold*j+i*tau/count+r(-.077,.084)
            d=flat(a)
            start=o+d*(.28 if kind=='star' else .123)+up*(.047*j)
            k=r(.911,1.119)
            twist=r(-.611,.537) if kind!='grove' else r(-.731,1.039)
            turn=.184*sin(4.71*a)+r(-.073,.056)
            c=mix(deep,veil,.413+.22*j)
            margin=mix(rim,lit,.113+.184*j)
            petal(g,start,a,length*k,width*k,angle+r(-.117,.127),
                  drop+r(-.11,.119),twist,turn,deep,c,margin,.021,chart,
                  1.631 if kind=='grove' else .572 if kind=='tide' else 1.071,
                  13 if count<10 else 9)
    if kind=='star':
        # Spiralling rows of disc florets surround a living, golden stigma.
        g.pod(o+up*.118,(.727,.323,.727),deep,pollen,29,9,.15,.021,up,0,12)
        for j in range(129):
            a=gold*j
            radius=sqrt(j/129)*.672
            h=.298*sqrt(1.-(radius/.737)**2)
            pos=o+flat(a)*radius+up*(.119+h)
            d=(pos-o+up*.316).normalized()
            ca=mix(veil,deep,.718*(1.-radius))
            cb=mix(rim,pollen,.313*(1.-radius))
            g.pod(pos,(.071,.096,.067),ca,cb,5,4,.263,.021,d,5)
        amount=29
    else:
        g.pod(o,(.361,.381,.361),deep,veil,19,9,.21,.021,up,5,12)
        amount={'tide':39,'grove':19,'ember':26}[kind]
    for i in range(amount):
        a=i*gold
        d=flat(a)
        q=up.cross(d)
        origin=o+d*.193
        height=r(.653,1.118)
        width=r(.366,1.037)
        if kind=='ember':height*=1.167
        if kind=='star':
            height*=.767
            width*=.983
            origin+=d*.239
        if kind=='tide':width*=.673
        path=[]
        for j in range(8):
            t=j/7
            spread=t*width+.084*sin(t*pi)
            path.append(origin+up*(t*height+.171*sin(t*pi))+
                        d*spread+q*(.148*t*sin(a*3.91)))
        g.cane(path,[.031,.027,.024,.021,.019,.017,.014,.009],
               deep,pollen,5,.019,.051,False,.087,.176)
        anther=path[-1]
        d2=(q+up*r(-.463,.438)).normalized()
        # The anther splits into paired curved sacs with a pollen seam.
        for sign in (-1.,1.):
            at=anther+d*.023*sign
            g.pod(at,(.031,.103,.029),pollen*.684,rim,7,5,-.107,.051,d2,2)
        if i%3==2:g.pod(anther+d2*.106,.017,pollen,lit,5,4,-.31,.051,d2)
    # Receptacle terminates under the detached pollinium, maximally
    # expanded radius .57, without touching the hovering seed at low tide.
    for i in range(4):
        a=i*tau/4
        path=[o,o+up*.331+flat(a)*.139,o+up*.49+flat(a+.17)*.172,
              o+up*.589+flat(a+.38)*.125]
        g.cane(path,[.151,.093,.066,.021],deep,lit,7,.021,.031,False,.086,-.176)
        g.pod(path[-1],(.099,.073,.103),veil,lit,9,6,-.271,.031,up,4,12)

def bloom(kind):
    g=finds.make('shrine '+kind)
    colors=tuple(map(colour,COLORS[kind]))
    o=underplant(g,kind,colors)
    approach(g,kind,colors)
    g.woody=False
    coronet(g,kind,o,colors)
    return g.data()

def produce(key):
    group,_,kind=key.partition('_')
    if group=='bloom':return bloom(kind)
    if group=='bud':return seed(kind)
    return None

