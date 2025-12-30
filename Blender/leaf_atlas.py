"""Bake the leaf, petal, fern and spur atlas used by the Starfall garden.

Run this from Blender using its bundled NumPy, or with ordinary Python and
NumPy. No external images are needed. RGBA contains relief, reflected light,
pigmentation and coverage. Each material has a gutter and an independent
seed. The lobes, tertiary venation and insect bites are drawn in material
coordinates so all three follow a blade as it bends in the wind.
"""
from pathlib import Path
from math import sin, cos, pi, tau
import struct
import zlib
import numpy as np

OUTPUT = Path(__file__).resolve().parents[1] / "Godot/assets/materials/lamina.png"
W, H = 256, 512
X, Y = 8, 4
STEP_X, STEP_Y = W - 16, H - 16
ROW, COL = np.indices((H, W), dtype=np.float32)
XU = (COL + .5 - 8) / STEP_X
YV = (ROW + .5 - 8) / STEP_Y


def smooth(a, b, x):
    t = np.clip((x-a)/(b-a), 0., 1.)
    return t*t*(3.-2.*t)


def noise(rng, x, y, nx, ny):
    x = x*nx
    y = y*ny
    ix = np.floor(x).astype('i')
    iy = np.floor(y).astype('i')
    fx = smooth(0., 1., x - ix)
    fy = smooth(0., 1., y - iy)
    grid = rng.standard_normal((ny, nx)).astype('f')
    a, b = ix % nx, (ix+1) % nx
    c, d = iy % ny, (iy+1) % ny
    return ((1.-fx) * (grid[c, a]*(1.-fy)+grid[d, a]*fy) +
            fx * (grid[c, b]*(1.-fy)+grid[d, b]*fy))


def draw_leaf(i, seed=None):
    """A blade in unwrapped coordinates. One side leads the other by part
    of an internode. Guide secondary veins outward to the margin and turn
    fine branches to meet the next rib. Distort low frequencies first.
    """
    rng = np.random.default_rng(3431 + i*103 if seed is None else seed)
    u = 2*XU-1
    v = YV
    q = np.clip(v, 0., 1.)
    lam = np.maximum(.0, np.sin(pi*q))
    phase = rng.uniform(.0, tau)
    wash = noise(rng, XU, YV, 6, 12)
    plane = noise(rng, XU, YV, 15, 33)
    spot = noise(rng, XU, YV, 34, 84)
    heart = noise(rng, XU, YV, 131, 188)
    grain = rng.standard_normal(XU.shape).astype('f')
    center = lam*(.037*np.sin(phase+6.7*q)+.078*(q-.4))
    leaf_x = u-center
    x = np.abs(leaf_x)
    side = leaf_x>0
    dev = (side.astype('f')-.5)
    rounded = np.sqrt(np.maximum(.0, 1.-(1.-2*q)**2))
    margin = .89*lam**.74
    arms = 8
    petal = 8<=i<=11
    # Each plant has its own outline from base to growing point.
    if i==0: # Alder
        margin = .899*lam**.608*(1.12-.28*q)
    elif i==1: # Grey willow
        margin = .922*lam**.815*(.94+.11*q)
        arms=13
    elif i==2: # Red oak
        inner = .088*np.cos(29.*q+.77*dev)
        margin = (.781+inner)*lam**.611*(.946+.207*q)
        arms=6
    elif i==3: # Pointed runner
        margin = .849*lam**.667*(.71+.756*q)
        arms=15
    elif i==4: # Serrated sage
        margin = .892*lam**.598*(.928+.29*q-.174*q*q)
        arms=11
    elif i==5: # Fern
        margin = .842*lam**.706*(1.136-.31*q)
        arms=10
    elif i==6: # Linear. Profile is mostly carried by the 3D blade.
        margin = .94*lam**.631
        arms=27
    elif i==7: # Dry, ragged spear
        margin = .933*lam**.763*(.879+.212*q)
        arms=16
    elif i==8: # Buttercup
        margin = .977*lam**.471*(.583+.731*q)
        arms=11
    elif i==9: # Ray florets
        margin = .907*rounded**.714*(.443+.882*q)
        arms=14
    elif i==10: # Veil iris
        margin = .884*lam**.544*(.691+.46*q+.17*np.sin(9.81*q+1.624))
        arms=15
    elif i==11: # Rock rose
        margin = .879*lam**.361*(.399+.912*q)
        arms=8
    elif i==12: # Wood sorrel
        margin=.927*lam**.339*(.477+.856*q)
        arms=5
    elif i==13: # Golden bracken, wider pinnule
        margin=.793*lam**.628*(1.31-.559*q)
        arms=12
    elif i==14: # Thorn
        margin=.836*lam**.738*(1.371-.554*q)
        arms=7
    elif i==15: # Broad marsh leaf
        margin=.917*lam**.582*(1.191-.454*q)
        arms=22

    k = x / np.maximum(margin,.124)
    # Secondary veins peel away from the central vein at a shallow angle.
    factor = .93 if i<12 else .821
    arg = (q-.129*k*(1.12-.316*k)*factor-.014*np.sin(5.*k)
           +.012*wash-.002*spot)
    delta = arg * arms + np.where(side, .27, .64)
    main = np.abs((delta+.5)%1.-.5)
    fine = np.abs(((delta*3.95+.918*k+.038*plane+.5))%1.-.5)
    fringe = np.abs(((delta*7.9-.188*k+.134*plane+.07*spot+.5))%1.-.5)
    # Finer veinlets extend away from a secondary rib on both sides.
    reticulate = np.abs(((k*13.1 + main*2.731 + .221*plane+.065*spot+.5))%1.-.5)
    center_width = (.014+.019*(1.-q)**2)
    rachis = np.exp(-1.38*(x/center_width)**2)*(1.-.532*q)
    valley = np.exp(-.96*(x/center_width*.424)**2)*(.93-.444*q)
    vessel = np.exp(-1.06*(main/(.0153+.00164*arms))**2) * (1.-.492*k.clip(0,1))
    net = np.exp(-1.8*(fine/.093)**2) * (.326+np.exp(-1.9*main))
    network = (1.-smooth(.021,.142,reticulate))*smooth(.0,.037,main)
    tertiary = (1.-smooth(.042,.162,fringe))*.51 + network
    branches = .759*vessel+.314*net+.127*tertiary

    # V-shaped serrations, rounded lobes, or deeply separated pinnae.
    if i in (5,13):
        splits = smooth(.197,.482,main)
        margin *= 1.-(.29 if i==5 else .42)*splits
        margin *= 1.+.047*np.sin(15.56*delta+.831*phase)
    elif i in (0,2,4,14):
        tooth = (delta*3.1+.035*plane)%1
        tooth = np.minimum(tooth*1.63,(1.-tooth)*3.24)
        margin *= 1.+(.042 if i==0 else .089)*(tooth-.544)
        margin *= .982+.057*np.cos(delta*tau)
    elif i==6:
        folds = np.sin(39.*x+7.1*q+plane*.25)
        branches *= .164
        branches += folds*.168+.063*np.sin(99.*x+9.63*q)
    elif petal:
        # Near-parallel pigment lines fan out at the broad end.
        fan=(leaf_x*(8.4+i*.56)/(.173+.821*q)+.216*wash+.083*plane)
        guide=np.clip((np.cos(fan*tau)+1.)*.5,.0,1.)
        marks=np.exp(-1.1*(np.abs((fan+.5)%1.-.5)/.074)**2)
        branches=guide*.399+marks*.274+.087*network+.147*vessel
        margin *= 1.+.041*np.cos(delta*1.741+.453*phase)
    elif i==15:
        fan=x+1.811*(1.-q)**2+.019*wash
        branches = .282*(1.-smooth(.0,.261,np.abs((fan*6.+.5)%1.-.5))) + .32*branches
    margin *= 1.+.019*wash+.012*plane+.006*spot+.004*heart
    margin *= 1.+.032*dev*np.sin(17.43*q+phase)
    outline=margin-x
    if petal or i==12:
        notch=(.027 if i!=12 else .131)*np.exp(-1.61*(leaf_x/.142)**2)
        notch += (.006+.005*np.cos(21.*leaf_x))*(.258+.775*x)
        if i==9:notch+=.042*np.exp(-1.84*((x-.359)/.113)**2)
        outline=np.minimum(outline,(1.-v-notch+.002*plane)*1.985)
    # Chewed edges and a few interior perforations on the older blades.
    wounds=0.
    if i in (0,2,4,5,7,13,14,15):
        count=17 if i==7 else rng.integers(3,9)
        for j in range(count):
            y0=rng.uniform(.176,.913)
            x0=margin[int(y0*(H-16)+8),W//2]
            x0*=(-1. if rng.random()<.5 else 1.)*rng.uniform(.571 if j==0 else .852,1.027)
            radius=rng.uniform(.011,.104) if i==7 else rng.uniform(.006,.052)
            tilt=rng.uniform(-.8,.8)
            d=(leaf_x-x0+tilt*(v-y0))**2+((v-y0)*rng.uniform(1.61,3.39))**2
            oval=np.sqrt(d)-radius*(.941+.064*plane+.089*spot)
            outline=np.minimum(outline,oval)
            wounds=np.maximum(wounds,1.-smooth(.017,.066,oval))
    # Flecks of anthocyanin and a drier rim. Raised tissue catches a thin
    # light along the pale central vein even if the sides bend away.
    rim=1.-smooth(.0,.043,outline)
    speckle=smooth(1.173,1.793,.836*spot+.437*heart+.416*plane)
    weather=smooth(.742,1.573,wash*.663+plane*.347+spot*.128+.521*k.clip(.0,1.))
    warmth=.352+.115*(q-.3)+.043*wash+.017*plane+.027*spot
    warmth+=.161*weather+.047*rim+.141*wounds
    senescence=(.16 if i in (7,13,15) else .045 if not petal else .018)
    warmth+=speckle*senescence
    if petal:
        warmth -= (.224+branches*.041)*(1.-smooth(.04,.419,q))
        warmth+=.092*smooth(.73,.957,q)
    shade=.487+.076*wash+.039*plane+.025*spot+.026*heart+.024*grain
    shade+=.143*branches+.296*rachis-.103*valley-.219*speckle*senescence
    shade+=.033*rim-.129*wounds-.029*weather
    shade+=.041*(1. if petal else -1.)*k.clip(.0,1.)
    relief=.517+.017*wash+.022*plane+.021*spot+.011*grain+.008*heart
    relief+=.244*branches+.413*rachis-.141*valley-.106*rim-.097*wounds
    coverage=smooth(-.005,.005,outline)*smooth(0.,.0125,lam)
    return np.stack([relief,shade,warmth,coverage],-1).clip(.0,1.).astype('f')


# Each frond is made of whole blades with their own vein networks. Size,
# curl and light response change along the internodes. At arm's length the
# woody shoots are reinforced with individual modeled buds and end leaves.
def twiglet(index,blades):
    """A small branch with a woody midrib and alternate, branching side
    stems. Each of the little leaves is drawn from a veined source blade,
    then turned independently. Empty axils give the sprays depth in a tree.
    """
    rng=np.random.default_rng(211453+index*229)
    r=rng.uniform
    kind=(index-16)//2
    # Alder, willow, oak, spindle, fern, sage, spruce, hawthorn in pixels.
    species,n,ranks,slope,length,width=[
        (0,5,3,.092,42.,13.7),(1,6,3,.154,45.,8.4),
        (2,5,3,.107,41.,14.1),(3,5,3,.134,43.,11.7),
        (5,6,3,.119,41.,10.),(4,5,3,.114,39.,13.2),
        (6,8,7,.164,32.,4.6),(14,5,3,.097,38.,13.4)][kind]
    conifer=kind==6
    pale=kind in (0,2,7)
    phase=r(0.,tau)
    twist=r(.021,.059)
    col=COL+.5
    row=ROW+.5
    bark=rng.normal(.0,.047,XU.shape).astype('f')
    surface=np.stack([.48+bark,.381+bark,.427+bark,bark*.0],-1)
    def p(u,v):
        return np.array([8.+STEP_X*u,8.+STEP_Y*v])
    def axis(t):
        return p(.5+twist*sin(pi*t)*sin(t*6.3+phase),t)
    def paint(a,b,half,spec,light=.7,stress=.0):
        span=b-a
        w=half+3.
        i0=max(1,int(min(a[0],b[0])-w))
        i1=min(W-1,int(max(a[0],b[0])+w+1))
        j0=max(1,int(min(a[1],b[1])-w))
        j1=min(H-1,int(max(a[1],b[1])+w+1))
        if i1<=i0 or j1<=j0:return
        rect=np.s_[j0:j1,i0:i1]
        x=col[rect]-a[0]
        y=row[rect]-a[1]
        h=max(1.,np.linalg.norm(span))
        u=(x*span[1]-y*span[0])/h
        v=(x*span[0]+y*span[1])/(h*h)
        if spec<0:
            t=v.clip(0.,1.)
            off=np.hypot(x-t*span[0],y-t*span[1])
            width=half*(1.-t*.181)
            alpha=smooth(-.694,.683,width-off)
            grain=bark[rect]
            source=np.stack([.593-.141*off/width+grain,.351+grain-.053*u/width,.61+grain],-1)
        else:
            u=u/half+r(-.238,.237)*np.sin(np.pi*v)
            ix=(8.+(u+1.)*STEP_X*.5).clip(0.,W-1.).astype('i')
            iy=(8.+v*STEP_Y).clip(0.,H-1.).astype('i')
            blade=blades[spec][iy,ix]
            alpha=blade[:,:,3]
            source=blade[:,:,:3]
            source[:,:,1]*=light*(.79+.237*v.clip(.0,1.))
            source[:,:,2]+=stress
            source[:,:,0]+=.073*u
        target=surface[rect]
        target[:,:,:3]+=alpha[:,:,None]*(source-target[:,:,:3])
        target[:,:,3]=np.maximum(target[:,:,3],alpha)
    def leaf(o,d,scale,across=1.):
        # Keep the petiole intact underneath the broad lamina.
        aim=d/np.linalg.norm(d)
        s=o+aim*scale*.087
        # Fold the whole leaf into the gap beside this rachis. Isolated
        # border clips read as triangular, saw-cut twigs at a distance.
        margin=min(o[0]-11.,W-11.-o[0]) if aim[0]==0. else (W-12.-o[0] if aim[0]>.0 else o[0]-12.)
        scale=min(scale,max(3.,margin/max(.001,abs(aim[0]))))
        b=o+aim*scale
        paint(o,s+aim*2.4,.849,-1)
        size=width*scale*across*r(.837,1.18)/length
        paint(s,b,size,species,r(.709,1.17),r(-.083,.129))
    rays=[]
    for j in range(24):
        paint(axis(.899*j/24),axis(.899*(j+1)/24),2.271-.05*j,-1)
    for j in range(n):
        for side in (-1,1):
            s=(j+(.237 if side<0 else .754)+r(-.18,.178))/n
            if j>0 and j<n-1 and r(0.,1.)<.082:continue
            y=.051+.716*s
            x0=axis(y)
            reach=(.303-.124*s+.067*sin(pi*s))*r(.873,1.194)
            rise=slope*r(.681,1.284)+.046*s
            tendril=p(.5+reach*side,y+rise)
            tang=(tendril-x0)/np.linalg.norm(tendril-x0)
            across=np.array([-tang[1],tang[0]])
            flex=r(-9.,12.)
            def center(q):return x0*(1.-q)+tendril*q+across*flex*sin(q*pi)
            for k in range(6):
                paint(center(k/6),center((k+1)/6),1.9-.168*k,-1)
            growth=.937+.191*sin(s*pi)-.157*s
            for k in range(ranks*2+1):
                q=(k+r(.271,.826))/(2*ranks+2.23)
                a=-1 if k%2 else 1
                tilt=r(.491,1.109) if pale else r(.297,.724) if not conifer else r(.426,1.064)
                orig=center(q)
                angle=(tang*max(.21,.637*q+r(.163,.743))+a*across*tilt)
                size=length*growth*r(.763,1.257)*(.913+.127*sin(q*pi)-.083*q)
                rays.append((orig,angle,size,r(.763,1.112)))
            rays.append((center(.893),tang,length*growth*.69,.781))
    for side in (0,1,-1):
        rays.append((axis(.843+.041*(1-abs(side))),np.array([side*.797,1.]),length*r(.925,1.182),.867))
    rng.shuffle(rays)
    for group in rays:leaf(*group)
    # Old axils sit in shade. The remote edge catches diffuse skylight
    # and holds a little warmth at the tips of the later shoots.
    surface[:,:,1]*=.921+.127*YV+.093*np.sin(9.741*YV+5.47*XU+phase)
    surface[:,:,2]+=.036*np.sin(16.13*YV+8.48*XU+phase)
    surface[:,:,3]*=smooth(-.001,.024,XU)*smooth(1.,.983,XU)*smooth(1.,.967,YV)
    for _ in range(5):
        keep=surface[:,:,3:4]
        adj=sum(np.roll(surface[:,:,:3],s,axis=(0,1)) for s in ((1,0),(-1,0),(0,1),(0,-1)))
        surface[:,:,:3]+=(1.-keep)*(adj*.25-surface[:,:,:3])
    return surface.clip(.0,1.)



def needles(index):
    """Project a recurved fir branch into the same material as a leaf.

    The small atlas follows an individual year's shoot. The large one
    branches once more, leaving long windows up to the main axis. Draw
    every needle from the actual midrib so the coverage mips also carry
    the fork and tip structure when the bough is a few pixels wide.
    """
    bough=index>=32
    cols,rows=(512,1024) if bough else (W,H)
    w,h=cols-16,rows-16
    rng=np.random.default_rng(411+index*5317)
    r=rng.uniform
    pale=index%2
    y,x=np.indices((rows,cols),dtype='f')+.5
    grain=rng.normal(.0,.026,x.shape).astype('f')
    sheet=np.stack([.477+grain,.412+grain,.37+grain,grain*.0],-1)
    phase=r(.0,tau)
    def rot(v):return np.array((-v[1],v[0]))
    def unit(v):return v/max(.001,np.linalg.norm(v))
    def axis(t):
        wave=.025*sin(t*6.434+phase)+.029*sin(t*9.36+phase*1.651)
        return np.array((cols*.5+w*wave*sin(pi*t),8.+t*h))
    def mark(a,b,radius,gain,age,wood=False):
        # Subpixel taper. Keep the terminal point softly rounded.
        pad=radius+1.41
        ix=max(0,int(min(a[0],b[0])-pad))
        iy=max(0,int(min(a[1],b[1])-pad))
        jx=min(cols,int(max(a[0],b[0])+pad+1))
        jy=min(rows,int(max(a[1],b[1])+pad+1))
        if jx<=ix or jy<=iy:return
        patch=np.s_[iy:jy,ix:jx]
        vx=x[patch]-a[0]
        vy=y[patch]-a[1]
        dx,dy=b-a
        length=max(.001,(dx*dx+dy*dy)**.5)
        u=(vx*dy-vy*dx)/length
        v=(vx*dx+vy*dy)/length
        t=np.clip(v/length,.0,1.)
        if wood:
            width=radius*(1.-.037*t)
        else:
            width=radius*(.847+t*(.987-1.693*t*t))
            u+=radius*t*(1.-t)*1.214
        rad=np.sqrt((v-t*length)**2+u*u)
        alpha=smooth(-.71,.71,width-rad)
        roll=.5-.397*np.clip(rad/width,.0,1.)
        half=u/radius
        tone=grain[patch]
        relief=.424+.536*roll+.054*half+tone
        light=gain*(.788+(.04 if wood else .28)*t+.223*roll+.126*half)+tone
        warmth=age+.081*(1.-t)+tone
        out=sheet[patch]
        for i,c in enumerate((relief,light,warmth)):
            out[:,:,i]+=(c-out[:,:,i])*alpha
        # Preserve coverage where multiple narrow needles cross.
        out[:,:,3]+=alpha*(1.-out[:,:,3])
    def bark(curve,count,thick,dim):
        for i in range(count):
            t=i/count
            mark(curve(t),curve((i+1)/count),thick*(1.-.718*t),
                 dim*(.341+.148*t),.534-.093*t,True)
    def sprig(origin,end,length,width,dim,age):
        aim=unit(end-origin)
        sideways=rot(aim)
        bend=r(-.08,.13)*np.linalg.norm(end-origin)
        def at(t):return origin+(end-origin)*t+sideways*(bend*sin(t*pi))
        bark(at,5,width*.96,dim)
        n=int(np.linalg.norm(end-origin)/width*r(.736,1.041))
        for i in range(n):
            t=(i+r(.129,.921))/n
            side=(-1)**i
            start=at(t)
            # Older pairs spread and tangle further back. New needles
            # turn upward around a tightly packed, glaucous growth tip.
            sweep=.89+r(-.327,.381)-.527*t+.094*pale
            d=unit(aim*cos(sweep)+side*sideways*sin(sweep))
            size=length*r(.781,1.237)*(1.-.26*t*t)
            brush=width*r(.702,1.149)
            gain=dim*(.84+.201*t)*r(.381,.624)
            mark(start,start+d*size,brush,gain,age+r(-.063,.083))
        mark(at(.84),end+aim*length*.831,width*1.113,.576*dim,.271)
    bark(lambda t:axis(.922*t),38,4.6 if bough else 2.817,.911)
    count=(14-pale) if bough else 8-pale
    for i in range(count):
        for side in (-1,1):
            t=(i+(.183 if side==1 else .691)+r(-.168,.143))/count
            y0=.059+.779*t
            root=axis(y0)
            span=(.302+.067*sin(pi*t)-.141*t)*r(.68,1.118)
            fall=.093+.052*t+r(-.048,.092)+pale*.041
            if (i+int(side==1))%4==1:fall*=.716
            tip=root+np.array((span*side*w,fall*h))
            tip[0]=max(.137*cols,min(cols*.863,tip[0]))
            tip[1]=min(rows*.931,tip[1])
            lateral=unit(tip-root)
            across=rot(lateral)
            bend=side*r(-.053,.043)*w
            def point(u):return root+(tip-root)*u+across*bend*sin(u*pi)
            gain=r(.714,1.194)*(.913+.116*t)
            age=.346+r(-.088,.062)-t*.096
            if bough:
                bark(point,8,2.217,gain)
                count2=int(r(5.2,8.618))
                for k in range(count2):
                    u=(k+r(.04,.69))/count2
                    a=point(u)
                    tilt=(-1)**k*r(.513,1.077)*(1.-.304*u)
                    d=unit(lateral*cos(tilt)+across*sin(tilt))
                    length=r(48.,94.)*(1.-.344*u)*(.973-.241*t)
                    # Raised wingtips contract near the texture margin.
                    end=a+d*length
                    end[0]=min(cols-38.,max(38.,end[0]))
                    end[1]=min(rows-38.,max(38.,end[1]))
                    sprig(a,end,r(16.,26.),r(1.43,2.11),gain*r(.814,1.219),age+r(-.068,.057))
                sprig(point(.556),tip+lateral*19.,19.,1.964,gain*1.183,age-.083)
            else:
                sprig(root,tip,r(19.,32.),r(1.27,2.397),gain,age)
    for j in range(3):
        end=np.array([cols*(.5+.106*(j-1)),rows*(.939 if j==1 else .923)])
        sprig(axis(.837+j*.019),end,29. if bough else 21.,1.86,1.153,.269)
    sheet[:,:,3]*=smooth(7.,19.,x)*smooth(cols-7.,cols-19.,x)*smooth(rows-7.,rows-17.,y)
    # Dilation of the pigment only avoids dark fringes on the first mips.
    for _ in range(3):
        adj=sum(np.roll(sheet[:,:,:3],s,axis=(0,1)) for s in ((1,0),(-1,0),(0,1),(0,-1)))
        sheet[:,:,:3]+=(1.-sheet[:,:,3:4])*(adj*.25-sheet[:,:,:3])
    return sheet.clip(.0,1.)



def draw_shoot(i, blades):
    if i in (28,29):return needles(i)
    if i not in (24,25):return twiglet(i,blades)
    rng = np.random.default_rng(3279 + i*353)
    random = rng.uniform
    species,steps,width,yaw,drop=(5 if i==24 else 13,8 if i==24 else 7,.41,.091,.014)
    phase=random(0.,tau)
    jitter=random(.038,.083)
    bow=lambda t: np.sin(pi*t)*np.sin(phase+4.348*t)*jitter
    dx=(XU-.5-bow(YV))*STEP_X
    stem=2.24-1.18*YV
    rad=dx/stem
    curl=np.sqrt(np.maximum(0.,1.-rad**2))
    grain=rng.standard_normal(XU.shape).astype('f')*.029
    surface=np.stack([.596+grain+.18*curl,.442+.133*curl+grain,
                      .537+grain+.069*(1.-YV),
                      smooth(-.556,.556,stem-np.abs(dx))*smooth(-.003,.001,YV)*smooth(.913,.894,YV)],-1)

    def apply(x0,y0,x1,y1,wide,spec,brightness,stain):
        # Blit just the bounding region, in pixels for isotropic transforms.
        a=(8+STEP_X*x0,8+STEP_Y*y0)
        b=(8+STEP_X*x1,8+STEP_Y*y1)
        left=max(0,int(min(a[0],b[0])-wide-3))
        top=max(0,int(min(a[1],b[1])-wide-3))
        rect=np.s_[top:min(H,int(max(a[1],b[1])+wide+3)),
                   left:min(W,int(max(a[0],b[0])+wide+3))]
        delta_x=COL[rect]+.5-a[0]
        delta_y=ROW[rect]+.5-a[1]
        x=b[0]-a[0]
        y=b[1]-a[1]
        length=(x*x+y*y)**.5
        v=(delta_x*x+delta_y*y)/(length*length)
        u=(delta_x*y-delta_y*x)/(length*wide)
        # The vein at the base overlaps the growing tip of its petiole.
        turn=random(-.18,.19)
        u+=turn*v*(1.-v)*4.
        ix=(8+(u+1)*(STEP_X*.5)).clip(.0,W-1).astype('i')
        iy=(8+STEP_Y*v).clip(.0,H-1).astype('i')
        src=blades[spec][iy,ix].copy()
        src[:,:,1]*=brightness*(.799+.231*v.clip(0.,1.))
        src[:,:,2]+=stain
        src[:,:,0]+=.062*np.sin(u*2.14+turn*5.1)
        old=surface[rect]
        keep=src[:,:,3:4]
        old[:,:,:3]+=keep*(src[:,:,:3]-old[:,:,:3])
        old[:,:,3]=np.maximum(old[:,:,3],src[:,:,3])
    offsets=random(.0,.08)
    for j in range(steps):
        for s in (-1,1):
            t=(j+(.17 if s==1 else .61)+random(-.128,.116))/steps
            y0=.048+offsets+.717*t
            x0=.5+bow(y0)
            size=.643+.357*sin(pi*t)-.219*t
            reach=min(.478,.462*size*random(.896,1.214))
            x1=np.clip(x0+s*reach,.029,.971)
            y1=min(.958,y0+yaw*random(.617,1.238)+drop*t)
            wide=.485*STEP_X*reach*width*random(.853,1.165)
            alt=species
            apply(x0,y0,x1,y1,wide,alt,random(.79,1.246),random(-.125,.174))
    start=.821
    apply(.5+bow(start),start,.5+random(-.057,.054),.996,
          width*49.,species,1.157,-.028)
    surface[:,:,3]*=smooth(.0,.022,XU)*smooth(1.,.981,XU)*smooth(1.,.989,YV)
    # Propagate the material a little under the cut edge for clean mips.
    for _ in range(4):
        mask=surface[:,:,3:4]
        spread=sum(np.roll(surface,shift,axis=(0,1))[:,:,:3] for shift in ((1,0),(-1,0),(0,1),(0,-1)))
        surface[:,:,:3]+=(1.-mask)*(spread*.25-surface[:,:,:3])
    return surface.clip(.0,1.)


def write_png(path, image):
    def chunk(tag,data):
        return struct.pack('>I',len(data))+tag+data+struct.pack('>I',zlib.crc32(tag+data))
    height,width,_=image.shape
    data=b''.join(b'\0'+line.tobytes() for line in image)
    header=struct.pack('>2I5B',width,height,8,6,0,0,0)
    path.write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',header)+
                     chunk(b'IDAT',zlib.compress(data,6))+chunk(b'IEND',b''))


def bake(path=OUTPUT):
    blades=[draw_leaf(i) for i in range(16)]
    atlas=np.empty((Y*H,X*W,4),np.uint8)
    for i in range(X*Y):
        chart=blades[i] if i<16 else draw_shoot(i,blades)
        y,x=divmod(i,X)
        # Ten bits of tangent information isn't needed at a distance. Keep
        # 7-bit relief and 6-bit pigment to reduce uncorrelated pixel grain.
        pixels=(chart*255.+.5).astype(np.uint8)
        pixels[:,:,:3] &= np.array([254,252,252],dtype=np.uint8)
        atlas[y*H:(y+1)*H,x*W:(x+1)*W]=pixels
    write_png(path,atlas)
    print("Baked",X*Y,"laminae to",path)


if __name__=='__main__':
    bake()


def preview_material(mat):
    """Use the same per-vertex atlas charts in the editable Blender file.
    Other tissues keep the existing pigment material and bump.
    """
    import bpy
    image=bpy.data.images.load(str(OUTPUT))
    image.alpha_mode='CHANNEL_PACKED'
    image.colorspace_settings.name='Non-Color'
    image.pack()
    image.filepath='//../Godot/assets/materials/'+OUTPUT.name
    for source in image.packed_files:source.filepath=image.filepath
    nodes=mat.node_tree.nodes
    link=mat.node_tree.links.new
    shader=next(n for n in nodes if n.type=='BSDF_PRINCIPLED')
    pigment=next(n for n in nodes if n.type=='VERTEX_COLOR')
    grain=next(n for n in nodes if n.type=='BUMP')
    for n in nodes:
        if n.type not in ('BSDF_PRINCIPLED','OUTPUT_MATERIAL'):
            n.location.x-=601
            n.location.y-=317
    def add(kind,x,y):
        node=nodes.new('ShaderNode'+kind)
        node.location=(x,y)
        return node
    attrib=add('Attribute',-1491,423)
    attrib.attribute_name='Lamina'
    tex=add('TexImage',-1171,573)
    tex.image=image
    link(attrib.outputs['Vector'],tex.inputs['Vector'])
    coords=add('SeparateXYZ',-1171,194)
    link(attrib.outputs['Vector'],coords.inputs['Vector'])
    lacks=add('Math',-819,367)
    lacks.operation='SUBTRACT'
    lacks.inputs[0].default_value=1.
    link(coords.outputs['Z'],lacks.inputs[1])
    alpha=add('Math',-461,559)
    alpha.operation='MAXIMUM'
    link(tex.outputs['Alpha'],alpha.inputs[0])
    link(lacks.outputs[0],alpha.inputs[1])
    link(alpha.outputs[0],shader.inputs['Alpha'])
    channels=add('SeparateColor',-816,623)
    link(tex.outputs['Color'],channels.inputs['Color'])
    reflectance=add('Math',-471,233)
    reflectance.operation='MULTIPLY'
    reflectance.inputs[1].default_value=2.
    link(channels.outputs[1],reflectance.inputs[0])
    tint=add('MixRGB',-191,421)
    tint.blend_type='MULTIPLY'
    link(coords.outputs['Z'],tint.inputs[0])
    link(pigment.outputs['Color'],tint.inputs[1])
    link(reflectance.outputs[0],tint.inputs[2])
    link(tint.outputs[0],shader.inputs['Base Color'])
    relief=add('Bump',-193,-199)
    relief.inputs["Distance"].default_value=.0018
    link(channels.outputs[0],relief.inputs['Height'])
    link(coords.outputs['Z'],relief.inputs['Strength'])
    link(grain.outputs[0],relief.inputs['Normal'])
    link(relief.outputs[0],shader.inputs['Normal'])


def preview_charts(mesh,rows):
    uv=rows[:,11:13]
    x,y=uv.T
    folded=(x>1.5)&(((y>=1.91)&(y<3.1))|((y>=6.)&(y<7.1)))
    chart=np.floor((x-1.5)*.5)
    # Match the runtime shader and the mixed atlas used in the survey.
    u=(x-2.-2.*chart).clip(-.011,1.011)
    v=y%1.
    U=(W*(chart%X)+8+STEP_X*u)/(W*X)
    V=1.-(H*np.floor(chart/X)+8+STEP_Y*v)/(H*Y)
    data=np.stack([U,V,folded],axis=-1).astype('<f4')
    data[~folded]=0.
    mesh.attributes.new('Lamina','FLOAT_VECTOR','POINT').data.foreach_set('vector',data.ravel())

