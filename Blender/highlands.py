"""Starfall relief and field survey. Run after glen.py.

The two optional digital elevation inputs are US Geological Survey 3DEP
public-domain 1/3 arc-second grids. The portable project contains compact
height data and needs no network access. To replace either swatch refer to
the survey rectangle and gdal_translate instructions in BUILD.md.
"""
from pathlib import Path
import argparse, json, re, struct
import numpy as np
import zstandard
from scipy import ndimage as nd
from scipy.spatial import cKDTree

ROOT=Path(__file__).resolve().parents[1]/'Godot'
OUT=ROOT/'art/highlands'
N=3201
HALF=1600
Z0=1792
G=64
S=50
SEED=2043691
OFFSETS={'rush':(0,0),'longwater':(0,0),'burn':(0,0),'glen':(80,-198),
         'gorge':(-573,-236),'highland':(-302,-485),'divide':(-548,-532),
         'basalt':(798,-115),'fen':(-18,654),'scree':(154,647)}
BAY=(-294,140)
CROWNS=[
    # Individuals, never randomly scaled up. Placement dictates root pads
    # and interrupted crowns. Each tree is a permanent world landmark.
    ('mistwood',-481,-328,1.163,.862,'The Choir'),
    ('redvault',297,-152,1.12,2.118,'Ember Mother'),
    ('mossdrake',-351,80,1.017,5.133,'The Leaning Elder'),
    ('mistwood',-699,-621,.941,4.702,'Cloud Harp'),
    ('redvault',-122,436,1.248,1.541,'Siltkeeper'),
    ('mossdrake',-789,-121,1.289,3.323,'Windward Root'),
    ('mistwood',455,-451,1.298,.377,'White Pillar'),
    ('redvault',168,738,.884,5.103,'The Old Lantern'),
    ('mossdrake',70,-584,1.042,3.153,'Northwatch')]
# The ring of rocks around the first burrow must be clear of the approach
# down the Longwater. Some young of unrelated species live closer to home.
BURROWS={0:(-7.1,24.8),1:(54.,-136.),2:(32.,-32.),3:(-46.,82.),4:(116.,-140.)}
SCALE=8.

def pack(path,data,amount=6):
    enc=zstandard.ZstdCompressor(level=amount,threads=1)
    (OUT/path).write_bytes(enc.compress(data))
    print(path,'%.1f MiB -> %.1f MiB'%(len(data)/1048576,(OUT/path).stat().st_size/1048576),flush=True)

def unpack(path):
    return zstandard.ZstdDecompressor().decompress((OUT/path).read_bytes())

def register(src):
    # Cache natural drainage geometry as delta-coded whole metres.
    pages=[]
    for name in ['sanjuan','sierra']:
        head=(src/(name+'.hdr')).read_text()
        w,h=[int(re.search(s+r'\s*=\s*(\d+)',head)[1]) for s in ['samples','lines']]
        a=np.fromfile(src/(name+'.raw'),'<f4').reshape(h,w)
        g=nd.zoom(a,(1650./h,3000./w),order=1,prefilter=False).round().astype('<i2')
        pages.append(np.diff(g,axis=1,prepend=np.zeros((1650,1),'<i2')).tobytes())
    pack('folds.dat',b''.join(pages),8)

def source():
    a=(ROOT/'assets/terrain/island.map').read_bytes()
    return (np.frombuffer(a,'<f4',801**2).reshape(801,801),
            np.frombuffer(a,'u1',801**2*4,801**2*4).reshape(801,801,4),
            np.frombuffer(a,'u1',801**2,801**2*8).reshape(801,801))

def smooth(a,b,t):
    q=np.clip((t-a)/(b-a),0,1)
    return q*q*(3.-2.*q)

def bell(x,z,x0,z0,w,d):
    return np.exp(-np.square((x-x0)/w)-np.square((z-z0)/d))

def blend(a,b,t):
    return a+(b-a)*t

def centered(region):
    iz,ix=region
    x=np.arange(ix.start,ix.stop,dtype='f4')[None,:]-HALF
    z=np.arange(iz.start,iz.stop,dtype='f4')[:,None]-Z0
    return x,z

def bounds(x,z,r,d=None):
    if d is None:d=r
    return np.s_[max(0,int(z+Z0-d)):min(N,int(z+Z0+d+1)),max(0,int(x+HALF-r)):min(N,int(x+HALF+r+1))]

def sample(data,u,v,method=1):
    return nd.map_coordinates(data,np.broadcast_arrays(v,u),order=method,prefilter=False,mode='reflect')

def old(data,x,z):
    return sample(data,400.+2.*x,448.+2.*z)

def noise(rng,step):
    size=int((N-1)/step)+3
    grid=rng.standard_normal((size,size),dtype='f4')
    # Extent includes the shared sample on all four sides.
    return nd.zoom(grid,N/size,order=1 if step<4 else 3,mode='reflect',prefilter=step>=4).astype('f4')

def ridge(a,width):
    # Preserve ravines and eroded talus in this elevation swatch while
    # removing broad regional fall associated with its original watershed.
    low=nd.uniform_filter(nd.uniform_filter(a,width),max(1,int(.61*width)))
    return a-low

def compose():
    rng=np.random.default_rng(SEED)
    x,z=centered( (slice(0,N),slice(0,N)))
    src,rgba,regions=source()
    layers=np.frombuffer(unpack('folds.dat'),'<i2').reshape(2,1650,3000).cumsum(axis=2,dtype='i4').astype('f4')
    a,b=layers
    # Lower the swelling between ranges. Keep finely broken silhouettes
    # and erosion rills on the high crests. Warp only inland slopes.
    fold=ridge(a,251)
    cirque=ridge(b,207)
    high=ridge(a,48)
    valley=noise(rng,87)
    hills=noise(rng,36)
    boulder=noise(rng,12)
    seams=noise(rng,4.6)
    grain=noise(rng,1.56)
    original=old(src,x*.125,z*.125)
    inland=smooth(.107,4.16,original)
    u=x+(11.6*valley+4.2*hills+1.61*boulder)*inland+1.82*boulder+.46*seams
    v=z+(-7.6*valley+6.4*hills-1.83*boulder)*inland+1.18*hills+1.31*seams
    base=old(src,u*.125,v*.125)
    # Incision and abrasion on the coast. Restrict broad vertical scaling
    # to higher places. The glens remain navigable in both directions.
    mountains=smooth(1.36,15.,base)
    steep=sample(cirque,1417+.91*x+.486*z,588-.31*x+1.047*z)
    sub=sample(fold,1159-.47*x+.92*z,617+.83*x+.31*z)
    drift=sample(high,2140+1.89*x+1.42*z,226-1.539*x+1.73*z)
    coastal=.081*seams+.055*grain+.17*boulder
    rib=mountains*(.063*steep+.037*sub)+inland*(.016*sub+.021*drift)
    scales=1.811+6.32*mountains
    H=blend(base*2.37,np.maximum(.11,scales*base+rib+(hills*1.31+.53*boulder)*inland),smooth(-.06,.48,base))
    # A main through-valley splits the highlands into three planes along
    # the eye line. There is real terrain under the far silhouettes.
    for cx,cz,wx,dz,angle,focal,salt in [
        (-50.,248.,265.,118.,-.207,48.,0),
        (218.,336.,235.,104.,.461,72.,1),
        (-192.,404.,146.,188.,-.295,80.,2),
        (12.,517.,223.,226.,-.392,106.,3),
        (183.,663.,261.,208.,.178,134.,4),
        (-368.,-787.,197.,263.,.303,68.,5),
        (705.,-414.,246.,350.,.67,92.,6),
        (-781.,-270.,221.,129.,.44,61.,7)]:
        reg=bounds(cx,cz,wx*1.7,dz*1.7)
        X,Z=centered(reg)
        U=X-cx+valley[reg]*15.87+hills[reg]*7.21
        V=Z-cz+hills[reg]*8.3+seams[reg]*1.66
        d=(U/wx)**2+((V+angle*U)/dz)**2
        ridge_base=np.square(np.maximum(0.,1.-.61*d))
        k=1.59 if salt%2==0 else 1.32
        band=(ridge_base+.18*ridge_base**.25)
        raised=sample([fold,cirque][salt%2],(1510.+198*salt+1.613*V+.27*U),(585.+164*salt+k*U))
        teeth=sample(high,1132.+119*salt+2.36*U-.883*V,631+1.56*U+2.61*V)
        height=focal*band*(.794+.166*hills[reg])+.126*raised*band+.044*teeth*band
        height=np.maximum(.0,height)*smooth(.041,1.42,base[reg])
        H[reg]+=height
    # Two rocky gateposts frame the glen, with the valley clear between.
    for cx,cz,wx,wz,h in [(47.,103.,34.,61.,11.4),(-79.,112.,44.,53.,18.1),(98.,65.,48.,41.,8.),(-56.,48.,22.,34.,8.6)]:
        reg=bounds(cx,cz,wx*2.6,wz*2.6)
        X,Z=centered(reg)
        lump=bell(X+seams[reg]*1.06+boulder[reg]*2.,Z+hills[reg]*3.,cx,cz,wx,wz)
        H[reg]+=lump*(h+.036*drift[reg]+1.221*seams[reg]+.746*grain[reg])*smooth(.08,1.417,base[reg])
    H+=coastal*(1.+mountains*5.)+inland*(.562*boulder+.111*seams+.133*grain)
    # Keep isolated spires rugged without creating impassable spikes
    # from single survey returns.
    H=nd.gaussian_filter(H,.476,mode="nearest")
    # Preserve the distribution of habitats, use a restrained mineral
    # base colour and a low-frequency field for grass/peat cover.
    habitats=sample(regions,400.+.25*u,448.+.25*v,0)
    colors=np.zeros((N,N,4),dtype='u1')
    shade=1.+.059*hills+.03*grain+.04*seams
    for i in range(4):
        t=sample(rgba[:,:,i],400.+.25*u,448.+.25*v).astype('f4')
        if i==3:
            t=np.clip(t*1.321+11.+np.minimum(1.,np.abs(hills))*22.+21.*boulder,0.,255.)*smooth(-.043,.53,H)
            t*=1.-.88*smooth(80.,180.,H)
        else:t*=shade
        colors[:,:,i]=np.clip(t,0,255).astype('u1')
    return H,colors,habitats


def survey_points():
    # The outer ranges were surveyed on the existing terrain, with home
    # sites picked on natural shelves. Only the original terraces are cut.
    br=(ROOT/'simulation/ranges.gd').read_text().split('const FIRST_RANGES=[')[1].split('const HOMES=')[0]
    rows=re.findall(r'\["(\w+)",([-\d.]+),([-\d.]+),',br)
    if not rows:raise ValueError('Missing nest terraces')
    for i,row in enumerate(rows):
        kind,x,z=row
        bx,bz=BURROWS.get(i,(float(x)*8.,float(z)*8.))
        yield i,kind,bx,bz,float(x),float(z)

def crown_points():
    info=json.loads((ROOT/'assets/catalog/titans.json').read_text())
    for kind,x,z,s,a,name in CROWNS:
        yield dict(kind=kind,x=x,z=z,scale=s,angle=a,name=name,giant=True,height=info[kind]['height']*s,
                   radius=info[kind]['roots'][0][2]*s,roots=info[kind]['roots'])

def contour(x,z,base,extent,feather):
    left,right,top,bottom=extent
    inside=np.minimum(np.minimum(x-left,right-x),np.minimum(z-top,bottom-z))
    return blend(base,1.,smooth(-feather,0.,inside))

def patches():
    # The nursery and Tide Run keep characteristic metres of shoreline.
    # The raised upper falls retain their Blender-native slope.
    yield (-40.,41.,-26.,49.),(0,0),13.,'longwater'
    yield (-74.,-37.,5.,45.),BAY,14.,'lagoon'
    for run in json.loads((ROOT/'art/streams/catchments.json').read_text()):
        if run['id'] in ['burn','rush','longwater']:continue
        points=np.array(run['course'])[:,:2]
        x0,z0=points.min(0)-5.25
        x1,z1=points.max(0)+5.25
        yield (x0,x1,z0,z1),OFFSETS[run['id']],18.,run['id']

def grade(H):
    # Glaciated shoulders and talus apron. Preserve long-distance folds,
    # reduce the one-pixel hydraulic breaklines on walkable ground.
    x,z=centered((slice(0,N),slice(0,N)))
    south=smooth(41.,174.,z)*(1.-smooth(340.,572.,np.abs(x)))
    scale=1.-.328*south
    H*=np.where(H>0.,scale,1.)
    maximum=nd.maximum_filter(H,27)
    low=nd.gaussian_filter(H,4.4)
    plateau=nd.gaussian_filter(H,1.24)
    cover=smooth(4.,48.,maximum)
    near=nd.gaussian_filter(H,.784)
    bed=blend(near,plateau,cover)
    # Erode isolated cliffs further, but retain some visible rock faces.
    hard=smooth(.93,3.34,np.hypot(*np.gradient(plateau)))
    worn=nd.gaussian_filter(hard,2.1)
    bed=blend(bed,low,worn*.95)
    target=nd.gaussian_filter(bed,7.)
    rough=nd.gaussian_filter(smooth(1.22,5.12,np.hypot(*np.gradient(bed))),3.6)
    bed=blend(bed,target,rough*.897)
    H[:]=bed+np.clip(H-near,-.583,.583)*(.169+.269*cover)
    # Preserve open valley floor between the ridges of the central pass.
    fold=bell(x,z,-10.,180.,47.,74.)
    H[:]=np.where(H>1.,1.+(H-1.)*(1.-fold*.556),H)

def eroded_valley(x,z,base,H,rock):
    shift=np.abs(x-38.)*.168
    u=2286.-z*1.39+np.sin(x*.022)*9.-shift*.148
    v=579.+x*1.21+.173*z
    cliff=sample(rock[1],u,v)
    cold=sample(rock[1],u*.884,v+.079*x+193.)
    bed=sample(rock[1],2238.-shift*.266+np.zeros_like(z),v)
    baseline=nd.gaussian_filter(bed,43.)
    g=(cliff-baseline)*.065
    mountains=np.maximum(.0,(cliff-1806.-(v-700.)*.971)*.057)
    foothills=(sample(rock[0],1003.+x*1.774+z*.309,1073.-z*1.83+x*.281)-3375)*.063
    m=nd.gaussian_filter(H,7.)
    age=smooth(14.,141.,z)
    wetness=nd.distance_transform_edt(base>.045)
    wetness=nd.gaussian_filter(wetness,12.)
    mass=nd.uniform_filter(smooth(.0,17.,m),128)
    weight=.384+.616*mass
    hills=.144*np.maximum(0,foothills)*smooth(63.,120.,z)
    top=blend(.616*m+.26*H+.174*foothills, .681*mountains+.249*g+.182*m+.078*foothills,smooth(137.,298.,z+shift*.466))
    q=top+hills
    plain=smooth(-1.,66.,wetness)
    out=(np.maximum(0.,q)*(.312+plain*.688)+m*.266*(1.-plain))*smooth(-.7,22.,wetness)
    banks=blend(plain, smooth(1.5,32.,m),.317)
    body=out*.751*weight+.061*m
    plain_base=nd.gaussian_filter(body,13.1)
    apron=body*.53+plain_base*.063+.142*m+np.minimum(m,.47*wetness)*.164
    talus=smooth(.47,1.72,np.hypot(*np.gradient(plain_base)))
    guard=nd.gaussian_filter(talus,2.91)
    body=blend(body,apron,guard*.681)
    arm=blend(smooth(-.4,6.,m),banks,.723)
    low=nd.gaussian_filter(H,4.1)
    coast=np.minimum(33.,np.maximum(.25,low*.784+.199*H))
    shape=blend(coast,body,arm)
    fall=nd.gaussian_filter(shape,3.9)
    shape=blend(shape,fall,1.-.855*smooth(21.,77.,m))
    narrow=nd.gaussian_filter(cliff,7.)-cliff
    shape-=.031*narrow*smooth(10.,65.,shape)
    cap=(cold-nd.gaussian_filter(cold,16.))
    fold=sample(rock[0],1114.+x*2.096+z*.556,873.-z*2.69+x*.216)
    detail=(fold-nd.gaussian_filter(fold,11.))
    shape+=(.018*cap+.029*detail)*smooth(1.81,26.,shape)
    shape+=smooth(4.,22.,shape)*(2.016*bell(x,z,-73.,165.,61.,41.)+3.4*bell(x,z,83.,164.,54.,36.))
    shape*=1.064
    shape=nd.gaussian_filter(shape,.512)
    valley=blend(H,shape,age*.973)
    valley=blend(H,valley,smooth(.17,8.,base))
    return valley

def local_study(H,C,B):
    # Across the divide the west-facing ridges of a glacial cirque come
    # into view. Relocate these swatches, then set local altitude, shape
    # a talus apron and a through-valley. The erosion patterns survive.
    highpass=np.s_[Z0:Z0+900,HALF-585:HALF+585]
    mass=H[highpass].copy()
    grade(H)
    x,z=centered(highpass)
    folds=np.frombuffer(unpack('folds.dat'),'<i2').reshape(2,1650,3000).cumsum(axis=2,dtype='i4').astype('f4')
    glen=eroded_valley(x,z,mass,H[highpass],folds)
    carved=smooth(42.,92.,z)*(1.-smooth(702.,890.,z))*(1.-smooth(398.,570.,np.abs(x)))
    # Retain the original coast, summit and shallow wetlands. Above the
    # tree line outside the glen, remove the steepest ridge anomalies.
    high=nd.gaussian_filter(H,9.4)
    skirt=nd.gaussian_filter(np.minimum(H,73.),13.63)
    highpass_filter=smooth(4.,34.,high)
    softened=blend(H,high*.619+H*.201+skirt*.18,highpass_filter*.933)
    softened*=1.-.147*smooth(38.,153.,softened)
    H[:]=blend(H,softened,smooth(.22,3.84,H))
    H[highpass]=blend(H[highpass],glen,carved)
    original,cols,regions=source()
    for extent,shift,feather,name in patches():
        dx,dz=shift
        a,b,c,d=extent
        region=bounds((a+b)*.5+dx,(c+d)*.5+dz,(b-a)*.5+feather+3,(d-c)*.5+feather+3)
        X,Z=centered(region)
        U,V=X-dx,Z-dz
        cover=contour(U,V,0.,extent,feather)
        H[region]=blend(H[region],old(original,U,V),cover)
        B[region]=np.where(cover>.53,old(regions,U,V),B[region])
        for i in range(4):
            slot=C[region][:,:,i]
            slot[:]=np.clip(blend(slot.astype('f4'),old(cols[:,:,i],U,V),cover),0.,255.)
    # A quiet shelf in a fold of each slope for the eggs. Outside the
    # nest itself the same rock faces continue straight past the shelf.
    def pad(x,z,r,edge,ground):
        box=bounds(x,z,edge+2.)
        X,Z=centered(box)
        d=np.hypot(X-x,Z-z)
        H[box]=blend(H[box],ground,1.-smooth(r,edge,d))
    for row in crown_points():
        x,z=row['x'],row['z']
        y=float(H[z+Z0,x+HALF])
        size=min(22.,max(np.hypot(u,v) for u,v,r in row['roots'])*row['scale']+1.5)
        pad(x,z,size*1.04,size+45.,max(1.586,y))
    for i,kind,x,z,_,_ in survey_points():
        if i==0:continue
        h=float(H[round(z+Z0),round(x+HALF)])
        y=max(.572,h)
        # Only the littoral colonies come down to the tide. Last Sand
        # and Siltwater occupy mountain faces well above the shore.
        if kind in ('nautil','glint') and y<8.:y=min(y,1.04)
        pad(x,z,3.23,16.63,y)
    for kind,site in json.loads((ROOT/'assets/catalog/wilds.json').read_text())['sites'].items():
        if kind=='tide':continue
        x,z=int(site['x']*8),int(site['z']*8)
        h=float(H[round(z+Z0),round(x+HALF)])
        pad(x,z,3.27,13.73,max(.741,h))
    h=float(H[-769+Z0,HALF])
    pad(0,-769,6.,14.,h)
    # A species-specific canopy density map includes bare ground above
    # the tree line. Leave exposed strips of wet peat in the Longwater.
    slopes=np.hypot(*np.gradient(H))
    x,z=centered((slice(0,N),slice(0,N)))
    hue=.81+.172*np.cos(x*.204-z*.118)*np.sin(z*.394+x*.127)
    grass=C[:,:,3].astype('f4')*hue
    grass*=1.-.96*smooth(.333,1.087,slopes)
    grass*=1.-.91*smooth(76.,142.,H)
    C[:,:,3]=np.clip(grass,0,255)
    return H,C,B

def finish_micro(H):
    # Fine terrain is packed by 64 m tile with the same atlas in GDScript
    # and the renderer. Halfway pixels on a patch perimeter are interpolated
    # from metre samples exactly so the adjoining coarse grid has no crack.
    src=source()[0]
    micro=[]
    index=np.zeros((S,S),dtype='u1')
    areas=list(patches())
    for j in range(S):
        for i in range(S):
            x0=i*G-HALF
            z0=j*G-Z0
            local=[]
            for (a,b,c,d),(dx,dz),feather,name in areas:
                if not (a+dx<x0+G+3 and b+dx>x0-3 and c+dz<z0+G+3 and d+dz>z0-3):continue
                local.append(((a,b,c,d),(dx,dz)))
            if not local:continue
            U=np.arange(2*G+1,dtype='f4')[None,:]*.5
            V=U.T
            X,Z=x0+U,z0+V
            patch=sample(H,X+HALF,Z+Z0)
            for ext,(dx,dz) in local:
                alpha=contour(X-dx,Z-dz,0.,ext,2.75)
                measured=old(src,X-dx,Z-dz)
                coarse=sample(measured[::2,::2],U,V)
                # Last-stage grading and micro-erosion are independent.
                # Restore only the sub-metre relief, keeping metre nodes
                # identical after nest and landmark pad construction.
                patch+=alpha*(measured-coarse)
            assert np.max(np.abs(patch[::2,::2]-H[j*G:j*G+G+1,i*G:i*G+G+1]))<.03
            index[j,i]=len(micro)+1
            micro.append(patch.astype('<f4'))
    assert len(micro)<=64
    # Use an 8x8 atlas to preserve support for older Mac GPU generations.
    atlas=np.zeros((G*2*8+8,G*2*8+8),dtype='<f4')
    for i,piece in enumerate(micro):
        tx=(i%8)*(2*G+1)
        tz=(i//8)*(2*G+1)
        atlas[tz:tz+2*G+1,tx:tx+2*G+1]=piece
    print('Microtiles',len(micro))
    pack('micro.dat',index.tobytes()+atlas.tobytes(),8)
    return index

def encode(H,C,B):
    # Heights are IEEE-754 metre samples. Override the half-metre microcell
    # only where an inlet, carved channel or home terrace needs it.
    pack('relief.dat',H.astype('<f4').tobytes(),5)
    pack('field.dat',C.astype('u1').tobytes()+B.astype('u1').tobytes(),6)
    index=finish_micro(H)
    limits=[]
    for j in range(S):
        for i in range(S):
            cell=H[j*G:j*G+G+1,i*G:i*G+G+1]
            limits.append([float(cell.min())-1.,float(cell.max())+1.])
    (OUT/'horizon.dat').write_bytes(np.asarray(limits,dtype='<f4').tobytes())
    atlas=(OUT/'locales.json')
    atlas.write_text(json.dumps({'shifts':OFFSETS,'tide':BAY,'nurseries':BURROWS,'trees':list(crown_points())},indent=1)+'\n')
    print('Elevation',H.min(),H.max(),'active land tiles',sum(m[1]>.8 for m in limits))
    print('Sites',[(i,kind,float(H[round(z+Z0),round(x+HALF)]).real) for i,kind,x,z,_,_ in survey_points()][:8])
    print('Groves',[(row['name'],round(float(H[row['z']+Z0,row['x']+HALF]),2)) for row in crown_points()])

def load():
    raw=unpack('field.dat')
    return (np.frombuffer(unpack('relief.dat'),'<f4').reshape((N,N)),
            np.frombuffer(raw,'u1',N*N*4).reshape((N,N,4)),
            np.frombuffer(raw,'u1',N*N,offset=N*N*4).reshape((N,N)))


def coast(H,obstacles,keep_homes=False):
    x,z=centered((slice(0,N),slice(0,N)))
    swimmable=(H<-.813)&(x*x+(z+192.)**2<1516.**2)
    for row in obstacles:
        if row['top']<-.7:continue
        x0,z0=row['x'],row['z']
        if H[round(z0)+Z0,round(x0)+HALF]>2. and row['r']<1.:continue
        r=row['r']+.373
        box=bounds(x0,z0,r+1)
        X,Z=centered(box)
        swimmable[box]&=(X-x0)**2+(Z-z0)**2>r*r
    c=nd.distance_transform_edt(swimmable)
    c=np.clip(np.floor((c-.637)*20.),.0,255.).astype('u1')
    if keep_homes and (OUT/'ocean.dat').is_file():
        previous=(OUT/'ocean.dat').read_bytes()
        token,width,count=struct.unpack('<4sII',previous[:12])
        if token==b'SEA1' and width==N and len(previous)==12+count*12+N*N:
            x,z,r=np.frombuffer(previous,'<f4',count*3,12).reshape(-1,3).T
            available=c[z.astype(int)+Z0,x.astype(int)+HALF]*.05
            if np.all(available+.001>=r):
                (OUT/'ocean.dat').write_bytes(previous[:12+count*12]+c.tobytes())
                print('Existing shoals retained',count,flush=True)
                return
    homes=[]
    occupied=set()
    rng=np.random.default_rng(14973)
    px,pz=np.where((c.T>57)&(c.T<138))
    dry=np.column_stack((px-HALF,pz-Z0))
    kd=cKDTree(dry)
    # Keep homes sufficiently far apart to let a shoal retreat.
    good=rng.random(len(dry))*.317-.269*np.abs(c[pz,px]*.05-4.99)-np.abs(H[pz,px]+1.77)*.31
    def reserve(k):
        x,z=dry[k]
        homes.append((x,z,c[z+Z0,x+HALF]*.05))
        good[kd.query_ball_point(dry[k],22.)]=-9999.
    for P in [(-8,-13),(-58+BAY[0],22+BAY[1]),(120,-392),(-352,-504),(288,408),(480,488),
              (-640,232),(-200,-256),(-104,832),(-24,-76),(-54,45),(-87,146)]:
        _,ids=kd.query(P,75)
        dist=np.linalg.norm(dry[ids]-P,axis=1)
        score=good[ids]-dist*(1.573 if len(homes)<2 else .571)
        if np.max(score)>-55.:reserve(ids[np.argmax(score)])
    # Spread life around every bay, reserving a handful of offshore sites.
    for i in range(970-len(homes)):
        k=good.argmax()
        if good[k]<-3.22:break
        reserve(k)
    out=struct.pack('<4sII',b'SEA1',N,len(homes))+np.asarray(homes,dtype='<f4').tobytes()+c.tobytes()
    (OUT/'ocean.dat').write_bytes(out)
    print('Shoals',len(homes),homes[:2],flush=True)

def root_survey(H,forest,solids):
    """Replant on the final half-metre relief, including the river margin.

    Run after scattering so a shoreline correction cannot shift all later
    clumps or the navigation obstacles around them. Rock pools stay open
    for fish. The north shore of Longwater carries a three-tree group.
    """
    crowns=[o for o in forest if o['kind'] not in ('arch','crags','spire')]
    patch=unpack('micro.dat')
    cell=np.frombuffer(patch,'u1',2500).reshape(50,50)
    micro=np.frombuffer(patch,'<f4',offset=2500).reshape(1032,1032)
    def grade(x,z):
        u,v=np.asarray(x)+HALF,np.asarray(z)+Z0
        a,b=(u//64).astype(int),(v//64).astype(int)
        tile=cell[b,a].astype(int)-1
        out=sample(H,u,v)
        return np.where(tile>=0,sample(micro,(tile%8)*129+u%64*2,(tile//8)*129+v%64*2),out)
    pts=np.array([(o['x'],o['z']) for o in forest])
    occupied=cKDTree(pts)
    obstacles={(o['x'],o['z']):o for o in solids}
    fixed={(14.1,31.2):(9.6,35.4),(17.4,27.8):(20.7,36.9)}
    # For any future automatic placement on a wet margin, choose the
    # nearest dry root bed with a clear trunk and a complete dry collar.
    a=np.arange(72)*np.pi/36.
    r=np.arange(.5,8.01,.25)
    spiral=np.column_stack([v.ravel() for v in (np.outer(r,np.cos(a)),np.outer(r,np.sin(a)))])
    edges=np.column_stack((np.cos(a[::9]),np.sin(a[::9])))
    positions=np.array([(o['x'],o['z']) for o in crowns])
    moved=[]
    for i in np.flatnonzero(grade(*positions.T)<.0):
        tree=crowns[i]
        p=positions[i]
        old=tree['x'],tree['z']
        key=tuple(round(coord,4) for coord in old)
        candidates=np.array([fixed[key]]) if key in fixed else p+spiral
        size=tree['radius']
        feet=candidates[:,None,:]+(.08+size)*edges
        floor=grade(*candidates.T)
        dry=grade(feet[:,:,0],feet[:,:,1]).min(axis=1)
        room=occupied.query(candidates,k=2)[0][:,1]
        for taken in moved:room=np.minimum(room,np.linalg.norm(candidates-taken,axis=1))
        valid=(dry>.08)&(floor>.26)&(room>1.44+size)
        if not valid.any():raise ValueError('No dry root bed at '+str(old))
        chosen=np.flatnonzero(valid)[0]
        x,z=candidates[chosen]
        moved.append(candidates[chosen])
        y=floor[chosen]-.067*tree['scale']
        if old in obstacles:
            solid=obstacles[old]
            solid.update(x=x,z=z,top=solid['top']+y-tree['y'])
        tree.update(x=x,z=z,y=y)
        print('Relocated',tree['kind'],old,'to',x,z,'ground',floor[chosen])

def replant(H):
    # Work on the existing distribution, even if the vegetation generator
    # has changed. Keep row order and f32 values for every unmoved tree.
    index=json.loads((OUT/'canopy.json').read_text())
    data=np.frombuffer(unpack('canopy.dat'),dtype='<f4')
    limit=8*index['trees']
    forest=[dict(kind=index['kinds'][int(kind)],x=x,y=y,z=z,scale=s,angle=a,radius=r,height=h)
            for kind,x,y,z,s,a,r,h in data[:limit].astype(float).reshape(-1,8)]
    solids=[dict(x=x,z=z,r=r,top=t) for x,z,r,t in data[limit:].astype(float).reshape(-1,4)]
    root_survey(H,forest,solids)
    write_forest(forest,solids)
    return solids

def placement_survey(H):
    # Keep the original scatter order. Changing a candidate near either
    # raised nest consumes a different random draw and moves every later
    # trunk. Only the scatter mask uses the surveyed heights. Install all
    # props and collision shapes on the actual rock face.
    land=H.copy()
    for i,kind,x,z,_,_ in survey_points():
        if kind not in ('nautil','glint'):continue
        h=H[round(z+Z0),round(x+HALF)]
        if h<8.:continue
        box=bounds(x,z,19.)
        dx,dz=centered(box)
        land[box]+=(1.04-h)*(1.-smooth(3.23,16.63,np.hypot(dx-x,dz-z)))
    return land

def colonies(H,C,B):
    rng=np.random.default_rng(SEED+76265)
    book=json.loads((ROOT/'assets/catalog/wilds.json').read_text())
    index=json.loads((ROOT/'assets/catalog/island.json').read_text())
    kinds=list(book['regions'])
    radii={a['kind']:a['radius']/a['scale'] for a in index['trees']}
    stand=json.loads((ROOT/'assets/catalog/stand.json').read_text())
    stems={k:d['roots'][0][2] for k,d in stand.items()}
    radii.update(stems)
    stature={k:d['height'] for k,d in stand.items()}
    stature.update({'starTree':19.,'crags':1.3,'arch':4.7,'spire':8.3,'mooncap':4.2,'ribbon':6.6})
    forest=[]
    solids=[]
    blocked=np.zeros((N,N),dtype=bool)
    # Stem separation should depend on crown size. Tiny saplings form
    # tight colonies among leaning adults on the margins of old forests.
    def avoid(x,z,r):
        X,Z=round(x+HALF),round(z+Z0)
        n=int(np.ceil(r))
        if r<2.35:
            blocked[Z-n:Z+n+1,X-n:X+n+1]=True
        else:
            view=bounds(x,z,r+2.)
            a,b=centered(view)
            blocked[view]|=(x-a)**2+(z-b)**2<r*r
    def install(k,x,z,s,angle,force=False,tall=None):
        i,j=int(round(x))+HALF,int(round(z))+Z0
        if not 2<=i<N-2 or not 2<=j<N-2 or (blocked[j,i] and not force):return
        y=float(H[j,i])
        if not force and (y<(.067 if k not in ('crags','spire') else -.75) or y>154.):return
        ix,iz=int(x+HALF),int(z+Z0)
        u,v=x+HALF-ix,z+Z0-iz
        y=float((H[iz,ix]*(1-u)+H[iz,ix+1]*u)*(1-v)+(H[iz+1,ix]*(1-u)+H[iz+1,ix+1]*u)*v)
        trunk=float(radii.get(k,.68)*s)
        radius=trunk
        top=y+stature.get(k,7.)*s
        if k=='crags':
            y-=.132*s
            top=y+1.37*s
        elif k in stand:y-=.067*s
        else:y-=.078*s
        if tall:
            radius=tall['radius']
            top=y+tall['height']
            for u,v,r in tall['roots']:
                # Clockwise y-axis rotation, same convention as Godot Basis.
                X=x+s*(np.cos(angle)*u+np.sin(angle)*v)
                Z=z+s*(-np.sin(angle)*u+np.cos(angle)*v)
                solids.append(dict(x=X,z=Z,r=s*r,top=top if abs(u)+abs(v)<.0001 else y+14.*s))
        elif trunk>.2 and k!='arch':
            solids.append(dict(x=x,z=z,r=trunk,top=top))
        forest.append(dict(kind=k,x=x,y=y,z=z,scale=s,angle=angle,radius=radius,height=top-y))
        avoid(x,z,1.58*radius if not tall else radius*3.31)
    for t in crown_points():
        install(t['kind'],t['x'],t['z'],t['scale'],t['angle'],True,t)
    install('starTree',0.,-769.44,2.65,0.,True)
    for i,k,x,z,_,_ in survey_points():avoid(x,z,5.75)
    for entry in book['sites'].values():avoid(entry['x']*8,entry['z']*8,6.75)
    for a in book['course']:avoid(a['x']+BAY[0],a['z']+BAY[1],4.2)
    # Bright clearings through the active birthing grounds and stream banks.
    for r in json.loads((ROOT/'art/streams/catchments.json').read_text()):
        dx,dz=OFFSETS[r['id']]
        for x,z,width,*_ in r['course']:avoid(dx+x,dz+z,width+1.63)
    for a in index['actors'][:16]:avoid(a['x'],a['z'],3.36)
    avoid(-8.,-13.,8.2)
    avoid(-58.+BAY[0],22.+BAY[1],7.2)
    avoid(0,0,9.)
    avoid(-4.,4.,5.3)
    for a in range(4,126,2):
        avoid(-15.+.176*a,a-11,7.+a*.28)
    for b in [(-9.12,-4.86),(-15.45,.84),(-14.63,6.68),(-22.7,3.8),(-13.9,18.63),(-7.1,14.16)]:
        if b[1]>0:install('crags',*b,float(rng.uniform(.39,.86)),float(rng.uniform(0,6.28)),True)
    for row in [('windthorn',-38.8,29.4,1.18),('sough',-41.8,42.2,.937),('rimepine',14.1,31.2,1.11),
                ('rimepine',17.4,27.8,.914),('sough',15.8,34.2,.748),('reedfan',-32.9,15.1,.83),
                ('honey',119.4,-244.3,1.17),('mooncap',-202.,-319.,1.28)]:
        install(*row,float(rng.uniform(0,6.28)),True)
    weights={
        'meadow':['sough','windthorn','rimepine','sough','honey','rimepine','rosewood','reedfan','ribbon'],
        'glade':['sough','rimepine','mooncap','rosewood','mooncap','pearl','bottle','sough','reedfan'],
        'coast':['reedfan','reedfan','windthorn','fan','fan','sough','pearl'],
        'ridge':['rimepine','rimepine','amber','windthorn','rimepine','amber','bottle','ribbon'],
        'summit':['rimepine','rimepine','rimepine','rimepine','windthorn','windthorn','amber'],
        'fen':['reedfan','windthorn','fan','sough','ribbon','reedfan','honey'],
        'basalt':['windthorn','amber','windthorn','rimepine','rimepine','rosewood']}
    land=placement_survey(H)
    slopes=np.hypot(*np.gradient(land))
    forest_field=.617*noise(rng,44.)+.327*noise(rng,16.)+.284*noise(rng,5.)
    # Broken groves interspersed with wide pasture and rockfall.
    for stones,count in [(False,345000),(True,143000)]:
        ix,iz=rng.integers(25,N-25,size=(2,count))
        y=land[iz,ix]
        talus=slopes[iz,ix]
        cover=forest_field[iz,ix]
        if not stones:
            good=(y>.176)&(y<123.)&(talus<.648)&(cover>np.take([.051,-.541,.136,.039,.281,.284,-.071],B[iz,ix]))
        else:good=(y>-.163)&(y<177.)&(rng.random(count)<.331+.461*talus)
        candidates=np.flatnonzero(good)
        offsets=rng.uniform(-.43,.43,size=(2,count))
        angles=rng.uniform(0.,6.283,count)
        sizes=np.clip(rng.lognormal(-.115,.381 if not stones else .611,count),.352,2.19 if not stones else 3.63)
        for i in candidates:
            x,z=ix[i]-HALF+offsets[0,i],iz[i]-Z0+offsets[1,i]
            if blocked[iz[i],ix[i]] or (x*x+(z+192.)**2)>1503.**2:continue
            kind=kinds[B[iz[i],ix[i]]]
            if stones:
                prop='spire' if rng.random()<(.124 if kind in ('ridge','basalt') else .041) else 'crags'
                size=sizes[i]*(1.223 if y[i]>17 else .838)
            else:
                available=weights[kind]
                prop=available[rng.integers(len(available))]
                size=sizes[i]*np.clip((1.017+cover[i]*.172)*(1.-.481*smooth(68.,142.,y[i])),.461,1.486)
                if size<.598 and rng.random()<.516:continue
            install(prop,x,z,size,angles[i])
        print('All stems with' if stones else 'Trees without','scree',len(forest),flush=True)
    for prop in index['trees']:
        if prop['kind']=='arch':
            install('arch',prop['x']*8,prop['z']*8,prop['scale']*1.75,prop['angle'])
    root_survey(H,forest,solids)
    write_forest(forest,solids)
    return solids

def write_forest(forest,solids):
    # Raw f32s can be mapped directly by PackedFloat32Array in Godot.
    models=sorted(set(x['kind'] for x in forest))
    data=[[models.index(o['kind'])]+[o[k] for k in ('x','y','z','scale','angle','radius','height')] for o in forest]
    arr=np.asarray(data,dtype='<f4')
    solid=np.array([[o[k] for k in ('x','z','r','top')] for o in solids],dtype='<f4')
    (OUT/'canopy.json').write_text(json.dumps(dict(kinds=models,trees=len(arr),obstacles=len(solid)),indent=1)+'\n')
    pack('canopy.dat',arr.tobytes()+solid.tobytes(),6)


def run():
    parser=argparse.ArgumentParser()
    parser.add_argument('--inputs',type=Path,help='Import replacement USGS digital elevation tiles')
    parser.add_argument('--cache',type=Path,help='Optional file for caching ungraded terrain during composition')
    parser.add_argument('--distribution',action='store_true',help='Only resample vegetation and the sea')
    parser.add_argument('--roots',action='store_true',help='Check and repair submerged roots without scattering a new forest')
    opts=parser.parse_args()
    if opts.roots:
        H,_,_=load()
        coast(H,replant(H),keep_homes=True)
        return
    if opts.inputs:register(opts.inputs)
    if opts.distribution:
        H,C,B=load()
    else:
        if opts.cache and opts.cache.exists():
            data=np.load(opts.cache)
            H,C,B=data['v'],data['c'],data['b']
        else:
            H,C,B=compose()
            if opts.cache:np.savez(opts.cache,v=H,c=C,b=B)
        local_study(H,C,B)
        encode(H,C,B)
    rocks=colonies(H,C,B)
    coast(H,rocks)
    print('Survey complete',flush=True)

if __name__=='__main__':run()
