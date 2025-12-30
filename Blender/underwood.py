"""Small-scale forest floor communities and coastal shrubs.

Each meristem is attached to a point on a parent stem. The wind channel
travels along the parent by arc length, so petals and leaves follow it.
All geometry lives in Starfall.blend and shares the folded leaf atlas.
"""
from botany import colour, dirs, flat, front, gold, mix, pi, rachis, right, tau, up, zero
from math import cos, sin, sqrt

BEDS=('clubmoss','bracket','sapling')

def spores(g,base,a,h,wind=.0):
    """Orange capsules on curved hair-like stalks."""
    axis=dirs(a,1.07)
    bend=flat(a-.9)
    cap=base+axis*h
    joint=base.lerp(cap,.743)+bend*.011+up*.014
    tip=wind+.016*h/.132
    direction=dirs(a+.5,.422)
    if g.low:
        g.awn([base,joint,cap],.0043,'5b3522','994425',wind,tip,bend)
        # One orange capsule per pair is still visible beyond ten metres.
        g.blade(cap,direction,.041,.009,'6a3519','c48e39',a,-.007,1,.24,tip,tip+.001,12,.126)
        return
    g.cane([base,joint,cap],[.0027,.0017,.0012],'5b3522','994425',3,wind,tip)
    g.pod(cap+direction*.016,(.005,.018,.006),'6a3519','c48e39',4,3,.126,tip,direction,2,12,.177)
    g.awn([cap+direction*.032,cap+direction*.036-up*.009],
          .0027,'985726','a88b42',tip,tip+.001,bend)


def moss(g,p,angle,k,count,green):
    """A mat of overlapping sprays, taller on the protected side."""
    f=g.f.uniform
    for u in range(count):
        a=gold*u+angle
        t=(u+.33)/count
        size=k*f(.096,.177)
        base=p+flat(a)*k*.093*t-up*.013
        for v in range(3):
            axis=dirs(a+v*1.267,f(.667,1.392)-t*.39)
            color=green if (u+v)%3 else '88713a'
            if g.low:
                if v!=(u*2)%3:continue
                size*=1.183
                width=size*(.368+.071*v)
            else:width=size*(.219+.071*v)
            g.blade(base,axis,size,width,'1a261a',color,
                    .119*sin(a+.421*v) if g.low else a+.421*v,-size*.269,1,.351,.0,.014,
                    chart=(24+u%2) if v else 5)


def clubmoss(g):
    f=g.f.uniform
    for j in range(8):
        a=gold*j
        start=flat(a)*f(.034,.238)-up*.009
        end=start+flat(a+.43)*.151+up*.067
        frond=[start,end-up*.056-flat(a+.2)*.079,end,end+dirs(a-.613,.57)*.069]
        if g.low:g.awn([start,end,frond[-1]],.017,'392821','62702b',.0,.013,flat(a+.87))
        else:g.cane(frond,[.013,.007,.004,.001],'392821','62702b',3,.0,.013)
        moss(g,start,a,f(.961,1.321),7,'5c742c' if j%3 else '698142')
        for v in range(3):
            if g.low and v==0:continue
            d=dirs(a+v*gold,.78)
            g.blade(frond[v+1],d,.106,.031,'2e4220','778e49',v*.24,
                    -.028,1,.14,.0043*(v+1),.019,chart=24+v%2)
        if j>3:continue
        for i in range(2):
            h=f(.152,.271)
            if not g.low or i==j%2:spores(g,start,a+.984*i,h)
    # Spent pinnae lie amongst the youngest plants.
    for i in range(9):
        a=gold*i
        p=flat(a)*f(.198,.293)
        g.blade(p,dirs(a+.81,f(.31,.66)),.146,.038,'392817','6e4b23',
                f(-.33,.24),-.071,1,.311,.0,.004,chart=(5,13,25)[i%3])


def fan(g,base,a,k,age):
    """Scalloped turkey-tail fungus. Its pore-bearing underside curves
    into the narrow cream growth line around an older, banded margin.
    """
    count=4 if g.low else 14 if age<2 else 11
    for j,(v,h,col) in enumerate((
            (.014,.084,'352620'),(.417,.186,'5a3525'),(.731,.119,'946035'),
            (.883,.069,'462c24'),(1.,.038,'b59f68'),(.942,-.014,'916d49'),
            (.041,-.083,'644332'))):
        if g.low and j not in (0,2,4,6):continue
        b=len(g.v)
        for i in range(count+1):
            t=i/count
            u=(t-.5)*2.843
            lobe=sin(5.917*u+a)*.054+cos(u*10.43-7.32*a)*.032
            rim=1.+lobe+.087*sin(3.2*u+age)
            bend=.071*sin(2.71*u+a)+.039*sin(5.16*u+a*3)
            point=base+k*(flat(a+u)*v*rim+up*(h+v*bend))
            color=colour(col)*(.923+.049*lobe+.097*sin(7.14*t+age))
            g.pt(point,color,.0,t,32.+.999*j/6,.147)
        if j:g.strip(b-count-1,count+1)


def bracket(g):
    """Split deadwood with three ages of brackets, moss and flaking bark.
    Contact is built into each piece rather than sampled from nearby trees.
    """
    f=g.f.uniform
    path=[-right*.617-up*.046,-right*.461+up*.063,-right*.181+up*.109-front*.052,
          right*.221+up*.061-front*.059,right*.519+up*.061,right*.681-up*.023+front*.031]
    radii=[.101,.141,.153,.136,.117,.057]
    g.cane(path,radii,'231e18','423223',6 if g.low else 11,.0,.0,True,.171,.036,-.531)
    for j in range(1 if g.low else 0,8,4 if g.low else 1):
        a=pi*(.136+j*.109)
        direction=front*cos(a)+up*sin(a)
        channel=[p+direction*width*(.947+.096*sin(j*11.62+i)) for i,(p,width) in enumerate(zip(path,radii))]
        g.awn(channel,.018,'281f16','584330',.0,.0,right.cross(direction),4)
    for j in range(3):
        a=j*gold+.21
        p=path[2+j]
        d=dirs(a,f(.612,1.123))
        tip=p+d*f(.181,.294)+flat(a+.917)*.077
        if g.low:
            g.cane([p,tip,tip+d*.026-up*.028],[.067,.034,.001],'382c21','8b6e44',3,.0,.0,True,.169)
        else:g.cane([p,p+d*.121,tip,tip+flat(a+.391)*.031-up*.019],[.067,.047,.031,.014],
                    '382c21','8b6e44',6,.0,.0,True,.169)
        # Short, green shoots share the broken limb on both models.
        for k in range(3):
            if g.low and k:continue
            origin=tip-d*(.047+.012*k)
            g.blade(origin,dirs(a+k*gold,.947),.109 if k else .131,.039,
                    '243321','727b45',k+.13,-.027,1,.181,.0,.011,chart=24+k%2)
        for i in range(3):
            axis=(d+flat(a+gold*i)*.547).normalized()
            point=tip+axis*f(.017,.053)
            if g.low:
                if i==j:g.awn([tip,point],.019,'50422e','b59457',.0,.002,d.cross(up),4)
            else:g.awn([tip-d*.031,tip,point],.013,'50422e','b59457',.0,.002,d.cross(up),4)
    # Pull the margins of each mushroom under the bark.
    for i,(index,blend,a,h,r) in enumerate(((1,.77,1.531,.09,.237),
           (2,.287,1.881,.117,.194),(2,.746,1.017,.061,.136),(3,.451,-1.713,.09,.159),
           (1,.439,1.64,.047,.124))):
        center=path[index].lerp(path[index+1],blend)
        fan(g,center+flat(a)*.062+up*h,a,r,i)
    for i in range(4):
        p=path[1+i]+up*(radii[1+i]*.86)
        moss(g,p,i*.81,.839,6,'727c36' if i%2 else '5e7336')
        if i%2:spores(g,p,i*1.81,f(.107,.169))


def sapling(g):
    """A twisted juvenile with fused older branches, spreading shade
    leaves, clustered catkins and a paler brush of spring growth.
    """
    f=g.f.uniform
    dark='30271f'
    bark='725330'
    green='29391d'
    yellow='899346'
    path=[-up*.073,up*.16-right*.041,up*.379+front*.076,
          up*.592+right*.103,up*.911+front*.042,up*1.118+right*.079,up*1.289+right*.113]
    g.cane(path,[.042,.029,.021,.016,.013,.009,.003],dark,bark,3 if g.low else 6,.0,.069,True,.084)
    bends=rachis(path,0,.069)
    for j in range(11):
        a=j*gold+.19
        index=j//2+1
        p=path[index]
        size=f(.237,.439)*(1.-j*.047)
        d=dirs(a,.311+.054*j)
        joint=p+d*size+up*.019
        top=joint+dirs(a+.467,.781)*size*.771
        arm=[p,joint,top]
        flex=rachis(arm,bends[index],bends[index]+.029)
        if g.low:g.awn(arm,.019,dark,bark,flex[0],flex[-1],flat(a+1.67))
        else:g.cane(arm,[.017,.009,.001],dark,bark,4,flex[0],flex[-1],True)
        for i in range(6):
            n=0 if i<2 else 1
            t=[.41,.81,.07,.37,.63,.95][i]
            origin=arm[n].lerp(arm[n+1],t)
            w=mix(flex[n],flex[n+1],t)
            turn=a+(-1 if i%2 else 1)*f(.634,1.117)
            axis=dirs(turn,f(.219,1.01)+.032*j)
            k=f(.131,.207)*(1.+.26*sin(a))
            chart=14 if i%3 else 20+j%2
            roll=f(-.55,.411)
            if g.low and i==4:continue
            if g.low:k*=1.142
            g.blade(origin,axis,k*(1.43 if chart>=16 else 1.),k*.347,green,
                    yellow if i%2 else '5e7431',roll,-k*.431,1 if g.low else 2,.302,w,w+.018,chart=chart)
        for u in range(3):
            d=dirs(a+gold*u,.314+.34*u)
            g.blade(top,d,f(.141,.251),.059,green,'788a3c',u*.256,-.054,
                    1 if g.low else 2,.287,flex[-1],flex[-1]+.01,chart=14 if u<2 else 2)
        if j%3==0:
            tip=top+dirs(a,-1.12)*.117
            if g.low:
                g.blade(top,tip-top,.134,.027,'633728','b98443',j*.17,-.014,1,.123,
                        flex[-1],flex[-1]+.014,chart=14)
                continue
            g.cane([top,tip],.004,bark,'ab8241',3,flex[-1],flex[-1]+.01)
            for i in range(4):
                axis=dirs(i*gold+a,-1.31)
                point=tip.lerp(top,.206*i)
                g.blade(point,axis,.066,.021,'633728','b98443',i*.127,-.01,1,.123,
                        flex[-1]+.01*(1.-.206*i),flex[-1]+.014,chart=14)
    for i in range(4):
        angle=gold*i
        q=path[1]+flat(angle)*.066
        root=[path[1],q-up*.087,q+flat(angle)*.138-up*.217]
        if g.low:g.awn(root,.033,dark,bark,bends[1],.0,flat(angle+1.41),4)
        else:g.cane(root,[.029,.013,.002],dark,bark,4,bends[1],.0,True)


def ashbrush(g):
    """Charred lower reaches carry a flush of silver narrow leaves.
    Coppery, spent bracts linger at the ends of the flowering spurs.
    """
    f=g.f.uniform
    char='1e1b1a'
    bark='78513a'
    for j in range(7):
        a=j*gold+.114
        p=flat(a)*f(.016,.103)-up*.083
        h=f(.531,1.19)
        d=flat(a)
        q=p+d*f(.18,.593)+up*h+front*.161
        mid=p.lerp(q,.439)+d*.102-right*.133
        points=[p,p.lerp(mid,.523)-d*.036,mid,mid.lerp(q,.617)+front*.111,q]
        g.cane(points,[.034,.023,.017,.008,.004],char,bark,3 if g.low else 6,.0,.039,True,.103)
        weights=rachis(points,.0,.039)
        for k in range(1,5):
            b=gold*k+a
            start=points[k]
            direction=dirs(b,f(.39,1.149))
            size=f(.139,.271)
            tip=start+direction*size
            w=weights[k]
            if g.low:g.awn([start,tip],.013,char,bark,w,w+.016,flat(b+1.7))
            else:g.cane([start,tip],[.012,.002],char,bark,3,w,w+.016)
            for i in range(6):
                t=i*.178
                pos=start.lerp(tip,t)
                weight=w+.016*t
                ray=dirs(b+gold*i,1.137-t*.644)
                color='746b4e' if i%2 else 'a47443' if k==4 else '69705d'
                height,width=size*f(.629,.913),size*f(.101,.189)
                if g.low:
                    if i%2:continue
                    height*=1.21
                    width*=1.559
                g.blade(pos,ray,height,width,char,color,i*.713,
                        -.023,1,.243,weight,weight+.013,chart=1 if i%3 else 7)
            if k>2 and j%3:
                for i in range(6):
                    axis=dirs(i*tau/6+b,f(.39,1.038))
                    if g.low and i%2:continue
                    g.blade(tip,axis,.079,.022,'462421','9f4f2a' if i%2 else 'a37439',
                            i*.633,-.011,1 if g.low else 2,.311,w+.016,w+.026,6,.173,chart=9)
                if g.low:continue
                g.pod(tip+up*.019,(.014,.034,.015),'60351d','bb8755',4,3,.171,w+.016,up,3)


def saltwort(g):
    """Salt-grown jointed shoots with overlapping pairs of scales.
    The main tuft is dusty blue-green, older side shoots bruise crimson.
    """
    f=g.f.uniform
    dark='223128'
    bark='786449'
    for j in range(9):
        a=j*gold
        p=flat(a)*f(.031,.229)-up*.057
        h=f(.31,.749)
        end=p+flat(a)*h*f(.317,.721)+up*h
        elbow=p.lerp(end,.592)+flat(a-.78)*h*.074
        nodes=[p,elbow,end,end+dirs(a+.713,1.156)*.071]
        if g.low:g.awn(nodes,.021,dark,'526a4f',.0,.037,flat(a+1.288))
        else:g.cane(nodes,[.018,.013,.008,.003],dark,'526a4f',4,.0,.037)
        weights=rachis(nodes,.0,.037)
        for i in range(5):
            t=.247+.158*i
            w=weights[1]*t
            if g.low and i%2:continue
            g.blade(nodes[0].lerp(elbow,t),dirs(i*gold+a,.879),.118,.031 if g.low else .022,
                    '20301f','506543',i*.637,-.024,1 if g.low else 2,.472,w,w+.013,chart=1)
        for index in range(3):
            t=.458 if index==0 else .847
            origin=nodes[index].lerp(nodes[index+1],t)
            b=a+index*gold
            wind=mix(weights[index],weights[index+1],t)
            tip=origin+dirs(b,.871+index*.243)*f(.094,.21)
            if g.low:g.awn([origin,tip],.019,bark,'668564',wind,wind+.013,flat(b+1.374))
            else:g.cane([origin,tip],[.013,.004],bark,'668564',3,wind,wind+.013)
            for i in range(6):
                t=i/6
                angle=gold*i+b
                d=dirs(angle,.58+t*.763)
                size=f(.066,.129)*(1.-t*.297)
                base=origin.lerp(tip,t)
                flex=wind+t*.013
                color='95453f' if (j*3+index)%5==0 else '647151' if i<2 else '7d9980'
                if g.low:
                    if (i+index)%3==1:continue
                    size*=1.172
                g.blade(base,d,size,size*(.367 if g.low else .291),'344536',color,i*.821,-.026,1 if g.low else 2,.659,flex,flex+.009,
                        chart=4 if i%2 or i<2 else 1)
            if index==2 and j%3:
                for k in range(5):
                    axis=dirs(k*tau/5+a,.769)
                    g.blade(tip,axis,.057,.027 if g.low else .021,'4a4457','9fa1a9',.211,-.019,1 if g.low else 2,.241,
                            wind+.013,wind+.018,6,.19,chart=8)
                if not g.low:g.pod(tip+up*.012,.008,'664432','cda14f',4,3,.199,wind+.013)


def stonecrop(g):
    """Pairs of powdery, rounded leaves and tiny five-pointed stars.
    A few leaves redden where the coarse rock warms during the day.
    """
    f=g.f.uniform
    for j in range(5):
        a=j*gold
        p=flat(a)*f(.066,.311)-up*.047
        h=f(.161,.267)
        d=flat(a)
        end=p+d*.062+up*h
        joint=p+d*.142+up*h*.47
        if g.low:g.awn([p,joint,end],.018,'43351d','728447',.0,.017,flat(a+.839))
        else:g.cane([p,joint,end],[.016,.011,.006],'43351d','728447',4,.0,.017)
        weights=rachis([p,joint,end],.0,.017)
        for k in range(5):
            t=k*.433+.164
            u=int(t)
            mid=[p,joint][u].lerp([joint,end][u],t-u)
            bend=mix(weights[u],weights[u+1],t-u)
            for i in range(3):
                axis=dirs(gold*k+i*tau/3+j*.613,.463+k*.159)
                length=f(.081,.176)*(1.-k*.096)
                dye='81543b' if k<2 and (j+i)%3==0 else '78844a' if k%2 else '84925e'
                if g.low:length*=1.076
                g.blade(mid,axis,length,length*(.461 if g.low else .4),'284024',dye,.169,-length*.356,
                        1 if g.low else 3,.56,bend,bend+.007,chart=4)
        if j%2:continue
        fork=end+dirs(a,1.231)*.099
        if g.low:g.awn([end,fork],.009,'554126','8d5a37',.017,.027,flat(a-.529))
        else:g.cane([end,fork],[.006,.003],'554126','8d5a37',3,.017,.027)
        for i in range(4):
            axis=dirs(a+gold*i,.417+i*.271)
            q=fork+axis*f(.042,.079)
            if g.low:g.awn([fork,q],.007,'533525','7e422f',.027,.032,axis.cross(up).normalized())
            else:g.cane([fork,q],.004,'533525','7e422f',3,.027,.032)
            for k in range(5):
                ray=dirs(a+k*tau/5,f(.189,.687))
                g.blade(q,ray,.049,.013,'7f3531','ca846b' if j==0 else 'c8a365',.117,-.008,
                        1,.168,.032,.036,6,.163,chart=9)
            if not g.low:g.pod(q+up*.009,(.008,.011,.009),'7d3f25','d9b35f',3,3,.13,.032)


def litter(g,coast):
    """Wrack has paired air sacs, fallen leaves are threaded with twigs."""
    f=g.f.uniform
    if coast:
        for j in range(3):
            a=gold*j
            p=flat(a)*.317-up*.02
            end=p+flat(a+1.926)*f(.322,.599)+up*.024
            mid=p.lerp(end,.53)+up*.049
            if g.low:g.awn([p,mid,end],.021,'332516','73612a',.0,.0,flat(a+.38)+up*.554,taper=.691)
            else:g.cane([p,mid,end],[.014,.011,.004],'332516','73612a',4)
            for i in range(6):
                q=(p.lerp(mid,i/3) if i<3 else mid.lerp(end,(i-3)/3))
                axis=dirs(i*gold+a,.313)
                size=f(.171,.339)
                bend=flat(i*gold+1.65)*size*.276
                g.blade(q,axis,size,.044 if g.low else .039,'402e1c','776735',.14,-.057,
                        (2 if i%3==2 else 1) if g.low else 3,.23,.0,.0,2,.197,bend.x,1.461,chart=7)
                if i%3==1:
                    if g.low:g.grain(q-axis*.016,q+axis*.044,.023,'4f3c22','8b7531',.0,.0,.138)
                    else:g.pod(q+axis*.014,(.017,.03,.021),'4f3c22','8b7531',4,3,.138,.0,axis)
        return
    for i in range(23):
        a=f(-3.,3.)
        p=right*f(-.553,.557)+front*f(-.241,.208)-up*.003
        if not i%6:
            axis=dirs(a,.087)
            length=f(.166,.59)
            elbow=p+axis*length*.561+up*.016
            middle=p+axis*length
            stalk=[p-up*.013,elbow,middle,p+axis*length*1.31-up*.047]
            spur=[elbow,elbow+dirs(a+.78,.187)*length*.342]
            if g.low:
                g.awn(stalk,.029,'3b2920','63462c',.0,.0,flat(a+1.371)+up*.816,4,taper=.667)
                g.awn(spur,.018,'403326','654d38',.0,.0,flat(a+2.073),4,taper=.672)
            else:
                g.cane(stalk,[.017,.026,.009,.003],'3b2920','63462c',4,bark=True)
                g.cane(spur,.014,'403326','654d38',3,bark=True)
        else:
            size=f(.116,.311)
            shade=['83532d','716430','7e492b','81542c'][i%4]
            g.blade(p,dirs(a,f(.27,.584)),size,size*f(.117,.314),'341f18',shade,f(-.36,.371),
                    -.047,(2 if size>.251 else 1) if g.low else 3,.311,.0,.0,wave=1.061,chart=(14,13,2,5,1)[i%5])


COMMUNITY={'clubmoss':clubmoss,'bracket':bracket,'sapling':sapling,
           'saltwort':saltwort,'ashbrush':ashbrush,'stonecrop':stonecrop}

