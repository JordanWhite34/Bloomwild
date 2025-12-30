"""Nests of the valley. Structure, liner, live shoots and separate clutches.

The intact and hatched eggs have the same origin. The bower and the opened
shells remain in the world as the family grows and the fruit store empties.
"""
from botany import *
import finds

EXTRA=('clutch','shell','stash')

def egg(g,p,axis,width,height,c1,c2,kind,broken=False):
    """A shell tapers towards the air sac. Pigment is continuous across
    layers until the edge meets the pale fibrous lining at a torn seam.
    """
    axis=axis.normalized()
    across=axis.cross(front if abs(axis.z)<.81 else right).normalized()
    out=axis.cross(across)
    a1,a2=map(colour,(c1,c2))
    r=g.r.uniform
    large=kind=='home'
    n=72 if large else 19
    m=21 if broken else 34 if large else 13
    pear={'reef':.061,'lair':.109,'eyrie':.234,'brood':.073,'home':.151}.get(kind,.157)
    ribs={'reef':7,'lair':3,'brood':5,'bower':3,'eyrie':2}.get(kind,0)
    phase=r(.0,tau)
    colour_scale=r(.92,1.06)
    if broken:
        # An irregular fracture with short low steps between long splits.
        crack=[]
        i=0
        while i<n:
            count=g.r.randint(2,7)
            start=crack[-1] if i else .538
            end=r(.411,.677)
            for j in range(count):
                crack.append(mix(start,end,(j+1)/count)+r(-.019,.019))
            i+=count
        for j in range(n-5,n):crack[j]=mix(crack[j],crack[0],.84-(n-j)*.134)
        crack=crack[:n]+[crack[0]]
    inside=colour('ccc19d')
    lip=[]
    for layer in range(2 if broken else 1):
        scale=1.-.034*layer
        pole=g.pt(p-axis*height*scale,a1 if not layer else inside*.473,0,.5,finds.BONE if layer else finds.SHELL,.189)
        for i in range(1,m+1 if broken else m):
            b=len(g.v)
            for j in range(n+1):
                v=j/n
                a=tau*v
                t=i/m
                if broken:t=t*.563+(crack[j]-.563)*t**1.677
                y=-cos(pi*t)
                rim=sin(pi*t)
                rib=.0 if not ribs else .024*cos(ribs*a+phase+.529*y)
                q=(1.-pear*y+rib+.004*sin(a*4.1+t)*rim)*rim
                d=across*cos(a)+out*sin(a)
                at=p+(axis*(height*y)+d*(width*q)+out*(.019*y*width))*scale
                c=mix(a1,a2,.451+.616*y+.119*sin(6.33*t))
                c*=colour_scale*(.958+rib+.018*cos(2.*a+1.73*t))
                if layer:c=inside*(.482+.348*t)
                band=finds.BONE if layer else finds.SHELL
                g.pt(at,c,0,v,band+.999*t,.047 if layer else .243)
            if i==1:
                for j in range(n):
                    g.tri.extend((pole,b+j,b+j+1) if layer else (pole,b+j+1,b+j))
            else:g.strip(b-n-1,n+1,False,bool(layer))
        if not broken:
            tip=g.pt(p+axis*height+out*.019*width,a2,.0,.5,finds.SHELL+.999,.241)
            for j in range(n):g.tri.extend((b+j,b+j+1,tip))
        else:lip.append(b)
    if not broken:return
    b=len(g.v)
    for k in lip:
        for j in range(n+1):
            v=Vector(g.v[k+j][:3])
            c=mix(colour('bc9c68'),inside,.424+.386*sin(j*gold))
            g.pt(v,c,0,j/n,finds.BONE+.69,.128)
    g.strip(b,n+1)
    # Follow the fragments at the lip. A stretch of membrane remains in
    # some of the notches. No loose triangles floating above the bed.
    for j in range(0,n,5):
        p1=Vector(g.v[lip[1]+j][:3])
        p2=Vector(g.v[lip[1]+j+1][:3])
        center=(p1+p2)*.5
        d=(p-center).normalized()
        tail=center+axis*r(-.134,-.032)+d*.057
        g.awn([center,center.lerp(tail,.47)+d*.014,tail],r(.005,.019),
              'd9c89c','826548',.0,.0,(p1-p2).normalized(),finds.STRAW)
    for i in range(7):
        d=flat(i*gold)
        center=p+d*r(.214,.331)-axis*r(.148,.253)
        span=r(.06,.127)
        for j in range(4):
            t=j/3
            b=len(g.v)
            for u in [-1,0,1]:
                side=up.cross(d)
                at=center+up*(span*t)+d*(.018*sin(pi*t)-t*.061)+side*(u*span*(1.-.377*t))
                if j==3:at+=up*r(-.033,.021)
                g.pt(at,a2*(.857+.116*t),.0,.5+.5*u,finds.SHELL+.763*t,.17)
            if j:g.strip(b-3,3)

def mat(g,ca,cb,home=False,rocky=False):
    """Strips of sedge and dry hair line a broad shallow cup. Short sticks
    lodge over the longer roots at the rim rather than a perfect plait.
    """
    r=g.r.uniform
    ca,cb=map(colour,(ca,cb))
    # Floor rises towards the rim. Continuous bands soften the silhouette
    # on uneven ground without lifting the hatching point.
    n=31 if home else 23
    base=.243 if home else .194
    for radius,height in ((.002,base),(.66,base-.014),(1.13,base+.028),
                          (1.338,base+.123),(1.523,.236),(1.593,.138),(1.54,-.248)):
        b=len(g.v)
        for j in range(n+1):
            a=tau*j/n
            at=flat(a)*(radius*(1.+.043*sin(3*a)+.027*cos(5*a)))
            y=height+.036*cos(a*4.61)*radius
            c=ca*(.753+.362*y+.117*sin(a*7.))
            g.pt(at+up*y,c,.0,j/n,finds.MINERAL+.999*radius/1.61,.046)
        if radius>.004:g.strip(b-n-1,n+1)
    if not home:
        f=g.f.uniform
        for j in range(134):
            a=j*gold
            root=flat(a)*f(.472,1.262)+up*f(.238,.314)
            axis=flat(a+1.524+f(-.584,.62))
            w=f(.123,.614)
            end=root+axis*w+up*f(-.066,.092)
            g.awn([root,root.lerp(end,.541)+up*f(.022,.074),end],
                  f(.006,.019),ca*1.262,cb*f(1.127,1.539),0,.003,up.cross(axis),finds.STRAW)
    for i in range(341 if home else 118):
        a=i*gold+.213
        d=sqrt(r(.021,2.36))
        p=flat(a)*d+up*(base+r(-.016,.029)+.044*d*d)
        q=flat(a+r(.76,2.068)*(-1 if i%3 else 1))
        k=r(.089,.627)
        h=r(-.063,.088)
        c=mix(ca,cb,r(.173,.591))
        end=cb*r(.712,1.574)
        if i%7==0:
            g.blade(p,q,k,r(.026,.093),c,end,r(-1.26,.883),h,3,.357,.0,.004,chart=7)
            continue
        g.awn([p,p+q*k*.43+up*r(.013,.051),p+q*k*.7+up*h*.61,p+q*k+up*h],
              r(.006,.033),c,end,.0,.0,up.cross(q),finds.STRAW)
    if home:
        # In the shelter of the rim, fine ends fray into the nest lining.
        for i in range(17):
            p=flat(gold*i)*r(.658,1.26)+up*r(.236,.339)
            q=flat(gold*i+1.461)
            for j in range(g.r.randint(9,17)):
                start=p+q*r(-.087,.083)
                end=start+q*r(.118,.352)+flat(j*gold)*.053+up*r(.05,.17)
                g.awn([start,start.lerp(end,.4)+up*.051,end+flat(j)*.023,end+q*.057-up*.046],
                      r(.003,.008),'56472e','c9ac76',0,.003,up,finds.STRAW)
    for i in range(23 if home else 9):
        a=i*gold
        q=flat(a)
        p=q*r(1.284,1.643)
        h=r(.366,.563)
        d=flat(a+1.113)
        g.cane([p+q*.17-up*.179,p+q*.078,p+up*.181,p+up*h*.71-q*.168+d*.174,
                p+up*h-q*.178+d*.26],
               [.073,.061,.042,.031,.008],ca,cb*.89,5,.0,.0,True,.169)
    amount=28 if home else 9 if rocky else 17
    n=19 if home else 11
    for i in range(amount):
        a=i*gold+r(-.384,.264)
        turn=r(1.834,3.381)
        y=(i+.37)/amount
        branch=[]
        width=[]
        for j in range(n):
            t=j/(n-1)
            q=a+t*turn
            radius=1.673-.436*y+.091*sin(3.*q)+.046*cos(6.*q+i)
            h=.113+y*(.349 if not rocky else .241)+.047*cos(5*q+.164*i)+.062*sin(3.*q+1.731*i)
            branch.append(flat(q)*radius+up*(h+.127*(t**8 if i%3==1 else .0)))
            width.append(r(.031,.064)*(.211+.834*min(1.,3.41*min(t,1.-t))))
        g.cane(branch,width,ca*r(.81,1.19),cb*r(.612,1.119),5 if home else 4,.0,.0,True,.091)
        if i%2 and not home:continue
        origin=branch[g.r.randint(1,n-2)]
        outward=Vector((origin.x,.0,origin.z)).normalized()
        along=outward.cross(up)
        elbow=origin+outward*r(.028,.137)+along*r(.097,.241)+up*r(-.057,.123)
        end=elbow+along*r(.179,.551)+up*r(-.13,.154)
        g.cane([origin,origin.lerp(elbow,.641)-up*.042,elbow,end],
               [.024,.019,.014,.003],ca,cb,4,.0,.003,True,.134)
        if i%4==1:g.blade(elbow,along,r(.18,.349),.093,ca,cb,.371,-.12,4,.229,.003,.008,chart=2)

def wild_grass(g,p,a,k=1.):
    """Live runners anchor the bower. Upright leaves and dead sheaths
    overlap to make clumps, with the occasional drooping seed panicle.
    """
    r=g.r.uniform
    for i in range(g.r.randint(8,14)):
        v=a+i*gold
        e=r(.391,1.433)
        length=k*r(.24,1.08)
        ratio=r(.021,.188)
        tip=g.r.choice(['847338','897e4a','5a6934','a37b42','617542'])
        chart=6 if ratio<.083 else 7 if i%2 else 21
        g.blade(p-up*.043,dirs(v,e),length,length*ratio,
                '24301e',tip,r(-.77,.532),-.376*length,
                3 if i%3 else 5,.281,.0,.043,2,.157,r(-.091,.162)*k,.921,chart=chart)
    if g.r.random()<.55:
        d=flat(a)*k
        end=p+d*.241+up*.831*k
        tip=end+d*.294-up*.167*k
        g.cane([p,p+d*.089+up*.419*k,end,end+d*.174,tip],
               [.008,.007,.005,.003,.001],'554422','bd9458',3,0,.07)
        for i in range(8):
            t=i/8
            root=end+d*(t*.294)-up*(.167*t*t)*k
            g.blade(root,dirs(a+.416*sin(i*gold),t*.685-.286),.162*k,.021*k,
                    '785829','bb9058',.337,-.061*k,2,.419,.049,.083,chart=6)


def bower_blossom(g,p,d,h,weight=.0):
    """A small bunch of amber cinquefoils marks the family's home."""
    r=g.detail.uniform
    axis=(up*.461+d).normalized()
    q=axis.cross(front if abs(axis.z)<.87 else right).normalized()
    k=axis.cross(q)
    def radial(a):return q*cos(a)+k*sin(a)
    for j in range(5):
        a=j*tau/5+.13
        v=radial(a)
        g.blade(p,v+axis*r(.136,.519),h,h*r(.441,.513),
                '9f4620','f2ba53',r(-.417,.348),-.129*h,4,.33,
                weight,weight+.018,6,.275,.06*h,.712,facing=axis,chart=11)
    g.pod(p+axis*.163*h,(.356*h,.241*h,.356*h),'ac5119','e59a28',8,5,.17,weight,axis,3)
    if h>.123:
        for j in range(12):
            v=radial(j*gold)
            g.awn([p,p+axis*.312*h+v*.221*h,p+axis*.443*h+v*.363*h],
                  .044*h,'bb7024','ffc869',weight,weight+.007,v,finds.POLLEN)

def nursery():
    g=finds.make('coppiced alder')
    g.woody=True
    r=g.r.uniform
    mat(g,'382815','927044',True)
    for i in range(18):
        a=i*gold
        p=flat(a)*r(1.559,2.012)
        h=r(.142,.351)
        finds.cobble(g,p-up*.057,(h*r(1.12,1.774),h*.872,h),a,
                     '332b20',g.r.choice(['6a5e4c','847061','72624b','777158']))
        if i%3==2:
            fernlet(g,p+up*.037,a,r(.382,.826),'283420','878045',7,True)
        if i%3!=1:wild_grass(g,p,a,r(.716,1.233))
    # A pair of naturally grafted spurs. Both retreat behind the nest and
    # only one crowns it. Keep the entrance and the hatching point clear.
    for side in (-1,1):
        def p(x,y,z):return Vector((side*x,y,z))
        base=p(1.74,-.322,-.818)
        path=[base,p(1.646,.013,-.821),p(1.604,.467,-.865),p(1.722,.947,-1.025),
              p(1.481,1.361,-1.127),p(1.258,1.813,-1.096),p(1.171,2.108,-1.041),
              p(.929,2.431,-.963),p(.492,2.512,-.783),p(.261,2.529,-.611),
              p(-.114,2.683,-.539),p(-.364,2.742,-.437)]
        if side>0:
            for j in range(2,len(path)):
                path[j]+=p(.051*sin(j),.246*sin(.614*j),.217*cos(.631*j))
            path[9:]=[p(.248,2.203,-.761),p(.177,2.286,-.848),p(.097,2.313,-.879)]
        ca,cb='33271d','7c5b3e'
        radii=[.371,.37,.261,.223,.192,.161,.149,.133,.107,.077,.046,.011]
        g.cane(path,radii,ca,cb,14,0,.021,True,.216,.04,.914)
        for j in range(7):
            d=dirs(j*gold,r(-.22,.166))
            root=path[2]+d*.103
            g.cane([root,root+d*.167-up*.127,base+d*.536+up*.448,
                    base+d*.804+up*.379,base+d*1.204],
                   [.151,.172,.093,.061,.006],'432d1c','362d20',7,0,.0,True,.213)
        # Cork ridges grow into shorter branches, with small shelf fungi
        # and vines along the bark wherever they touch the damp soil.
        for i in range(7):
            a=i*gold
            strand=[path[j]+flat(a+.27*j+.143*sin(j*.73))*radii[j]*.93 for j in range(1,10)]
            g.cane(strand,[.063,.064,.053,.041,.043,.031,.023,.018,.004],
                   '362b1b','72603a',4,.0,.017,True,.119)
            if i%3==1:
                for index in range(3,8):
                    q=strand[index]
                    d=dirs(a+index*.234,r(.09,.317))
                    g.blade(q,d,r(.163,.296),.084,'21341e','666731',
                            r(-.491,.414),-.12,4,.173,.013,.037,chart=0)
        for j in range(3):
            origin=path[2].lerp(path[3],.149+.217*j)+front*.178
            shelf(g,origin,1.337+.311*j,.116+.056*sin(j+side))
        for j in range(3,11):
            origin=path[j]
            a=(pi if side<0 else .0)+r(-1.84,1.762)
            d=dirs(a,r(.359,1.13))
            length=r(.381,.883)
            start=origin+d*.119
            middle=origin+d*length*.741+up*.119
            end=origin+d*length+up*.069
            g.cane([origin,start,middle,end],[.068,.053,.027,.004],
                   ca,cb,5,.021*j/11,.044,True,.199)
            for i in range(9):
                t=i/8
                root=start.lerp(middle,t*2) if t<.5 else middle.lerp(end,2*t-1)
                e=dirs(a+i*gold,r(.214,1.071))
                l=r(.171,.678)*(1.15-.36*t)
                color=g.r.choice(['738138','656732','b78a36','95833e','586539'])
                chart=g.r.choice([18,21,27,29,0,4])
                g.blade(root,e,l,l*r(.166,.354),'20301e',color,r(-1.233,.789),-.47*l,
                        4,.214,.021+.023*t,.083,2,.227,.084*sin(i*5.73),.932,chart=chart)
            if j in (5,8,10):g.falling(middle,.119,r(.361,.727),.119,'37401f','a87539',9,.041,True,a)
            if j in (5,7,8) and side==1:fernlet(g,origin,1.11,r(.447,.733),'28351d','948e42',8)
        for j in range(7 if side==1 else 4):
            index=g.r.choice([3,4,4,5,6,7])
            d=dirs(r(.648,2.517),r(.041,.687))
            origin=path[index]+front*radii[index]*.697
            length=r(.193,.413)
            middle=origin+d*length*.73+up*.057
            head=origin+d*length
            g.cane([origin,middle,head],[.016,.009,.004],'3f3c17','97803a',4,.013,.031)
            bower_blossom(g,head,d,r(.07,.171),.031)
            for k in (-1,1):
                g.blade(middle,dirs(.743*k+1.48,.398),.184,.066,'353c21','76883c',
                        r(-1.236,1.713),-.093,3,.251,.027,.051,chart=4)
    # A few old flight feathers are tucked into the rim.
    for i in range(4):
        a=gold*i+.624
        o=flat(a)*r(.87,1.119)+up*r(.311,.388)
        finds.feather(g,o,dirs(a+1.173,.312),flat(a),r(.4,.527),.091,
                      '423329','8a6240','b09075','745534',(.242,-.177),False,.009,.6)
    return g.data()

def shell(broken):
    g=finds.make('night eggs')
    egg(g,up*.631,up,.344,.494,'6e6348','d3c89c','home',broken)
    return g.data()

def stash():
    g=finds.make('first harvest')
    for i in range(3):
        p=flat(i*tau/3)*.183+up*(.37 if i==2 else .247)
        d=dirs(i*tau/3,1.27)
        finds.windfall(g,p,[.2,.191,.216][i],d,.173,True)
    return g.data()

def produce(key):
    if key=='nest':return nursery()
    if key in ('clutch','shell'):return shell(key=='shell')
    if key=='stash':return stash()
    return None


def copse(g,kind,ca,cb):
    """Low tunnels opening towards the nest. Fungus gardens, banks of
    living willow and the old ribs of a beached animal share the footprint.
    """
    r=g.r.uniform
    n=5 if kind=='brood' else 9
    for i in range(n):
        f=i/(n-1)
        a=-2.883+f*2.663+r(-.131,.117)
        q=flat(a)
        p=q*r(1.244,1.537)
        h=(.876+.683*sin(pi*f))*r(.831,1.117)
        if kind=='brood':
            w=r(.333,.597)
            cap(g,p,h,w,.131,('392e31','937055','652d42','b87947'),False,True)
            continue
        if kind=='warren':
            turn=flat(a+1.57)
            path=[p-up*.267,p,p+up*.394*h,p*.894+up*h*.724+turn*.137,
                  p*.711+up*h,p*.293+up*h*1.031,p*.133+turn*.246+up*h*.918]
            g.cane(path,[.233,.293,.239,.186,.091,.059,.013],ca,cb,8,.0,.011,True,.187)
            for k in range(2,6):
                leaf=path[k]
                for j in range(4):
                    d=dirs(a+r(-1.551,1.742),r(.127,1.03))
                    l=r(.346,.681)
                    g.blade(leaf,d,l,r(.096,.236),'27331f','6a6f37',
                            r(-1.4,1.324),-.46*l,3,.211,.007,.032,2,.314,
                            .159,.811,chart=g.r.choice([2,5,19,21,29]))
            if i%3==1:
                g.falling(path[-1],.147,h*.413,.117,'323c26','6a8246',8,.013,False,a)
            shelf(g,path[2]+q*.237,a,r(.097,.186))
        else:
            rib=[p-up*.261,p,p+up*h*.314,p*.989+up*h*.67,p*.812+up*h*.877,
                 p*.471+up*h,p*.319+up*h*.951]
            if i in (1,5):rib=rib[:-2]
            finds.stem(g,rib,[.133,.157,.13,.101,.074,.059,.031][:len(rib)],
                       '43362a','c3af84',9,finds.BONE,.136,.523,.113)
            for j in (2,3):
                origin=rib[j].lerp(rib[j+1],r(.261,.793))
                d=dirs(a,.147)
                tip=origin+d*r(.153,.264)
                g.cane([origin,tip,tip+up*r(.058,.189)],[.067,.049,.004],ca,cb,6,0,0,True)
            for j in range(5):
                g.blade(p,dirs(a+gold*j,r(.277,1.412)),r(.418,.979),.049,
                        '3f281e','936746',.341,-.147,3,.384,.0,.037,chart=7)

def eyrie(g,kind,ca,cb):
    r=g.r.uniform
    warm=kind=='bower'
    for s in (-1,1):
        for j in range(4):
            h=r(1.386,2.916)*(1.-.071*j)
            p=Vector(((.739+.173*j)*s,-.021,-1.032+.239*j))
            inward=right*(-s)
            path=[p-up*.179,p+up*.317,p+up*.49*h-inward*.189,
                  p+up*.736*h+front*.143,p+up*.876*h+inward*.184,
                  p+up*h+inward*(.219+.164*j)]
            if not warm:
                for k in range(2,len(path)):path[k]-=inward*.087*(k-1)
            g.cane(path,[.137,.121,.104,.076,.046,.008],ca,cb,7,.0,.023,True,.174)
            if warm:
                # Creepers grow around the bower. Only one side is covered
                # in flowers, the other keeps the oldest berries as beads.
                origin=path[-1]
                g.falling(origin,.139,h*.439,.116,'4e4623','a88b51',8,.023,s<0,j*gold)
                for i in range(9):
                    v=i/8
                    q=path[3].lerp(origin,v)
                    d=dirs(1.57+i*gold,r(.33,1.284))
                    g.blade(q,d,r(.292,.543),r(.063,.196),'3b3a26','958036',
                            r(-1.671,1.91),-.247,3,.247,.022,.066,2,.277,.096,.753,chart=18+i%2)
                for i in range(3 if j%2 else 1):
                    d=dirs(.31+gold*i,r(.217,1.034))
                    start=path[-2]
                    end=start+d*.316
                    g.cane([start,end],[.027,.006],ca,cb,4,.019,.037)
                    bower_blossom(g,end,d,r(.113,.189),.037)
            else:
                origin=path[3]
                d=dirs(.113 if s>0 else 2.89,r(.771,1.241))
                across=d.cross(front)
                finds.feather(g,origin,d,across,h*.361,.143,'3f2f26','ab845b','c5b691',
                              '546052',(.134,.142),False,.037,.743)
                for i in range(6):
                    q=path[2].lerp(path[3],i/6)
                    d=dirs(i*gold,.72)
                    g.blade(q,d,r(.259,.726),.131,ca,cb,i,-.247,3,.276,.017,.053,chart=7)
                # Frayed grass streamer caught on a broken spur.
                for i in range(7):
                    a=gold*i
                    t=path[-1]
                    d=flat(a)*r(.094,.241)
                    g.awn([t,t+d*.561-up*.106,t+d*.48-up*.364,
                           t+d-up*r(.44,.713)],.012,ca,'b59f78',.023,.073,d,finds.STRAW)


def nestshells(g):
    r=g.r.uniform
    for j in range(4):
        a=j*gold+.418
        p=flat(a)*1.064+up*.291
        finds.shell(g,p,r(.213,.363),a,False)
    for j in range(8):
        a=gold*j
        p=flat(a)*1.462
        axis=dirs(a,1.371)
        thick=r(.036,.073)
        k=r(.397,1.071)
        path=[p-up*.186,p,p+up*.367*k,p+axis*k*.779,p+axis*k]
        g.cane(path,[thick,thick,thick*.83,thick*.67,.016],
               '503328','a56e52',6,.0,.032,False,.216)
        for i in range(4):
            d=dirs(a+i*gold,r(.221,1.017))
            start=path[2 if i%2 else 3]
            end=start+d*r(.147,.643)
            g.cane([start,start.lerp(end,.82)+up*.039,end,end+up*.143],
                   [.041,.031,.026,.012],'714330','af6b4d',5,0,.037)
            g.pod(end+up*.144,(.047,.126,.041),'823e38','bd7651',6,4,.174,.037,up,3)
            for k in range(4):
                offset=dirs(k*gold,1.169)*.142
                g.awn([end+up*.211,end+up*.217+offset*.71,
                       end+up*.171+offset],.008,'913e29','d98656',.037,.061,front,finds.POLLEN)

def nest(kind):
    g=finds.make(kind)
    r=g.r.uniform
    palette={
        'warren':['352621','896b45','b6a377'],
        'bower':['472d23','a36d39','d4ad64'],
        'ring':['302b26','7f5e42','9d9274'],
        'reef':['233939','43625b','8cafa1'],
        'brood':['322a30','705168','ad8496'],
        'lair':['291f1c','674533','a36e48'],
        'eyrie':['2e2725','886546','b5baac']
    }
    ca,cb,glaze=map(colour,palette[kind])
    rocky=kind in ('ring','lair','reef')
    mat(g,ca,cb,False,rocky)
    if rocky:
        for i in range(17):
            a=i*gold
            p=flat(a)*r(1.333,1.726)-up*.073
            w=r(.19,.371)
            h=r(.183,.591)
            light='536259' if kind=='reef' else g.r.choice(['6a614f','796653','807059'])
            finds.cobble(g,p,(w,h,w*1.188),a,ca,light,7)
    if kind in ('warren','brood','lair'):copse(g,kind,ca,cb)
    if kind in ('bower','eyrie'):eyrie(g,kind,ca,cb)
    if kind=='reef':nestshells(g)
    if kind=='ring':
        # Striated volcanic stakes interrupt an otherwise very low nest.
        for i in range(22):
            a=i*gold
            p=flat(a)*r(1.292,1.438)
            d=dirs(a,r(.82,1.263))
            h=r(.314,.781)
            q=p+d*h
            finds.stem(g,[p-up*.237,p,p+d*h*.622,q,q*.99+up*.019],
                       [.113,.167,.116,.081,.003],ca,cb*.796,6,finds.MINERAL,.047,.421,.232)
    for i in range(8):
        a=gold*i
        p=flat(a)*r(1.317,1.611)
        k=r(.392,.827)
        if i%2==0:fernlet(g,p,a,k,'292e20','74773b',6,False)
        else:wild_grass(g,p,a,k)
    count=3 if rocky else 4
    for i in range(count):
        a=i*tau/count+.237
        k=r(.867,1.161)
        p=flat(a)*(.389+.028*(i%2))+up*(.183+.287*k)
        d=dirs(a,r(1.086,1.42))
        h=(.286 if kind in ('brood','reef') else .381 if kind=='eyrie' else .337)*k
        w=(.271 if kind=='reef' else .199 if kind=='eyrie' else .228)*k
        egg(g,p,d,w,h,glaze*.619,glaze*1.093,kind)
    return g.data()

