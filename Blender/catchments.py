"""Terrestrial relief and succession pass for Bloomwild.

Run once on a *fresh* highlands.py output. Use --source and --dest to work
on a separate survey during iteration. Streams are surveyed in world metres.
A new slope affects soil, tree boles, trunk collision and canopy height.
It cannot move a single nest, stream, tree or den to a different position.
"""
from pathlib import Path
import argparse, json, re, shutil
import numpy as np
from scipy import ndimage as nd
import highlands as raw
from highlands import (N, ROOT, HALF, Z0, SEED, blend, smooth, bell,
                       bounds, centered, sample, patches, survey_points, crown_points)

ROOTS=('mistwood','redvault','mossdrake','starTree','arch')
STONE=('crags','spire')


def noise(a,b,seed):
    """Continuous unit-variance fields evaluated at arbitrary sample points."""
    tile=np.random.default_rng(SEED+seed).standard_normal((237,237),dtype='f4')
    return nd.map_coordinates(tile,np.broadcast_arrays(b,a),order=3,mode='grid-wrap')


def shoulder(x,z):
    # Ragged edges of promontories repeat the fold direction of each coast.
    return (.593*noise(.063*x+.021*z,.053*z-.017*x,237)
            +.319*noise(.133*x-.066*z,.161*z,419)
            +.147*noise(.305*x,.294*z,978))


def registered():
    yield from ((x,z,5.,22.) for i,k,x,z,_,_ in survey_points())
    txt=(ROOT/'simulation/far_shores.gd').read_text().split('const DENS=[')[1].split('const CIRCUITS=')[0]
    for x,z in re.findall(r'\["\w+",([-.\d]+),([-.\d]+),',txt):
        yield float(x)*8.,float(z)*8.,6.8,23.
    for t in crown_points():
        yield t['x'],t['z'],23.,57.
    for label,site in json.loads((ROOT/'assets/catalog/wilds.json').read_text())['sites'].items():
        if label=='tide':continue
        yield site['x']*8.,site['z']*8.,13.,45.
    yield 0.,-769.,14.,45.
    # Preserve takeoff space. The outer flight orbit can overfly a lower
    # obstacle without changing its altitude.
    txt=(ROOT/'simulation/continent.gd').read_text().split('const LIFTS=[')[1].split(']')[0]
    for x,z in re.findall(r'Vector2\(([-.\d]+),([-.\d]+)\)',txt):
        yield float(x),float(z),4.5,19.


def margins(x,z):
    allowed=np.ones((z.size,x.size),'f4')
    def inside(x0,z0,ring):
        return x.min()-ring<=x0<=x.max()+ring and z.min()-ring<=z0<=z.max()+ring
    for x0,z0,core,feather in registered():
        if inside(x0,z0,feather):
            allowed=np.minimum(allowed,smooth(core,feather,np.hypot(x-x0,z-z0)))
    for (a,b,c,d),(dx,dz),width,key in patches():
        if key=='longwater':continue
        if inside(.5*(a+b)+dx,.5*(c+d)+dz,max(b-a,d-c)+28):
            allowed*=1.-raw.contour(x-dx,z-dz,0.,(a-2,b+2,c-2,d+2),width+2)
    # Cassette of the original river, including the lee bank visible
    # through tall reeds. Only the upper plain beyond the spring can sink.
    allowed*=1.-raw.contour(x,z,0.,(-42.,45.,-29.,46.),9.)
    allowed*=1.-raw.contour(x,z,0.,(45.,96.,214.,319.),19.)
    allowed*=1.-raw.contour(x,z,0.,(-44.,-4.,294.,359.),19.)
    return allowed


def pasture(x,z,h,rock):
    """A broad through-valley opens toward Dunveil Falls.

    The axial cut is oblique, like the old stream. Gravel and remnant
    peat ridges run parallel to the abandoned course. The far bank is a
    hanging lip of harder strata with one high spur on the west.
    """
    axis=-15.1+.308*z+3.66*np.sin(.049*z+.573)+1.76*np.sin(.122*z+1.8)
    coarse=noise(.034*x+.013*z,.032*z-.009*x,1811)
    u=x-axis+1.89*coarse+.614*rock
    throat=24.+6.*np.cos(.044*z-2.9)+.049*z
    width=throat+np.where(u<0,17.*smooth(177.,34.,z),-5.)
    inner=1.-smooth(.348*width,1.49*width,np.abs(u))
    apron=1.-smooth(.31*width,2.34*width,np.abs(u))
    valley=smooth(46.,69.,z)*(1.-smooth(153.,227.,z))
    grade=1.84+.0026*z+.146*np.sin(.031*z)
    bar=noise(.144*u,.042*z,214)
    bench=grade+.141*coarse+.123*rock+.115*bar+.206*noise(.091*x,.085*z,117)
    # A narrow oxbow and two bars are dry, walkable and visible silhouette
    # cues. Keep their height well below the sightline to the waterfall.
    strip=np.exp(-((u+6.4+2.*coarse)/6.)**2)
    gravel=bench+.173*np.cos(.523*u+.017*z+.51*rock)-.613*strip
    rolled=nd.gaussian_filter(h,3.4)
    soil=gravel+.054*np.maximum(0.,h-rolled)
    low=blend(h,np.minimum(h,soil),valley*apron*.443)
    graded=blend(low,np.minimum(h,soil),inner*valley)
    # Erode into the eastern shoulder, rather than a perfectly round
    # line of low hills. The ledge breaks off in several rock faces.
    face=x-24.8-.36*(z-55)-coarse*3.11-rock*2.
    cut=smooth(-8.,-2.,face)*(1.-smooth(2.,22.,face))
    left=smooth(38.,65.,z)*(1.-smooth(98.,169.,z))
    grade_edge=2.8+np.minimum(10.,np.maximum(.0,face*.28))+.34*coarse+.34*rock
    graded=blend(graded,np.minimum(grade_edge,graded),cut*left*.543)
    west=bell(x,z,-74.,159.,47.,65.)*(1.-smooth(-46.,-29.,x+rock*4.1))
    ridge=noise(.045*x-.011*z,.027*z+.033*x,705)
    cut=smooth(11.,34.,h+2.83*ridge+1.2*rock)
    graded+=west*(6.91*cut+1.41*rock+.76*ridge)*smooth(4.,16.,h)
    return np.maximum(.515,graded)


def lava(x,z,h,rock):
    """Fracture the basalt rim along tilted flows and ash deposits.

    Map younger lava beds as a stack of hard ledges, ramping gently into
    talus where they meet the already playable paths through the high pass.
    """
    warp=noise(.027*x,.021*z,3141)
    gully=noise(.152*x+.049*z,.052*z-.084*x,5881)
    t=h*.082+.0079*x+.0047*z+.246*warp+.088*gully+.037*rock
    flow=t-np.floor(t)
    shelves=10.8*(smooth(.306,.694,flow)-flow)
    large=.713*noise(.016*x,.017*z,393)+.76
    exposure=smooth(.139,.843,np.hypot(*np.gradient(h)))
    # The contact between two lava flows can be followed by eye. Small
    # columns share a bedding plane, broken with disjoint flutes at the lip.
    fall=smooth(12.,93.,h)*(.38+.62*exposure)*smooth(-.39,1.18,large)
    narrow=rock-nd.gaussian_filter(rock,2.7)
    flakes=gully*.32+narrow*.533
    spur=(np.maximum(-.317,rock)+.591*warp)*smooth(34.,172.,h)*1.81
    # Keep broad shelf planes. At steep lips distribute the extra slope
    # across several samples, preventing a stack of tiny vertical walls.
    cut=fall*(shelves+spur+flakes*exposure)
    steep=nd.gaussian_filter(smooth(.352,1.21,np.hypot(*np.gradient(h))),2.41)
    gently=nd.gaussian_filter(cut,1.371)
    return h+blend(nd.gaussian_filter(cut,.512),gently*.734,steep)


def cirque(x,z,h,rock):
    """Glacial amphitheatre opening into the cold southern sound."""
    ridge=noise(.021*x+.006*z,.018*z-.007*x,1314)
    u=x-131.-5.78*ridge
    v=z-666.+2.94*rock
    ellipse=np.hypot(u*.0098+.00164*v,v*.0123-.0019*u)+.027*rock
    wall=smooth(.397,1.136,ellipse)
    # A U section with an apron of scree at the water. This portion of
    # the old valley used to descend up to seven metres in a single stride.
    inland=nd.distance_transform_edt(h>.061)
    foot=.512+.47*inland+.0074*inland**2
    lip=1.-smooth(2.2,38.,inland)
    exposure=smooth(.451,.031,ellipse)
    score=1.-smooth(.148,1.05,ellipse)
    body=h*(.413+.587*wall)
    mix=1.-(1.-score)*(1.-lip*.711)
    target=np.minimum(body,foot)
    surface=blend(h,target,.863*mix)
    scree=nd.gaussian_filter(h,3.71)
    fractured=(h-scree)*.319+(rock+.367*ridge)*1.93
    surface+=(.151+.729*wall)*fractured*smooth(7.,67.,surface)
    grazed=smooth(.866,.036,ellipse)*smooth(3.,11.,h)
    return np.maximum(.31,surface*(1.-.157*exposure)-grazed*.517)


def carve(h,c):
    for key,cx,cz,w,d,form in [
            ('Longwater',4,136,163,146,pasture),
            ('Black rim',749,-329,311,348,lava),
            ('South sound',133,617,219,167,cirque)]:
        region=bounds(cx,cz,w,d)
        H=h[region]
        x,z=centered(region)
        rock=shoulder(x,z)
        influence=1.-smooth(.66,1.,np.hypot((x-cx)/w,(z-cz)/d))
        core=margins(x,z)*influence*smooth(.272,1.526,H)
        old=H.copy()
        target=form(x,z,H,rock)
        H[:]=blend(H,target,core)
        # Keep the uninterrupted coast, hills graded for the migration,
        # the sea floors and spring terrain used by the stream meshes.
        change=H-old
        grade=np.hypot(*np.gradient(H))
        affected=smooth(.005,.578,np.abs(change))
        pigment=c[region]
        cover=pigment[:,:,3].astype('f4')
        light=.8+.164*rock+.134*np.sin(.272*x-.153*z)
        grow=193.*light*(1.-smooth(.138,.784,grade))*(1.-smooth(64.,127.,H))
        heal=smooth(.212,1.32,-change)*.72
        cover=blend(cover,np.maximum(cover,grow),heal)
        cover*=1.-smooth(.316,1.19,grade)*affected
        pigment[:,:,3]=np.clip(cover,0,255)
        if form==pasture:
            # A raised bed of late grass along the oxbow, broken by low
            # tongues of saturated peat and drier bars of silver bent.
            bank=noise(.112*x-.046*z,.048*z+.014*x,7573)
            peat=smooth(-.21,1.13,bank+.443*rock)*affected*smooth(.537,1.02,H)
            pigment[:,:,3]=blend(pigment[:,:,3],27.+21.*np.maximum(.0,rock),.941*peat)
            for j,(a,b) in enumerate(zip((147,139,87),(82,75,57))):
                tint=blend(a,b,peat)*(.947+.123*rock)
                pigment[:,:,j]=np.clip(blend(pigment[:,:,j],tint,affected*.536),0,255)
        print(key,'area',int((affected>.1).sum()),'cut / fill',*np.round([change.min(),change.max()],2),flush=True)


def ecology(h,b,forest,names):
    """A four-metre planting atlas in world space. The first three channels
    describe drainage, grove shelter and wind stress. Fourth is stand age.
    Both the ground cover shader and the hand-built colonists use this map.
    """
    n=(N-1)//4+1
    x,z=centered((slice(0,N),slice(0,N)))
    x=x[:,::4]
    z=z[::4]
    height=h[::4,::4]
    sea=height<.047
    upland=smooth(37.,149.,height)
    broad=nd.gaussian_filter(height,6.4)
    local=nd.gaussian_filter(height,1.14)
    grade=np.hypot(*np.gradient(local))*.25
    edge=np.minimum(32.,nd.distance_transform_edt(~sea))*4.
    above=local-broad
    exposure=.31*smooth(-3.72,7.41,above)+.46*smooth(-1.,5.14,local-np.roll(local,(1,-3),(0,1)))
    exposure+=.34*upland+.28*smooth(.19,1.216,grade)
    # Most air flows in obliquely from the gulf. A solid belt of mature
    # trees can shelter the ground downwind of the last mature trunk.
    boles=np.zeros((n,n),'f4')
    k,fx,fy,fz,s,a,r,stature=forest.T
    woody=~np.isin(k,[names.index(i) for i in (*STONE,'arch')])
    iz=np.rint((fz[woody]+Z0)*.25).astype(int)
    ix=np.rint((fx[woody]+HALF)*.25).astype(int)
    np.add.at(boles,(iz,ix),np.minimum(9.,(.119*stature[woody])**1.38))
    old=nd.gaussian_filter(boles,1.87)
    thicket=nd.gaussian_filter(boles,5.17)
    age=noise(.018*x,.021*z,121)+.381*noise(.054*x,.048*z,2207)
    cluster=noise(.022*x+.001*z,.017*z-.006*x,196)
    broadleaves=(b[::4,::4]==1).astype('f4')
    sheltered=smooth(.011,.373,old*.614+thicket*.278+np.roll(old,(-1,2),(0,1))*.184+.038*cluster)
    wind=smooth(.19,.841,exposure+.111*cluster+.078*age+.147*(1.-smooth(5.,43.,edge))-.167*sheltered)
    # Dry hummocks can interrupt even a wet meadow. Moisture pools near
    # former river courses and below the high water line on estuaries.
    lee=noise(.063*x+.012*z,.041*z-.023*x,783)
    spring=smooth(-1.21,1.213,nd.gaussian_filter(height,1.98)-height)
    hollow=1.-smooth(-6.18,2.71,above)
    fen=(b[::4,::4]==4).astype('f4')
    seep=(.169*lee+.086*age+.241*spring+.158*hollow+.386*(1.-smooth(.41,3.13,height))
           +.118*fen+.113*broadleaves+.191*sheltered+.149*(1.-smooth(4.,26.,edge))-.153*wind)
    damp=smooth(-.03,.811,seep)
    succ=smooth(-1.38,1.83,age)
    fields=np.stack([damp,sheltered,wind,succ],axis=2)
    data=np.uint8(np.clip(fields*255.+.5,0,255))
    data[height<-3.7,:]=0
    raw.pack('succession.dat',data.tobytes())
    print('Dry / median / wet by growth channel')
    print(np.round(np.percentile(data[~sea],[12,50,88],axis=0),1))
    return data


def grove_layout(h,c,b,prior):
    index=json.loads((raw.OUT/'canopy.json').read_text())
    buf=np.frombuffer(raw.unpack('canopy.dat'),'<f4').copy()
    n=index['trees']
    names=index['kinds']
    trees=buf[:8*n].reshape(n,8)
    solids=buf[8*n:].reshape(-1,4)
    fields=ecology(h,b,trees,names)
    atlas=np.moveaxis(fields,2,0).astype('f4')/255.
    k,x,y,z,s,angle,r,height=trees.T
    woody=~np.isin(k,[names.index(i) for i in STONE+ROOTS])
    damp,shade,wind,age=[sample(plane,(x+HALF)/4,(z+Z0)/4) for plane in atlas]
    region=b[np.rint(z+Z0).astype(int),np.rint(x+HALF).astype(int)]
    boles={kind:(float(np.median(r[k==i]/s[k==i])),float(np.median(height[k==i]/s[k==i])))
           for i,kind in enumerate(names) if kind not in STONE+ROOTS}
    # Give each stand a dominant and an understory taxon. Retain unusual
    # individuals, and the preserved trees around landmarks and streams.
    cohorts=[
        ('rimepine','windthorn','sough','rosewood','reedfan','honey'),
        ('rimepine','mooncap','sough','pearl','rosewood','bottle'),
        ('windthorn','fan','reedfan','sough','pearl','fan'),
        ('rimepine','amber','rimepine','windthorn','ribbon','bottle'),
        ('windthorn','amber','reedfan','mooncap','honey','ribbon'),
        ('bottle','amber','windthorn','bottle','rosewood','ribbon'),
        ('rimepine','windthorn','rimepine','rimepine','amber','windthorn')]
    rng=np.random.default_rng(SEED+2137)
    chance=rng.random(n)
    join=noise(.014*x+.006*z,.015*z-.004*x,819)+.164*noise(.083*x,.077*z,856)
    old=noise(.017*x,.018*z,546)+.172*noise(.072*x,.051*z,792)
    nearby=noise(.037*x,.029*z,3331)
    # Mature is relative to the age of the patch. A seedling belongs to
    # its parent species on the edge, with wind-pruned growth at the rim.
    mix=join+.173*nearby+.391*(damp-.5)+.211*(age-.46)
    band=np.where((wind>.72)|(old<-.46),0,np.where((damp>.491)|(old>.67),4,2))
    chosen=band+np.where(mix>.052,1,0)
    off=np.where(band==0,3,np.where(band==4,2,4))
    chosen=np.where(chance<.124,off,chosen)
    pool=np.array([[names.index(kind) for kind in group] for group in cohorts])
    candidate=pool[region,chosen].astype(int)
    trigger=rng.random(n)<.802
    protected=(x*x+(z+1.)**2<54.**2)|(y<.334)
    # At dawn Mossback feeds on rosewood and Ravel hides a kill beneath
    # a mooncap. Preserve the mature host trees at both feeding grounds.
    for sx,sz in ((6.42*8.,-38.264*8.),(-181.785,-67.632)):
        protected|=(x-sx)**2+(z-sz)**2<17.**2
    for q in crown_points():
        protected|=(x-q['x'])**2+(z-q['z'])**2<22**2
    u,v=x.astype(float)+HALF,z.astype(float)+Z0
    # Increment from measured values. High-frequency river creases, if
    # present, carry unchanged straight through the new half-metre atlas.
    delta=sample(h-prior,u,v)
    revised=trees.copy()
    revised[:,2]+=delta
    R=np.array([boles.get(kind,(1.,1.))[0] for kind in names])
    T=np.array([boles.get(kind,(1.,1.))[1] for kind in names])
    fit=np.minimum(height/T[candidate],r/R[candidate])
    viable=(fit>.381)&(T[candidate]*fit>height*.557)
    colonise=woody&(~protected)&trigger&viable
    scale=1.-np.clip(.231*wind*(1.-shade)+.131*(1.-age)+.069*np.maximum(.0,nearby-.32),0,.416)
    # Narrow gap between the falls and the river. Keep trees below the
    # open ridge in the grazing basin, with small stands on the margins.
    vista=(1.-smooth(13.,33.,np.abs(x-(-15.6+.34*(z+5.7)))))*smooth(34.,91.,z)*(1.-smooth(197.,241.,z))
    scale=np.maximum(.276,scale*(1.-vista*.712))
    scale=np.where((~woody)|protected,1.,np.clip(scale,.276,1.))
    revised[:,0]=np.where(colonise,candidate,k)
    k1=revised[:,0].astype(int)
    next_s=np.where(colonise,np.minimum(fit,s*1.314),s)*scale
    act=woody&(~protected)
    revised[act,4]=next_s[act]
    # Root flare and collider meet at the same centre. The exchange may
    # free space but no new trunk can reach further than the old one.
    revised[act,6]=np.minimum(r,R[k1]*next_s)[act]
    revised[act,7]=np.minimum(height,T[k1]*next_s)[act]
    offset=np.array([.067 if name in ('reedfan','windthorn','sough','rimepine') else .078 for name in names])
    # The half-metre atlas extends a little beyond the hand-cut banks.
    # Exactly reproduce Wild.height on every tree, not only on the stream.
    patch=raw.unpack('micro.dat')
    cells=np.frombuffer(patch,'u1',2500).reshape(50,50)
    micro=np.frombuffer(patch,'<f4',offset=2500).reshape(1032,1032)
    tile=cells[(v//64).astype(int),(u//64).astype(int)].astype(int)-1
    fine=sample(micro,(tile%8)*129+u%64*2,(tile//8)*129+v%64*2)
    ground=np.where(tile>=0,fine,sample(h,u,v))
    revised[act,2]=(ground-offset[k1]*next_s)[act]
    assert np.min(ground[woody])>=-.0001
    solid_index={(pt[0],pt[1]):i for i,pt in enumerate(solids)}
    for j in np.flatnonzero((revised!=trees).any(axis=1)):
        sid=solid_index.get((x[j],z[j]))
        if sid is None:continue
        solids[sid,2]=revised[j,6]
        solids[sid,3]=revised[j,2]+revised[j,7]
    print('Tree exchanges',int((k!=revised[:,0]).sum()),'wind-pruned',int(np.sum(scale<.81)),flush=True)
    assert (np.all(revised[:,6]<=r+.00001) and np.all(revised[:,7]<=height+.00001)
            and np.all(np.isfinite(revised)) and np.array_equal(revised[:10],trees[:10]))
    trees[:]=revised
    raw.pack('canopy.dat',buf.tobytes())
    # No root, surf or shore movements within a metre of the sea.
    assert np.array_equal(h<=0,prior<=0)


def build(src,dest):
    if dest!=src:
        dest.mkdir(exist_ok=True,parents=True)
        for i in src.iterdir():
            if not i.is_file():continue
            q=dest/i.name
            if q.is_file() and q.samefile(i):raise ValueError('Output files linked to source')
            shutil.copyfile(i,q)
    raw.OUT=dest
    h,c,b=raw.load()
    original=h
    h,c=h.copy(),c.copy()
    carve(h,c)
    raw.encode(h,c,b)
    grove_layout(h,c,b,original)
    print('Catchments complete',flush=True)


if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument('--source',type=Path,default=raw.OUT)
    p.add_argument('--dest',type=Path)
    args=p.parse_args()
    build(args.source.resolve(),(args.dest or args.source).resolve())

