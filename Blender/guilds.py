"""Weathered stone, estuary woodland and sulfur-vent flora.
Two resolutions share profiles & branch points, with separate seeds for
fine cracks and pinnae. The world places them according to their habitat.
"""
from botany import *
import underwood
from math import floor
from random import Random

PILLARS=('spire','basalt','needle','hoodoos','vents')
BOULDERS=('crags','shale','flint','sandstone','tufa','slate')
TREES=('wetwood','rustcrown','smoketree')
GROUND=('sedge','cradle','prairie','ashbrush','coalblossom','saltwort','cascade','stonecrop','wrack','lint','rock','scatter','heath','sorrel','oats','fieldfern')+underwood.BEDS
MODELS=[k+suffix for k in PILLARS+BOULDERS+TREES for suffix in ('','_far')]+['flora_'+k for k in GROUND]
import bedforms

def escarpment(g,base,profile,width,deep,axis,dark,light,n=7,phase=0.,noise=.107,offset=zero,angle=.0,shade=None):
    """Ring loft with a consistent chipped bevel at each change of plane."""
    low=g.low
    profile=list(profile)
    col=colour(dark)
    high=colour(light)
    start=flat(angle)
    cross=start.cross(up)
    # A tiny seed, fixed across resolutions, defines fracture directions.
    drift=Vector((offset.x,0,offset.z))
    a0=phase+offset.y
    corners=[]
    for j in range(n):
        a=tau*j/n
        a+=noise*(.74*sin(j*13.17+phase*5.12)+.59*cos(7.113*j+phase))
        k=1.+noise*(1.04*sin(phase+j*21.216)+.96*cos(j*2.183+phase*3.941))
        corners.append((start*width*cos(a)+cross*deep*sin(a))*k)
    m=1 if low or max(width,deep)<.134 else 2
    sides=n*m
    steps=len(profile)
    for j,(u,radius) in enumerate(profile):
        b=len(g.v)
        frac=j/(steps-1)
        h=axis*u
        for k in range(sides):
            l=int(k/m)
            q=k/m
            loc=corners[l]
            if m==2:
                edge=corners[(l+(-1 if k%2==0 else 1))%n]
                loc=loc.lerp(edge,.048+noise*(.667+.4*sin(k*28.128+a0)))
            split=.72*sin(q*5.722+u*13.621+phase)*cos(q*.381+u*5.31)
            bias=cos(.11+q*3.487+phase+u*.73)
            seam=cos(l*21.426+phase*2.436)
            irregularity=noise*.82*split
            v=loc*radius*(1.+irregularity)
            erosion=(.227*seam+.417*bias+split*.27)*noise*min(1.,width)*radius
            shift=loc.dot(drift)*radius
            v.y+=erosion+shift
            tint=col.lerp(high,sat(.068+.74*frac+.212*seam+.136*split))
            if shade is not None:tint=tint.lerp(colour(shade),smooth_top(frac+.042*split))
            g.pt(base+h+v,tint*(.94+.102*seam+.086*bias+.044*split))
        if j:g.strip(b-sides,sides,True,True)
    # Radial caps let the facets on the rim meet a broken crown.
    origin=base+axis*profile[-1][0]
    j=g.pt(origin+up*.011,high if shade is None else shade)
    for k in range(sides):g.tri.extend((b+k,j,b+(k+1)%sides))

def smooth_top(v):return ease(sat((v-.699)*3.14))

def produce(key):
    k=key.removesuffix('_far').removesuffix('_vista').removesuffix('_field')
    g=DistantCrown(k) if key.endswith('_vista') else Field(k,key.endswith(('_far','_field')))
    if key.endswith('_field'):g.skyward=True
    if k in PILLARS:
        bedforms.tower(g,k)
        return bedforms.finish(g)
    elif k in BOULDERS:
        bedforms.boulder(g,k)
        return bedforms.finish(g)
    elif k in ('flora_rock','flora_scatter'):bedforms.gravel(g,k[6:])
    elif k in TREES:crown(g,k)
    elif k[6:] in GROUND:understory_guild(g,k[6:])
    else:return None
    return g.data()


def crown(g,k):
    """Mangrove prop roots, clumped fan crowns and an ash-dusted canopy."""
    r=g.r.uniform
    f=g.f.uniform
    low=g.low
    marsh=k=='wetwood'
    dune=k=='rustcrown'
    burned=k=='smoketree'
    heart,bark,shade,mid,tip,seed={
        'wetwood':['222421','635341','12251f','395537','7b8957','b48e57'],
        'rustcrown':['2d2520','644d3b','1e2e22','595139','b78f48','986236'],
        'smoketree':['1b1718','514440','361e24','5e332a','bb713c','974534']
    }[k]
    base=zero
    height=5.613 if marsh else 4.047 if dune else 6.18
    tilt=flat(.47)*(.917 if marsh else -.816)
    def center(t):
        return up*(height*t)+tilt*(t*t+.161*sin(10.73*t))+front*.239*sin(t*4.673)
    # The bole flares out under the first forks. Prop roots fork again
    # below the water line, interlocking opposite sides of the channels.
    path=[center(t) for t in [-.227,.057,.237,.396,.48,.63,.847,.96,1.126]]
    g.cane(path,[.641,.526,.453,.419,.314,.264,.146,.111,.017],colour(heart).lerp(colour(bark),.171),bark,10 if low else 21,0,.033,True,.134,4.12,1.124)
    if marsh or dune:
        for j in range(10 if marsh else 7):
            a=j*gold
            w=r(.81,1.6) if marsh else r(.7,1.117)
            st=r(.277,.534)
            start=center(st)
            q=flat(a)
            across=q.cross(up)
            extent=w*r(.96,1.561)
            # A prop root sweeps outward before turning toward the mud.
            profile=[(.0,.0,.0),(.178,.006,.041),(.348,.049,.133),
                     (.517,.129,.247),(.671,.266,.284),(.787,.468,.223),
                     (.847,.673,.157),(.901,.838,.086),(.983,1.,.012)]
            line=[start+q*extent*x+across*z-up*(start.y+.083)*y for x,y,z in profile]
            line.append(line[-1]+q*extent*.136-up*.763)
            rad=[.254,.319,.306,.257,.184,.142,.114,.111,.143,.183]
            subset=[0,3,5,8,9] if low else list(range(len(line)))
            # Keep the bark's long grain following the arch over the mud.
            # Five sides carry the prop root under a side-lit canopy.
            g.cane([line[i] for i in subset],[rad[i] for i in subset],bark,heart,
                   5 if low else 9,bark=True,groove=.119)
            if not low:
                for m in range(2):
                    z=line[3+m]
                    v=flat(a+f(-.69,.69))
                    # A second brace branches off from this point. Keep its
                    # XZ position local to the fork as the root descends.
                    profile=[(.0,.0),(.206,.033),(.363,.12),(.481,.246),
                             (.559,.441),(.606,.676),(.779,1.)]
                    spur=[z+v*x-up*(z.y+.491)*drop+across*(.116*sin(pi*drop)) for x,drop in profile]
                    g.cane(spur,[.146,.131,.104,.089,.066,.072,.095],bark,heart,6,bark=True,groove=.109)
                    if j%2==1:
                        for b in range(4):
                            g.blade(z+v*.07,dirs(a+b*.831,.601),f(.217,.51),.079,shade,tip,f(-.7,.7),-.183,4,.28)
        if not low:
            for i in range(11):
                a=gold*i
                p=flat(a)*f(1.147,1.847)
                h=f(.32,.823)
                g.cane([p-up*.17,p,p+flat(a)*.147+up*h*.831,p+flat(a)*.076+up*h],
                       [.091,.112,.046,.011],heart,bark,7,bark=True,groove=.157)
    else:
        roots(g,zero,.776,heart,bark,8)
        for j in range(14):
            a=gold*j
            width=.123*r(.346,1.114)
            # Consume all fourteen growth rings even in winter. A shift
            # in this sequence relocates every upper branch between tiers.
            if low and j>=8:continue
            ends=[center(i*.039)+flat(a+i*.026)*(.563-i*.024) for i in range(11)]
            g.cane(ends,[width*1.413]*(len(ends)-1)+[.01],heart,bark,3 if low else 7,bark=True,groove=.184)
    if not low:bark_growth(g,path,[.641,.526,.453,.461,.314,.297,.146,.117,.027],heart,bark)
    # Choose scaffold branches before tertiary details. This ensures the
    # distance model's main silhouette remains aligned, including the forks.
    n=10 if marsh else 9 if dune else 12
    for j in range(n):
        a=j*gold+.398
        t= .37+.623*j/(n-1)
        p=center(t)
        q=flat(a)
        side=q.cross(up)
        span=r(1.781,3.42)*(.646+.51*sin(pi*j/n))
        lift=r(.73,1.553) if marsh else r(1.071,2.186) if dune else r(.59,1.688)
        ax=side*r(-.6,.511)
        path=[p,p+.161*span*q+up*.331,p+.351*span*q+up*(lift*.711)+ax*.681,p+.611*q*span+up*lift+ax,
              p+.884*span*q+up*(lift*.877)+ax*.871,p+q*span+up*(lift*1.111)+ax*.786]
        if burned:path[3]-=up*.124;path[4]+=up*.083
        # A gentle vertical arch remains visible against the bright
        # estuary. Keep the root and final axis of each twig intact.
        path=[p]+[path[i]*.61+(path[i-1]+path[i+1])*.195 for i in range(1,5)]+[path[-1]]
        g.cane(path,[.247,.189,.151,.097,.057,.013],colour(heart).lerp(colour(bark),.161),bark,
               5 if low else 11,.009,.046,True,.138,.021,.43)
        for i in range(3 if marsh else 4):
            sign=-1 if i%2 else 1
            h=path[2+i%4]
            theta=a+sign*r(.411,1.089)
            arm=flat(theta)*r(.481,1.153)
            rise=up*r(.217,.817)
            end=h+arm+rise
            arm_path=[h,h+arm*.518+up*.18,h+arm*.772+rise*.557,end]
            g.cane(arm_path,[.091,.066,.044,.011],heart,bark,
                   4 if low else 7,.019,.061,True,.143,.049,.123)
            if marsh and (j+i)%2==0:
                g.falling(h+arm*.517+up*.18,.042,r(1.37,3.369),.129,shade,mid,13,.044,j%3==0,theta)
            if burned and i<2:
                for twig in range(3):
                    angle=theta+.917*(twig-1)
                    stem=flat(angle)*r(.218,.559)+up*r(.273,1.314)
                    if g.vista and twig!=1:continue
                    g.cane([end,end+stem*.493,end+stem*.694+arm*.162,end+stem],
                           [.063,.047,.022,.002],heart,'a78671' if j%2 else bark,4 if low else 7,.018,.031,True,.25,.091,.423)
                if i==0:continue
            shoots=4 if marsh else 3
            for v in range(shoots):
                phi=theta+v*gold
                q2=dirs(phi,r(.118,.938))
                length=r(.687,1.296)
                # Both junctions lie on the bent branch itself, with the
                # axes and wind weights meeting at the base of each shoot.
                factor=.237+.739*v/(shoots-1)
                root=arm_path[2].lerp(end,factor)
                weight=.045+.016*factor
                shoot=root+q2*length*.817
                node=root+q2*length*.42+up*.088
                g.cane([root,node,shoot],[.033,.021,.009],bark,mid,
                       3 if low else 5,weight,.082,False,.085)
                if g.vista:
                    profile=(18 if marsh else 30 if burned else 28)+(v+i+j)%2
                    spread=r(1.026,1.369) if dune else 1.316 if burned else 1.076
                    g.sprays(root,shoot,mid,tip if (i+j+v)%3 else mid if marsh else seed,profile,
                             weight,phi,spread,dune or burned)
                    continue
                if dune:
                    # Broad, pleated fans split into copper leaflets.
                    spread=r(.812,1.185)
                    count=5 if low else 10
                    for u in range(count):
                        w=(u/(count-1)-.5)*1.718+.189*cos(phi*3.14+u*.91)
                        e=.68-.326*abs(w)+.186*sin(1.317*u+2.31*phi)
                        axis=dirs(phi+w,e)
                        tip_size=spread*(1-.22*w*w)*(.953+.131*cos(5.316*u+i))
                        g.blade(shoot,axis,tip_size,.267 if low else .132,shade if v==0 else mid,
                            tip if u%3 else seed,w*.412,-.227,1 if low else 3,.427,.082,.121,2,.411,.03,.8,.36,
                            chart=28+u%2 if (u+i)%3 else 7)
                elif burned:
                    # A charred canopy has an open interior ring. Preserve
                    # its highest and lowest tufts around the same axis.
                    for u in ((0,2,5,7,9) if low else range(10)):
                        az=phi+gold*u
                        axis=dirs(az,-.421+u*.184+.223*sin(2.31*phi+3.73*u))
                        g.blade(shoot,axis,.774-u*.021+.161*cos(u*2.33+phi),.207 if low else .124,shade if u%3 else mid,
                           tip if u%3 else seed,1.2*sin(u),-.112,1 if low else 3,.4,.082,.102,2,.47,chart=30+u%2 if u%3 else 7)
                else:
                    fine=g.detail.uniform
                    for u in range(3 if low else 6):
                        for b in (-1,1):
                            t=.123+.831*u/(2 if low else 5)+.039*b
                            stem=root.lerp(node,t/.514) if t<.514 else node.lerp(shoot,(t-.514)/.486)
                            az=phi+b*(1.167-.521*t+fine(-.135,.147))
                            slope=.087+.217*t+fine(-.313,.234)
                            size=(.657+.137*cos(.738*u))*(1.+.124*sin(i+phi))*fine(.798,1.242)
                            roll=b*fine(.247,.668)
                            wind=mix(weight,.082,t)
                            g.blade(stem,dirs(az,slope),size,.236 if low else .144,shade,tip if (u+j+v)%3 else mid,
                                    roll,-size*(.37+.118*cos(j)),1 if low else 3,.224,wind,.119,2,.392,.063*b,.641,.67,
                                    chart=18+(u+j)%2 if (v+u)%4 else 26+i%2)
                if not low and (v+i+j)%4==0:
                    for z in range(6 if marsh else 4):
                        a2=gold*z
                        d=dirs(a2,-1.31)
                        origin=shoot-up*.04+flat(a2)*.109
                        h=f(.154,.288)
                        g.pod(origin+d*h,(.058,h,.057),mid,seed,7,5,-.192 if burned else .448,.072,d,4,12,.14)
                        g.cane([shoot,origin,origin+d*h*.193],.013,shade,mid,4,.082,.072)


def spikelet(g,top,a,scale,rust):
    d=flat(a)
    f=g.f.uniform
    stalk=(up*.284+d*.116)*scale
    base='512c1f' if rust else '604829'
    grain='ab7038' if rust else 'c4a056'
    mid=top+stalk*.574-d*.049*scale
    end=top+stalk
    path=[top,mid,end]
    if g.low:g.awn(path,.008,base,grain,.057,.083,flat(a+1.236))
    else:g.cane(path,[.006,.004,.001],base,grain,3,.057,.083)
    wind=rachis(path,.057,.083)
    for j in range(8):
        t=.141+.227*j
        index=int(t)
        q=flat(gold*j+a)
        k=scale*(.11-j*.008)
        skew=sin(a*3.817+1.311*j)
        if rust:k*=.937+.127*skew
        loc=path[index].lerp(path[index+1],t-index)
        weight=mix(wind[index],wind[index+1],t-index)
        direction=dirs(j*gold+a,.357+.071*j+(.167*skew if rust else .0))
        bud=loc+direction*k*.41
        if g.low:
            # Preserve all eight spikelets at the tips of the five stems.
            axis=bud-loc+up*k*.91+q*(.477*k)
            g.blade(loc,axis,k*1.376,.036*scale if rust else .032*scale,base,grain,j*.593,
                    -k*.171,1,.306,weight,weight+.008,chart=14 if rust else 6)
            if j in (3,7):g.awn([loc,bud,bud+(q*.67+up)*k*1.173],.003,grain,'c7a95f',weight,weight+.014,d)
            continue
        g.awn([loc,bud,bud+q*.009],.0027,base,grain,weight,weight+.004,d)
        for sign in (-1,1):
            axis=(up+q*(.576+sign*.172)).normalized()
            width=(.023-.00073*j if rust else .016)*scale
            g.blade(bud,axis,k,width,base,grain,j*.393+sign*.334,-k*.197,
                    1,.321,weight+.004,weight+.008,2,.281,.005,chart=14 if rust else 6)
        if rust and j%2==0:
            # A pale third bract clasps the heavier kernels. The curved
            # awn separates the lowest pair from its neighbours.
            axis=(up+q*.721).normalized()
            tip=bud+axis*k*.623
            g.blade(bud,axis,k*.751,.015*scale,'81532a','d6aa59',j*.517,-k*.138,
                    1,.283,weight+.004,weight+.008,chart=6)
            g.awn([tip,tip+axis*k*.481+up*k*.219],.0026,'a97539','caaa6f',weight+.008,weight+.014,q.cross(up))
        if j%2:
            point=bud+(q*.713+up)*k*.79
            g.awn([bud,point,point+(q*.43+up)*k*.76],.0024,grain,'c7a95f',weight+.004,weight+.016,q.cross(up))


def heath(g):
    """A grizzled ericoid dwarf shrub. Lateral spikes carry small,
    pendant urn flowers. A few old wood stems protrude above the leaves.
    """
    f=g.f.uniform
    bark='483222'
    needle='505329'
    new='958343'
    stems=7
    for j in range(stems):
        a=gold*j+f(-.243,.206)
        d=flat(a)
        p=d*.052-up*.058
        rise=f(.214,.415)
        reach=f(.046,.249)
        tip=p+d*reach+up*rise
        root=p+d*reach*.531+up*rise*.351
        mid=p.lerp(tip,.676)+flat(a+.93)*f(.013,.067)
        path=[p,root,mid,tip]
        if g.low:g.awn(path,.013,bark,needle,.0,.021,flat(a+1.37))
        else:g.cane(path,[.012,.008,.005,.002],bark,needle,4,.0,.021)
        weights=rachis(path,.0,.021)
        for i in range(6):
            angle=a+i*gold
            axis=dirs(angle,.735+i*.058)
            t=.227+i*.116
            section=0 if t<.351 else 1 if t<.676 else 2
            u=t/.351 if t<.351 else (t-.351)/.325 if t<.676 else (t-.676)/.324
            w=mix(weights[section],weights[section+1],u)
            q=path[section].lerp(path[section+1],u)
            size=f(.139,.244)*(.993-i*.059)
            green=needle if i==0 else new if i%2 else '696938'
            g.blade(q,axis,size,size*.261,'302f1c',green,angle,-size*.173,1,.09,w,.029,chart=26+i%2)
            if not g.low and i%3==1:
                g.blade(q,axis+d*.841,size*.581,size*.113,'302d16',needle,
                        .611,-size*.11,1,.163,w,w+.014,chart=1)
        end=tip+dirs(a,1.39)*f(.057,.121)
        if g.low:g.awn([tip,end],.005,bark,'7a5738',.021,.038,flat(a))
        else:g.cane([tip,end],[.004,.001],bark,'7a5738',3,.021,.038)
        if j%4==1:continue
        for i in range(6):
            a2=gold*i+j
            t=.097+.887*i/5
            bud=tip.lerp(end,t)
            axis=dirs(a2,.157+1.119*(t-.58))
            k=f(.016,.022)*(1.-.081*i)
            color='a46768' if (i+j)%3 else 'c88b79'
            if g.low:
                g.blade(bud,axis,k*2.287,k*.871,'794153',color,a,-.011,1,.183,mix(.021,.038,t),.043,6,chart=11)
                continue
            # Rim is irregular, with four outward folds above the calyx.
            lateral=axis.cross(up).normalized()
            cross=axis.cross(lateral)
            for v,(length,wide,dye) in enumerate(((.0,.21,'49312c'),(1.184,.653,'814457'),(1.816,.392,color))):
                b=len(g.v)
                for u in range(4):
                    ray=u*pi*.5+a2
                    pos=bud+(axis*length+(lateral*cos(ray)+cross*sin(ray))*wide)*k
                    if v==2 and u%2:pos+=axis*k*.249
                    g.pt(pos,dye,.021+.017*t,u*.25,12+.483*v,.231)
                if v:g.strip(b-4,4,True)


def sorrel(g):
    """Creeping stems, triple leaflets and curled, papery seed cases."""
    f=g.f.uniform
    for j in range(10):
        a=gold*j
        p=flat(a)*f(.021,.134)-up*.024
        h=f(.083,.211)
        q=p+dirs(a,1.113)*h
        mid=p.lerp(q,.658)+flat(a+.921)*.029
        if g.low:g.awn([p,mid,q],.006,'4b3a26','64854b',.0,.017,flat(a+.647),taper=.528)
        else:g.cane([p,mid,q],[.006,.004,.002],'4b3a26','64854b',3,.0,.017)
        for k in range(3):
            axis=dirs(a+k*tau/3,f(.431,.918))
            size=h*f(.331,.594)
            color='728947' if (j+k)%4 else '987f43'
            g.blade(q,axis,size,size*(.619 if g.low else .537),'263c28',color,
                    f(-.117,.193),-size*.446,1 if g.low else 2,-.348,
                    .017,.027,chart=12)
    for j in range(3):
        a=gold*j+.42
        p=flat(a)*.088-up*.031
        q=p+dirs(a,1.327)*f(.226,.336)
        stem=[p,q-up*.029-flat(a)*.026,q]
        if g.low:g.awn(stem,.005,'3a3b1f','83764b',.0,.034,flat(a+1.193),taper=.468)
        else:g.cane(stem,[.004,.003,.002],'3a3b1f','83764b',3,.0,.034)
        if j!=1:
            for u in range(5):
                axis=dirs(a+u*tau/5,f(.518,.936))
                g.blade(q,axis,.055,.021,'a77668','c9baa2',.2,-.008,1 if g.low else 2,-.29,.034,.036,6,chart=8)
            if g.low:g.grain(q,q+up*.024,.013,'70452a','cd9852',.034,.034,.18,12,3)
            else:g.pod(q+up*.009,(.009,.014,.009),'70452a','cd9852',5,3,.18,.034)
            for i in range(0,4,2 if g.low else 1):
                axis=dirs(a+i*1.571,1.071)
                g.awn([q,q+axis*.034],.0026,'925135','d79942',.034,.037,axis.cross(up))
        elif g.low:g.grain(q,q+up*.056,.014,'784129','a5823d',.034,.038,.192)
        else:g.pod(q+up*.027,(.009,.029,.009),'784129','a5823d',6,4,.192,.038,up,3,12,.396)


def oats(g):
    """Wind combs the bleached awns into a loose arch. Fine sterile
    threads and the paired seed scales share the same flexible branch.
    """
    f=g.f.uniform
    low='614b2c'
    high='d1af6c'
    for i in range(3):
        a=gold*i
        p=flat(a)*.092-up*.041
        axis=dirs(a,f(.973,1.391))
        length=f(.442,.771)
        bend=flat(a+.69)
        top=p+axis*length+bend*.034
        base=p+axis*length*.721+up*.033
        stem=[p,p.lerp(base,.447)-bend*.052,base,top]
        if g.low:g.awn(stem,.007,low,high,.0,.068,bend,taper=.753)
        else:g.cane(stem,[.005,.003,.002,.001],low,high,3,.0,.068)
        flex=rachis(stem,.0,.068)[2]
        for j in range(8):
            t=(j+.6)/8.
            q=base.lerp(top,t)
            d=dirs(a+j*gold,f(.231,.726))
            size=f(.036,.091)*(1.-.427*t)
            mid=q+d*size
            end=mid+d*size*.524-up*size*.917
            weight=mix(flex,.068,t)
            if g.low:
                if j%4==0:continue
                g.awn([q,mid,end],.0031,low,high,weight,weight+.009,bend,taper=.693)
                g.blade(end,d*.26-up,.071,.016,low,high,a,-.008,1,.177,
                        weight+.009,weight+.016,chart=6)
                continue
            g.awn([q,mid,end],.0022,low,high,weight,weight+.009,bend)
            for sign in (-1,1):
                direction=(d*.246+sign*bend*.314-up).normalized()
                g.blade(end,direction,.054,.009,low,high,sign*.866,-.004,1,.174,weight+.009,weight+.011,chart=6)
            tip=end+d*.012-up*.042
            g.awn([end,tip,tip-up*.067+d*.011],.0014,high,'cdb991',weight+.009,weight+.014,bend)
    for i in range(14):
        a=gold*i
        k=f(.167,.419)
        g.blade(flat(a)*.063-up*.022,dirs(a,f(.613,1.457)),k,f(.008,.019),
                '34351e','907843' if i%3 else 'b7975c',a,-k*.493,1 if g.low else 3,.284,.0,.047,chart=6)


def fieldfern(g):
    """The golden hart's-tongue fern at the waterline. Young leaves
    unfold from a hairy crozier, mature fronds divide into paired pennants,
    and older ones turn bronze from the outside in.
    """
    f=g.f.uniform
    heart=colour('1a241a')
    sage=colour('374723')
    growth=colour('6c7534')
    bronze=colour('906928')
    rust=colour('713c1e')
    dry=colour('4c2c19')
    for j in range(12):
        age=(j+.53)/12
        tip_age=sat((age-.34)*1.79)
        a=gold*j+f(-.262,.281)
        p=flat(a)*(.014+.046*age)-up*.039
        reach=f(.224,.293)*(.811+.47*age)
        h=f(.813,.947)
        yaw=f(-.34,.41)
        phase=f(-pi,pi)
        arm=[]
        width=[]
        steps=11
        for k in range(steps+1):
            t=k/steps
            angle=a+yaw*sin(pi*t)+.027*cos(t*9.373+phase)
            extent=reach*t*(.264+1.023*t)
            rise=h*t-h*t*t*(.302+.481*age)
            rise+=.009*sin(phase+5.43*t)*t
            arm.append(p+flat(angle)*extent+up*rise)
            width.append((.0067+.0021*sin(pi*t))*(1.-.841*t))
        green=sage.lerp(growth,1.-.683*age)
        tip=green.lerp(bronze,.186+.731*age).lerp(dry,tip_age*.571)
        if g.low:
            g.awn(arm,.0087,heart,tip,.0,.047,flat(a+1.316))
        else:g.cane(arm,width,heart,tip,4,.0,.047,False,.084)
        if not g.low and j in (1,5,8):
            # Folded, partly undivided innermost fronds.
            widths=[(.006+.032*sin(i*pi/steps)**.704)*(.811+.169*sin(i*1.37+phase)) for i in range(steps+1)]
            g.curved(arm,widths,heart,tip,.047,.441*sin(phase),2,.542,.29,chart=13)
        for k in range(2,steps+1):
            for sign in (-1,1):
                s=k-(.087 if sign==1 else .563)
                t=s/steps
                origin=arm[k-1].lerp(arm[k],1.+s-k)
                tangent=(arm[k]-arm[k-1]).normalized()
                side=flat(a+sign*pi*.5+yaw*sin(t*pi))
                angle=1.243-.659*t+f(-.146,.173)
                axis=tangent*cos(angle)+side*sin(angle)
                axis+=up*(.134*sin(phase+9.1*t)+.057*sign)
                size=(.027+.103*sin(pi*t**.913)**.683)*f(.77,1.151)
                width=size*(.173 if j%3 else .148)
                ochre=sat(.543*tip_age+.72*t**1.611+.179*sin(t*4.+phase))
                mid=heart.lerp(green,.473+.45*t).lerp(bronze,ochre*.479)
                shade=green.lerp(bronze,sat(ochre*.832)).lerp(rust,sat(ochre-.471)*1.436)
                shade=shade.lerp(dry,sat((age-.693)*2.07)*(.82+.18*t))
                turn=.413+.247*sin(7.84*t+phase)
                chart=25 if j%4==0 and k<7 else 13 if j%3 else 5
                n=2 if k<9 else 1
                if g.low:
                    if k%2==0 and k!=8:continue
                    n=1
                    width*=1.61
                    size*=1.092
                g.blade(origin,axis,size,width if chart<16 else width*1.43,mid,shade,
                        sign*turn,-size*(.167+.117*age),n,.209,t*.047,t*.047+.009,2,.234,
                        sign*size*.091,.639,.614,chart=chart)
        # The rachis turns back on itself, spiralling inward as the
        # remaining, folded leaflets narrow around the bud.
        if j%3!=0 and j>2:
            g.blade(arm[-1],arm[-1]-arm[-2],.064,.013,green,tip,.267,-.019,1 if g.low else 2,.27,.047,.058,chart=13)
            continue
        tangent=(arm[-1]-arm[-2]).normalized()
        side=flat(a+1.571)
        bend=tangent.cross(side).normalized()
        if bend.y<.0:bend=-bend
        rad=f(.021,.031)*(1.-age*.371)
        path=[]
        widths=[]
        for k in range(25):
            t=k/24
            angle=7.461*t
            r=rad*(1.-.761*t)
            path.append(arm[-1]+bend*(rad-r*cos(angle))+tangent*r*sin(angle))
            widths.append(.0047-.0021*t)
        if g.low:
            g.awn(path[::4],.0052,tip,bronze,.047,.052,side)
            continue
        g.cane(path,widths,tip,bronze,4,.047,.052,False,.072)
        for i in range(1,23,2):
            d=path[i]-arm[-1]-bend*rad
            size=.024-i*.00079
            g.blade(path[i],d+side*((i%4-2)*.008),size,.006,
                    tip,bronze,i*.73,-.006,1,.244,.047+i*.00021,.053,chart=5)
    # Last year's fronds radiate outward from the clump. The outside ones
    # lose some of their leaflets after drying through winter.
    for j in range(11):
        a=j*gold+.316
        p=flat(a)*.072-up*.013
        k=f(.213,.398)
        shade=rust if j%2 else dry
        g.blade(p,dirs(a,f(.457,.879)),k,k*f(.187,.249),heart,
                shade if j%3 else bronze,a*.731,-k*.439,1 if g.low else 4,.163,.0,.026,
                2,.263,flat(a+.41).x*.026,.643,chart=24+j%2)
    if g.low:return
    # Short hairy scales shield the rosette from the water.
    for j in range(24):
        d=dirs(j*gold,f(.536,1.138))
        p=flat(j*gold)*f(.038,.109)-up*.016
        h=f(.069,.151)
        g.blade(p,d,h,.017,heart,bronze if j%4 else dry,j*.76,-.036,1,.273,.0,.014,chart=7)


def understory_guild(g,k):
    if k in underwood.COMMUNITY:return underwood.COMMUNITY[k](g)
    if k=='fieldfern':return fieldfern(g)
    if k=='heath':return heath(g)
    if k=='sorrel':return sorrel(g)
    if k=='oats':return oats(g)
    f=g.f.uniform
    if k in ['sedge','prairie']:
        reed=k=='sedge'
        for j in range(23 if reed else 21):
            a=j*gold
            p=flat(a)*f(.027,.267 if reed else .151)-up*.039
            h=f(.693,1.244) if reed else f(.337,.531)
            base='303b1d' if reed else '443719'
            dark='3b4a28' if reed else '5a491f'
            tip='758345' if reed else 'ae883e'
            axis=dirs(a,f(.934,1.491))
            q=axis*(.89 if reed else .773)*h+p
            if j%5==0:
                mid=p+axis*h*.381-flat(a)*.046
                path=[p-up*.094,mid,q]
                sizes=[.011,.008,.004] if reed else [.006,.004,.002]
                if g.low:g.awn(path,sizes[0]*1.361,dark,tip,.0,.057,flat(a+1.247))
                else:g.cane(path,sizes,dark,tip,3,.0,.057)
                spikelet(g,q,a,f(.877,1.023) if reed else f(.578,.717),reed)
                weight=rachis(path,.0,.057)[1]
                for side in (-1,1):
                    leaf=dirs(a+.217+side*1.576,.967)
                    width=(.016 if reed else .009)*(1.166 if g.low else 1.)
                    g.blade(mid,leaf,h*.589,width,dark,tip,side*.61,
                            -.273*h,2 if g.low else 4,.334,weight,.074,skew=.074,wave=.73,point=.49,chart=6)
            else:
                length=h*f(.832,1.081)
                width=(.023 if reed else .012)*(1.044 if g.low else 1.)
                g.blade(p,axis,length,width,base,tip if j%3 else '986e32',a,
                        -f(.191,.481)*h,2 if g.low else 5 if reed else 4,.36,.0,.067,skew=.053,wave=.764,point=.47,chart=6)
    elif k=='cradle':
        for j in range(23):
            a=gold*j
            s=(j/23)**.676
            d=flat(a)
            p=d*.052-up*.076
            spread=.634-s*.422
            path=[p+d*spread*t+up*(.121+(.741+s*.111)*t-(.891-.661*s)*t*t) for t in (0,.223,.52,.721,.928,1.134)]
            g.curved(path,[.014,.073,.097,.096,.047,.001],'203325','8a8f48' if j%3 else '657d57',.061,a*.054,2,.541,chart=7 if j%4==1 else 15)
        for j in range(3):
            q=flat(gold*j)
            p=q*.093
            a=up*(.616+j*.167)+q*.136
            g.cane([p-up*.079,p+a*.593+flat(j)*.047,p+a],[.019,.016,.008],
                   '294229','60763b',3 if g.low else 6,0,.081)
            for k in range(7):
                d=dirs(k*gold+j,.321-.116*k)
                g.blade(p+a,d,.114,.036,'3a4821','895030',k*.771,-.047,1 if g.low else 2,.117,.081,.084,chart=14)
            for i in range(9):
                d=dirs(i*gold+j*.618,.159+i*.129)
                g.blade(p+a,d,.219+.034*sin(i*3.511+j),.056,'87351d','c97b39' if i<5 else 'c49757',
                        .274,-.076,1 if g.low else 4,.437,.081,.097,6,-.041,point=.42)
            # The moths can choose any of the six anthers. Keep the
            # actual feeding point and the same pose on both tiers.
            for n in range(6):
                axis=dirs(n*gold,1.24)
                node=p+a+axis*.216
                if g.low:
                    g.awn([p+a,node],.006,'824511','c79845',.081,.089,axis.cross(up),taper=.679)
                    g.grain(node-axis*.028,node+axis*.028,.014,'935417','d8ab41',.089,.089,-.211,12,3)
                else:
                    g.cane([p+a,node],.004,'824511','c79845',3,.081,.089)
                    g.pod(node,(.011,.028,.009),'935417','d8ab41',4,4,-.211,.089,axis)
    elif k=='coalblossom':
        for j in range(8):
            a=j*gold
            p=flat(a)*.182-up*.033
            g.blade(p,dirs(a,.743),f(.327,.619),.079,'2c2e24','667342',f(-.75,.79),-.293,2 if g.low else 4,.38,.016,.047,wave=1.63)
        height=.783
        for j in range(3):
            a=gold*j
            p=flat(a)*f(.169,.314)+up*height-up*.164*j
            elbow=p*.609+flat(a+.67)*.054
            stem=[-up*.044,elbow,p]
            g.cane(stem,[.014,.009,.006],'25412f','7a632e',3 if g.low else 4,.0,.043)
            wind=rachis(stem,.0,.043)[1]
            for k in range(3):
                d=dirs(k*gold+a,.927)
                g.blade(elbow,d,.218,.047,'19301f','627536',.236+k*.339,-.089,
                        1 if g.low else 3,.219,wind,wind+.019,chart=14 if k==0 else 1)
            for k in range(5):
                d=dirs(k*gold+a,-.311)
                g.blade(p,d,.093,.037,'34411f','6e5729',.228,-.016,1 if g.low else 2,.231,.043,.046,chart=14)
            for n in range(9):
                q=flat(n*gold+a)
                axis=(q+up*(.116+n*.064)).normalized()
                g.blade(p,axis,.183+.023*sin(n*2.913+j),.056,'6f1813','bc431e' if n%3 else 'cf7734',
                        -.227,-.044,2 if g.low else 4,.253,.043,.059,6,-.131,.013,.541)
            if g.low:g.grain(p-up*.03,p+up*.072,.068,'502020','912e1d',.043,.043,-.093,12,5)
            else:g.pod(p+up*.021,(.052,.051,.053),'502020','912e1d',8,5,-.093,.043,up,7)
            for i in range(0,6,2 if g.low else 1):
                axis=dirs(i*gold+a,1.179)
                q=p+axis*(.121+.023*cos(i*4.371+j))
                if g.low:
                    g.awn([p,q],.008,'7d321e','c96231',.043,.046,axis.cross(up),taper=.663)
                    g.grain(q-axis*.013,q+axis*.013,.011,'923f24','d28e37',.046,.046,-.213,12,3)
                else:
                    g.cane([p,q],.005,'7d321e','c96231',3,.043,.046)
                    g.pod(q,(.007,.014,.008),'923f24','d28e37',4,3,-.213,.046,axis)
    elif k=='cascade':
        for j in range(11):
            a=gold*j
            p=flat(a)*.121-up*.041
            d=dirs(a,.861+.053*j)
            h=f(.524,1.368)
            path=[p+d*t*h-up*(.42*t*t*h) for t in (0,.291,.489,.621,.749,.912,1.)]
            g.curved(path,[.013,.116,.134,.124,.093,.076,.001],'1c3122','648160' if j%3 else '89975e',.084,a*.231,2,.462,chart=15 if j%2 else 13)
            if not j%2:
                for i in range(1,6):
                    q=path[i]
                    for m in [-1,1]:
                        stem=q+flat(a+.81)*m*.013
                        spread=.163+.077*sin(i*1.521+j)
                        w=.084*i/6
                        g.blade(stem,dirs(a+1.072*m,-.31),spread,spread*.276,'25412e','64804e',
                                .413,-.071,1 if g.low else 3,.291,w,w+.013,chart=25 if i%2 else 13)
        for j in range(3):
            q=flat(gold*j)
            a=q*.12
            d=a+up*1.471+q*.716
            path=[a,a*.746+up*.677,a+up*1.112+q*.052,a+up*1.443+q*.184,
                  d-q*.39+up*.133,d-q*.243+up*.166,d-q*.081+up*.122,d]
            size=(1.,.811,1.113)[j]
            path=[a+(b-a)*size for b in path]
            d=path[-1]
            if g.low:g.awn(path,.022,'273e29','58673a',.0,.07,flat(gold*j+.649),taper=.827)
            else:g.cane(path,[.017,.016,.013,.011,.009,.008,.006,.003],
                        '273e29','58673a',5,.0,.07)
            weights=rachis(path,.0,.07)
            for k in range(5):
                point=path[1+k]
                angle=j*gold+k*2.11
                wind=weights[k+1]
                length=.293-.041*k
                g.blade(point,dirs(angle,.739),length,.044-.006*k,'223422','657638',
                        k*.541,-length*.462,1 if g.low else 3,.296,wind,wind+.017,chart=1)
            for i in range(7):
                q2=flat(i*gold)
                index=5 if i<2 else 6 if i<4 else 7
                root=path[index]
                bud=root+q2*.091-up*f(.031,.186)
                g.awn([root,root+q2*.082-up*.024,bud],.005,'3a5137','7b8458',weights[index],.077,q)
                if g.low:
                    # A pair of folded petals encloses the dangling bud.
                    # Preserve both attachment points and the trailing tip.
                    for b in (0,1):
                        axis=dirs(i+b*3.141,-1.397)
                        g.blade(bud,axis,.119,.039,'355338','899c75',b*1.411,-.008,
                                1,.217,.077,.082,6,-.041,chart=10)
                else:
                    g.pod(bud-up*.043,(.029,.059,.027),'384937','8b9f6b',6,4,-.119,.077,-up,5,12,-.196)
                    for b in range(4):
                        axis=dirs(i+b*1.571,-1.164)
                        g.blade(bud,axis,.118,.019,'355338','899c75',b*.542,-.009,
                                1,.217,.077,.082,6,-.041,chart=10)
    elif k in ['wrack','lint']:
        underwood.litter(g,k=='wrack')
