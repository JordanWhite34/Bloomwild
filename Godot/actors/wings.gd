extends RefCounted

# The skin, the folded pose and the graft picker share one planform.
# Keep the vertex order independent of the profile and feather choices.
const Patagium=preload("res://actors/patagium.gd")
const PROFILES={"broad":"Broad","taper":"Tapered","swept":"Swept"}
const TIPS={"round":"Rounded","split":"Split","finger":"Splayed"}
const LIMITS={
    "webFingers":Patagium.CONTROLS.webFingers,
    "webNotch":Patagium.CONTROLS.webNotch,
    "webTension":Patagium.CONTROLS.webTension,
    "webClaw":Patagium.CONTROLS.webClaw,
    "wingChord":["Wing width",.639,1.432,1.],
    "wingSweep":["Sweep",-.187,.423,.0],
    "primaries":["Feather length",.655,1.394,1.]
}
const ORGAN="wing_remiges"
const PREVIOUS="wing_feathers"
# Old high-detail mesh stored left then right in contiguous halves.
const FIRST_WING=23*(11+5+55*3)
static func reindex(site:Dictionary,section:Dictionary)->Dictionary:
    if site.key!=PREVIOUS:return site
    var half:int=section.count>>1
    if half<FIRST_WING:return {}
    var copy=site.duplicate(true)
    for i in 3:
        var old=int(site.ids[i])
        if old<0 or old>=FIRST_WING*2:return {}
        copy.ids[i]=old if old<FIRST_WING else half+(old-FIRST_WING)
    copy.key=ORGAN
    return copy
const LAYER=-6.
var profile:String
var tips:String
var span:float
var width:float
var sweep:float
var primaries:float
var scale:float

static func register(book:Dictionary):
    book.parts.wings.title="Flight wings"
    for key in LIMITS:book.limits[key]=LIMITS[key].slice(0,3)
    book.structuralGroups.Crest.append_array(LIMITS.keys())
    for g in [book.base]+book.plans.map(func(p):return p.model)+book.bestiary.values().map(func(a):return a.look):
        g.flightSurface="feather"
        g.wingProfile="broad"
        g.wingTips="split"
        for key in LIMITS:g[key]=LIMITS[key][3]
    book.bestiary.zephyr.look.wingProfile="taper"
    book.bestiary.solstice.look.wingTips="round"
    book.bestiary.redwind.look.wingTips="finger"
    book.bestiary.redwind.look.wingSweep=.147

func _init(g:Dictionary):
    profile=g.wingProfile
    tips=g.wingTips
    scale=sqrt(g.backSize)
    span=(2.745 if profile=="broad" else 3.063 if profile=="swept" else 2.927)*pow(g.backSize,.691)
    width=(1.927 if profile=="broad" else 1.573 if profile=="swept" else 1.794)*g.wingChord*scale
    sweep=tan(g.wingSweep)+(.281 if profile=="swept" else .014)
    primaries=g.primaries

# s follows the leading edge from shoulder through elbow and wrist. The
# hand carries the long primaries, the ulna the rounder secondaries.
func leading(s:float)->Vector3:
    var x=span*.619*s
    var z=(.131*sin(PI*s)-.132*sin(TAU*s)-.149*s*s)*scale
    return Vector3(x,scale*(.328*sin(2.03*s)+.036*s),z-x*sweep)

func tip(s:float)->Vector3:
    var hand=smoothstep(.417,.984,s)
    var outer=smoothstep(.781,1.,s)
    var x=span*(.041+.959*s+.364*(primaries-1.)*hand)
    var chord=.671+.444*sin(PI*s)
    if profile=="broad":chord+=.174*hand-.313*outer*outer
    elif profile=="taper":chord+=.069*hand-.411*outer
    else:chord-=.136*hand+.206*outer
    chord+=(primaries-1.)*hand*.247
    if tips=="round":chord+=.105*outer
    if tips=="finger":x+=.061*span*outer
    var arch=.312*s-.162+.072*hand
    return Vector3(x,arch*scale,-chord*width-sweep*x)

func point(a:Vector3,b:Vector3,v:float)->Vector3:
    var p=a.lerp(b,v)
    p.y+=.144*scale*sin(PI*v)
    return p

static func quad(rows,a:int,b:int,c:int,d:int,flip:bool):
    var q=b if not flip else c
    var r=c if not flip else b
    rows.indices.append(a);rows.indices.append(q);rows.indices.append(r)
    rows.indices.append(r);rows.indices.append(q);rows.indices.append(d)

# Each row is skinned along the same chord. When the wrist closes, the
# primaries trail the shoulder without opening gaps between individual vanes.
func feathers(rows):
    var lod=rows.lod
    var coat:Vector3=rows.coat
    var ink:Vector3=rows.accent
    var pale:Vector3=rows.belly
    # Flight vanes are denser and more pigmented than the body plumage.
    # Keep the palette linked to all three of the player's pigments.
    var shadow=coat.lerp(ink,.281).lerp(Vector3(.094,.093,.105),.653)
    var shaft=ink.lerp(pale,.318)
    var mantle=coat.lerp(shadow,.133)
    var lining=pale.lerp(coat,.117)
    var umber=coat.lerp(shadow,.699)
    var n=[23,17,12][lod]
    var sides=[11,8,5][lod]
    var layers=[3,2,1][lod]
    var steps=[[0.,.184,.337,.49,.635,.741,.816,.891,.95,.982,1.],
        [0.,.249,.513,.742,.863,.964,1.],[0.,.61,.892,1.]][lod]
    var ribs=[5,3,3][lod]
    var fill=[0.,.291,.531,.772,1.] if lod!=2 else [0.,.469,1.]
    for j in 2:
        var root:Vector3=rows.r.wings[j]
        var side=-1. if not j else 1.
        var reflect=Vector3(side,1.,1.)
        var start=rows.verts.size()
        for i in n:
            var u=-.087+i*.067 if i<2 else (i-2)/float(n-3)
            var a=leading(u)
            var tangent=(leading(u+.003)-leading(u-.003)).normalized()
            var normal=tangent.cross(Vector3.UP).normalized()
            var radius=scale*lerpf(.161,.039,u)*(1.-.93*smoothstep(.916,1.,u))
            if i==0:radius=.003
            elif i==1:radius*=.779
            for k in sides:
                var angle=TAU*k/sides
                var face=normal.rotated(tangent,-angle)
                var volume=.931+.132*cos(2.*angle)+.216*exp(-99.*(u-.32)*(u-.32))
                var pigment=coat.lerp(shadow,.341*u+.288*(1.-maxf(.0,face.y)))
                rows.put(root+(a+volume*radius*face)*reflect,face*reflect,pigment,Vector3(26+j,38+j,0.),LAYER,u,sin(angle),5.+.41*cos(angle))
        rows.row_indices(start,sides,n,j==1)
        for layer in layers:
            var previous=-1
            for i in n:
                var u=i/float(n-1)
                var a=leading(u)
                var b=tip(u)
                var hand=smoothstep(.553,.844,u)
                var flex=sin(2.371*i+1.616*layer)
                var length_noise=cos(2.711*i+.739*layer)+.538*sin(1.191*i+2.41*layer)
                var cut=.039 if tips=="round" else .339 if tips=="finger" else .159
                var spread=.273+.108*hand+.323*cut*hand
                # Long primaries separate at the hand. The leading vane
                # narrows into a small thumb. Inner secondaries stay broad.
                var last=smoothstep(.843,1.,u)
                b.x+=span*(.053*hand-.078*last+.008*length_noise)
                b.z+=scale*(.029+.128*cut*hand)*length_noise
                b.y+=scale*((.013+.157*cut*hand)*flex+.037*sin(PI*u))
                var edge=Vector3(a.z-b.z,0.,b.x-a.x).normalized()
                # One cambered underwing runs from the leading edge to the
                # base of the primary slots. Shorter coverts overlap above.
                if layer==0:
                    var first=rows.verts.size()
                    for h in fill.size():
                        var v=fill[h]*(1.-spread)
                        var p=point(a,b,v)
                        # Fill only the proximal chord. Each long feather
                        # retains its own silhouette on the trailing edge.
                        p.y-=.012*scale
                        var bind=Vector3(26+j,38+j,smoothstep(.063,.957,v))
                        var band=umber.lerp(lining,.433*(1.-v))
                        rows.put(root+p*reflect,Vector3.UP,band,bind,LAYER,v,.0,3.+u*.41)
                        if i and h:quad(rows,previous+h-1,previous+h,first+h-1,first+h,j==0)
                    previous=first
                var from=rows.verts.size()
                var length=[1.,.597-.047*hand,.349-.041*hand][layer]
                if layer:length+=.021*length_noise
                var vane_tint=.951+.078*sin(3.512*i+.24*layer)
                var shade=mantle.lerp(shaft,.332+.093*flex)
                var dark=shadow.lerp(ink,.191-.122*hand)
                var row=2.+layer+.41*u
                for v in steps:
                    var z=v*length
                    var p=point(a,b,z)
                    # Rachis curves into the elbow, then sweeps out at the
                    # primary tips. The root of each overlapping covert
                    # follows muscle volume, avoiding a flat tiled surface.
                    p+=edge*((.087-.243*hand+.026*flex)*scale*sin(PI*z))
                    p.y+=scale*(layer*(.057-.024*v)+.042*sin(PI*v)*layer)
                    var bend=.865-.118*hand if not layer else .754+.045*flex
                    var roundness=clampf((v-bend)/(1.-bend),0.,1.)
                    var shape=sqrt(maxf(.001,1.-roundness*roundness))
                    var narrowing=hand*cut*(1.-.193*hand)*smoothstep(.618,.874,v) if layer==0 else .0
                    shape*=1.-narrowing
                    var breadth=span/n*(.669+.353*z+.067*layer)*shape
                    var tint=shade.lerp(dark,smoothstep(.581-.127*hand,.911,v))
                    if layer:
                        var tone=mantle.lerp(ink,.361 if layer==1 else .154)
                        tint=coat.lerp(tone,smoothstep(.17,.692,v))
                        tint=tint.lerp(shadow,.371*smoothstep(.51,.921,v))
                        tint=tint.lerp(pale,(.219+.087*flex)*smoothstep(.878,.982,v))
                    else:
                        var bar=.488-.147*hand+.059*length_noise
                        var belt=v-.723+.139*hand+.031*flex
                        tint=tint.lerp(lining,bar*exp(-174.*belt*belt))
                        tint=tint.lerp(umber,.463*smoothstep(.711,.957,v))
                        tint=tint.lerp(pale,.192*smoothstep(.946,.997,v))
                    var dir=(b-a).normalized()
                    var surface=Vector3.UP-dir*(dir.y+scale*(.452*cos(PI*z))/(a.distance_to(b)+.145))
                    var bind=Vector3(26+j,38+j,smoothstep(.063,.957,z))
                    for k in ribs:
                        var x=2.*k/(ribs-1)-1.
                        var bulge=.016*(1.-x*x)-.022*x
                        var cant=(.172+.129*hand)*smoothstep(.28,.69,v)
                        var pt=p+edge*(x*breadth*(1.-cant*x))
                        pt.y+=bulge*scale*shape
                        var normal=(surface+edge*(.217*x+.057)).normalized()
                        var val=1.017-.067*absf(x)-.066*x
                        # Preserve existing graft indices, packing relative
                        # span and the three molt rows in the same channel.
                        rows.put(root+pt*reflect,normal*reflect,tint*(val*vane_tint),bind,LAYER,v,x,row)
                for k in steps.size()-1:
                    for col in ribs-1:
                        var q=from+k*ribs+col
                        quad(rows,q,q+ribs,q+1,q+ribs+1,j==0)

        # Keep the original vertex IDs within each half. Existing
        # attachments on the right are re-indexed when resolving a site.
        underwing(rows,n,lining,umber,ink,lod,j)

# Lesser and greater underwing coverts overlap like shingles. The elbow
# has a dense, soft fringe. Wrist coverts lie closer to the flight feathers
# so the lower edges close up as the animal draws its wings in.
func underwing(rows,n:int,lining:Vector3,umber:Vector3,ink:Vector3,lod:int,j:int):
    var steps=[PackedFloat32Array([.0,.174,.349,.54,.678,.814,.926,.976,1.]),
        PackedFloat32Array([.0,.272,.518,.744,.918,1.]),PackedFloat32Array([.0,.536,.886,1.])][lod]
    var ribs=5 if lod==0 else 3
    var count:int=[3,2,1][lod]
    var shoulder:Vector3=lining.lerp(umber,.619).lerp(ink,.173)
    var root:Vector3=rows.r.wings[j]
    var reflect:=Vector3(-1. if not j else 1.,1.,1.)
    for layer in count:
        var stagger:float=[.21,-.178,.387][layer]
        for i in n:
            var u:float=clampf((i+stagger)/(n-1.),.0,1.)
            var hand:=smoothstep(.518,.926,u)
            var elbow:=exp(-36.*(u-.34)*(u-.34))
            var a:=leading(u)
            var b:=tip(u)
            var flex:=sin(2.71*i+1.37*layer)
            var vane:=cos(3.61*i+2.09*layer)+.41*sin(7.14*i+1.462*layer)
            var spanwise:=(leading(minf(1.,u+.006))-leading(maxf(.0,u-.006))).normalized()
            var outward:=Vector3(a.z-b.z,0.,b.x-a.x).normalized()
            var chord:=(b-a).normalized()
            var full:=a.distance_to(b)
            var field:float=[.723,.476,.253][layer]+.021*flex+.048*elbow-.074*hand
            var tone:=lining.lerp(shoulder,.369+.136*elbow-.13*flex)
            if layer==0:tone=tone.lerp(umber,.191+.297*hand)
            if layer==2:tone=tone.lerp(shoulder,.292+.141*hand)
            var base:int=rows.verts.size()
            for v:float in steps:
                var u1:=smoothstep(.0,.32,v)
                var z:=v*field
                var p:=point(a,b,z)
                var shoulder_depth:=.152*(1.-.79*u)+.031*elbow
                var thickness:=.023+.039*layer+.009*vane
                var overlap:=lerpf(shoulder_depth,thickness,u1)
                var fullness:=.091*(1.-.327*hand)*sin(PI*v)
                var depth:float=overlap+fullness+.018+.011*v
                var arc:float=(.119-.207*hand+.031*flex)*sin(PI*z)
                p+=(outward*arc-Vector3.UP*depth)*scale
                p+=spanwise*.014*scale*sin(PI*v)*vane
                var width0:=span/n*(.493+.432*z+.141*layer)
                var bend:=.638+.061*flex
                var tip:=maxf(.0,(v-bend)/(1.-bend))
                var shape:=sqrt(maxf(.003,1.-tip*tip))
                var breadth:=width0*shape
                var bar:float=v-.584+.157*u-.037*vane
                var shade:=tone.lerp(umber,.489*exp(-98.*bar*bar)+.553*smoothstep(.746,.916,v))
                shade=shade.lerp(lining,.45*smoothstep(.861,1.,v))
                var bind:=Vector3(26+j,38+j,smoothstep(.063,.957,z))
                var slope:=.452*cos(PI*z)-.233*cos(PI*v)
                var normal:Vector3=Vector3.DOWN+chord*(chord.y+scale*slope/(full+.117))
                for k in ribs:
                    var x=2.*k/(ribs-1)-1.
                    var point0=p+outward*x*breadth*(1.-.163*x*v)
                    point0.y-=scale*(.027*(1.-x*x)+.017*x)*shape
                    var nt:Vector3=(normal+outward*(.286*x-.063)).normalized()
                    var shade0=shade*(.964+.053*vane-.122*absf(x)+.057*x)
                    rows.put(root+point0*reflect,nt*reflect,shade0,bind,LAYER,v,x,3.+.41*u+(1. if layer else .0))
            for k in steps.size()-1:
                for col in ribs-1:
                    var q=base+k*ribs+col
                    quad(rows,q,q+ribs,q+1,q+ribs+1,j==1)

# Older designs stored three vertex numbers on the original Blender
# panel. Find their equivalent on the new high-resolution flight surface.
func old_site(rows,section:Dictionary,site:Dictionary)->Dictionary:
    var old=Wild.mesh_data("fauna","wing_wings")
    var at=Vector3.ZERO
    var j=0
    for i in 3:
        var id=int(site.ids[i])
        if id<0 or id>=old.count:return {}
        j=clampi(roundi(old.joints[id].x)-26,0,1)
        at+=site.mix[i]*old.xyz[id]
    at.x*=span/2.093
    at.y*=scale
    at.z=at.z*width/1.964-absf(at.x)*sweep
    at+=rows.r.wings[j]
    var distance=INF
    var nearest=-1
    for i in section.count:
        var index=i+section.base
        if rows.bones[index*4]!=26+j:continue
        var d=at.distance_squared_to(rows.verts[index])
        if d<distance:
            distance=d
            nearest=i
    if nearest<0:return {}
    return {"key":ORGAN,"ids":[nearest,nearest,nearest],"mix":[1.,0.,0.]}

# Shoulder and fan share a root when outstretched. Folding draws the
# wrist to the flank and lays the hand feathers along the spine.
static func pose(b,j:int,open:float,lift:float,fan:float,sweep:float,twist:float,flap:float):
    if b.r.patagia:
        var wing=b.r.patagia[j]
        wing.animate(b,b.pose[30],open,lift,fan,sweep,twist,flap)
        b.pose[26+j]=b.pose[wing.start]
        b.pose[38+j]=b.pose[wing.start+2]
        return
    var s=1. if j else -1.
    var root=b.r.wings[j]
    var bend=smoothstep(0.,.92,open)
    var follow=smoothstep(.094,1.,open)
    var rot=Vector3(-.115,s*(1.344+flap*.4),s*(flap-.172)).lerp(Vector3(twist,s*sweep,s*lift),bend)
    b.pivot(26+j,30,root,rot,Vector3.ZERO,Vector3(.864,.814,.242).lerp(Vector3(1.064,1,1),bend))
    var offset=Vector3(s*.538*b.g.wingChord,-.281,-.432)*sqrt(b.g.backSize)
    rot=Vector3(.047+flap,s*1.592,s*(flap-.224)).lerp(Vector3(twist-.118,s*sweep,s*fan),follow)
    b.pivot(38+j,30,root,rot,offset*(1.-follow),Vector3(.718,.79,.193).lerp(Vector3(1.064,1,1),follow))

static func glide(b,j:int,time:float,flap:float):
    var beat=time*4.97
    var opening=sin(PI*b.spread)
    var lift=.126+.041*sin(time*2.43)+.076*cos(beat)+.378*opening
    var fan=lift-.093+.058*sin(beat-.28)-.193*opening
    if b.wing_beat>0.:
        lift+=b.wing_beat*.617*sin(b.animation_phase)
        fan+=b.wing_beat*.746*sin(b.animation_phase-.58)
    # Roll the leading edge up to brake. The long primaries lag behind
    # the wrist, leaving room to extend the feet under the open fan.
    lift+=.274*b.braking
    fan+=.157*b.braking
    var twist=.083+.043*sin(beat-.55)-.093*b.air+.234*b.braking
    pose(b,j,b.spread,lift,fan,.012+.031*sin(beat),twist,flap)

# Glider grafts use local +Y along the arm and +Z towards the leading
# edge, so the same mount can be rotated, mirrored or attached to a limb.
const SHOULDER=Vector3(0.,-.037,.017)
const ELBOW=Vector3(-.031,.444,-.129)
const WRIST=Vector3(-.121,1.037,.131)
const RAYS=[Vector3(-.074,2.442,-.226),Vector3(.024,2.266,-.982),Vector3(.118,1.746,-1.443),
    Vector3(.174,1.027,-1.623),Vector3(.085,.381,-1.457),Vector3(.048,.039,-1.138),SHOULDER]

static func web_bind(p:Vector3,id:int)->Vector3:
    return Vector3(id,id+1,smoothstep(.072,.996,-p.z))

static func web_point(q:Vector3,t:float)->Vector3:
    var v=WRIST.lerp(q,t)
    v.x-=.097*sin(PI*t)*minf(1.,absf(q.z)*1.51)
    return v

# Tapered struts follow exactly the same radii and skin weights as the
# fabric of the web. The tips project a little beyond its scalloped rim.
static func strut(rows,t:Transform3D,id:int,points:Array,radius:float,color:Vector3):
    var n=[8,5,3][rows.lod]
    var start=rows.verts.size()
    var rot=t.basis.inverse().transposed()
    for k in points.size():
        var u=k/float(points.size()-1)
        var p=points[k]
        var tangent=(points[mini(k+1,points.size()-1)]-points[maxi(0,k-1)]).normalized()
        var axis=tangent.cross(Vector3.RIGHT).normalized()
        var thickness=radius*(1.-.886*pow(u,1.32))*(1.+.288*exp(-107*(u-.497)*(u-.497)))
        for h in n:
            var normal=axis.rotated(tangent,-TAU*h/n)
            var pt=p+normal*thickness
            var shade=color*(.938+.146*cos(TAU*h/n))
            rows.put(t*pt,(rot*normal).normalized(),shade,web_bind(pt,id),LAYER)
    rows.row_indices(start,n,points.size(),t.basis.determinant()>0.)

static func web(rows,t:Transform3D,id:int,ink:Vector3):
    var n=[10,6,3][rows.lod]
    var steps=[7,4,2][rows.lod]
    var rot=t.basis.inverse().transposed()
    var mirror=t.basis.determinant()<0.
    var pale:Vector3=ink.lerp(rows.belly,.586)
    var dark:Vector3=ink.lerp(rows.dark,.473)
    for i in RAYS.size()-1:
        var anchor=rows.verts.size()
        rows.put(t*WRIST,(rot*Vector3.LEFT).normalized(),dark,web_bind(WRIST,id),LAYER)
        for k in range(1,n+1):
            var v=k/float(n)
            for j in steps+1:
                var u=j/float(steps)
                var hollow=sin(PI*u) if i<RAYS.size()-2 else .0
                var q=RAYS[i].lerp(RAYS[i+1],u)
                var p=web_point(q,v*(1.-.123*hollow*pow(v,4.)))
                p.x+=.092*hollow*sin(PI*v*.871)
                var normal=Vector3(-1.,.073*cos(PI*v),.234*cos(PI*u))
                var color=dark.lerp(pale,.107+.921*hollow*(1.-.412*v))
                if k==n:color=ink*.763
                var index=rows.verts.size()
                rows.put(t*p,(rot*normal).normalized(),color,web_bind(p,id),LAYER)
                if j:
                    if k==1:
                        rows.indices.append(anchor)
                        rows.indices.append(index-1 if mirror else index)
                        rows.indices.append(index if mirror else index-1)
                    else:quad(rows,index-steps-2,index-steps-1,index-1,index,mirror)
    strut(rows,t,id,[SHOULDER,SHOULDER.lerp(ELBOW,.37),ELBOW,ELBOW.lerp(WRIST,.71),WRIST,WRIST+Vector3(0,.046,.061)],.12,dark)
    for i in RAYS.size()-1:
        var points=[]
        for k in n+1:points.append(web_point(RAYS[i],k/float(n)))
        points.append(web_point(RAYS[i],1.026))
        strut(rows,t,id,points,.061 if not i else .032,dark)
    if rows.lod<2:
        strut(rows,t,id,[WRIST,WRIST+Vector3(-.05,.042,.085),WRIST+Vector3(-.073,.014,.187),WRIST+Vector3(-.038,-.062,.213)],.055,pale)

static func web_pose(b,slot:Dictionary,base:Transform3D,time:float):
    var axis=slot.base.basis
    var origin=slot.base.origin
    var id=slot.index
    var beat=time*5.251+slot.part.get("phase",.0)
    var arc=(slot.part.get("bend",1.)-1.)*.271
    var flap=.096*sin(beat)+.268*sin(PI*b.spread)+b.wing_beat*.531*sin(b.animation_phase)
    for j in 2:
        var u=smoothstep(.094,1.,b.spread) if j else smoothstep(.0,.92,b.spread)
        var angle=lerpf(-.966 if j else -1.306,.032+.051*sin(beat-.46*j)-arc*j,u)
        var lift=lerpf(-.247*slot.side,slot.side*(.068+flap-.073*j),u)
        var rot=axis*Basis.from_euler(Vector3(angle,.0,lift))*axis.inverse()
        var scale=lerpf(.409 if j else .827,1.,u)
        rot=rot.scaled(Vector3.ONE*scale)
        var shift=Vector3.ZERO
        if j:shift=(axis.y*.481*slot.size.z-axis.z*.524*slot.size.y)*(1.-u)
        b.pose[id+j]=base*Transform3D(rot,origin+shift-rot*origin)
