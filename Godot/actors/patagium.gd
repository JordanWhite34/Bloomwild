extends RefCounted

# Local axes are outward (+Y), forward (+Z) and dorsal (-X). Do not
# conflate handedness with scale: the mirrored frame has determinant -1.
# High-resolution topology is shared across the three skeletons, so a
# secondary graft retains its triangle while the membrane changes shape.
const ORGAN="wing_patagium"
const JOINTS=8
const SURFACES={"feather":"Feather","noctule":"Bat","drake":"Drake","sail":"Sail"}
const GRAFTS={"plain":"Simple","noctule":"Bat","drake":"Drake","sail":"Sail"}
const CONTROLS={
    "webFingers":["Finger length",.684,1.29,1.],
    "webNotch":["Scallop",.0,.261,.113],
    "webTension":["Tension",.16,1.47,1.],
    "webClaw":["Thumb claw",.047,1.594,1.]
}
const LAYER=-6.
# Pointed, narrow hand and long fifth digit of a noctule. In drakes the
# whole palm flares out. The sail is tensioned by one extended spar and
# finer trailing rays, with a low, nearly uninterrupted trailing margin.
const RADII={
    "noctule":[Vector3(-.062,2.871,-.283),Vector3(.014,2.598,-.933),Vector3(.041,2.087,-1.381),Vector3(.112,1.473,-1.609),Vector3(.074,.854,-1.483)],
    "drake":[Vector3(-.303,2.747,-.517),Vector3(-.118,2.623,-1.327),Vector3(.137,2.286,-1.912),Vector3(.213,1.574,-2.004),Vector3(.107,.708,-1.756)],
    "sail":[Vector3(.038,3.324,-.341),Vector3(.038,2.816,-.571),Vector3(.076,2.107,-.857),Vector3(.099,1.405,-1.011),Vector3(.105,.648,-1.106)]
}
var profile:String
var start:int
var mount:Transform3D
var inverse:Transform3D
var size:Vector3
var reflected:bool
var broad:bool
var sail:bool
var pitch:float
var tension:float
var claw:float
var notch:float
var cuff:float
var root:Vector3
var flank=Vector3(-1.,.0,.0)
var elbow:Vector3
var wrist:Vector3
var rays=PackedVector3Array()
var lengths=PackedFloat32Array()
var upper:float
var fore:float
var fold:float
var tint:Vector3
var edge:Vector3
var dark:Vector3
var bone:Vector3
var first=0
var count=0

static func enabled(g:Dictionary)->bool:
    return g.get("flightSurface","") in RADII

static func equipped(item:Dictionary)->bool:
    return item.type=="membrane" and item.get("membraneType","") in RADII

static func allocate(r):
    var g:Dictionary=r.g
    if g.form.back!="wings" or not enabled(g):return
    for j in 2:
        var dir=1. if j else -1.
        var axes=Basis(Vector3.DOWN,Vector3(dir,.0,.0),Vector3.BACK)
        var span=pow(g.backSize,.697)
        var frame=Transform3D(axes.scaled_local(Vector3(sqrt(g.backSize),span,sqrt(g.backSize))),r.wings[j])
        var id=Wild.BONE_NAMES.size()+r.joint_count
        # Rest the inner edge against the actual flank, even on a sculpted
        # hourglass body or steeply rising spine.
        var at=axes.transposed()*(r.point_on("body",.197,dir*1.019)-r.wings[j])
        var organ=new(frame,id,g,true,at)
        organ.flank=r.binding("body",.197)
        r.patagia.append(organ)
        r.joint_count+=JOINTS

func _init(t:Transform3D,id:int,model:Dictionary,native=false,anchor=Vector3.ZERO):
    start=id
    size=Vector3(t.basis.x.length(),t.basis.y.length(),t.basis.z.length())
    mount=Transform3D(Basis(t.basis.x/size.x,t.basis.y/size.y,t.basis.z/size.z),t.origin)
    inverse=mount.affine_inverse()
    reflected=mount.basis.determinant()<.0
    profile=model.flightSurface if native else model.membraneType
    broad=profile=="drake"
    sail=profile=="sail"
    tension=model.webTension
    claw=model.webClaw
    notch=model.webNotch*(1.213 if broad else .31 if sail else .874)
    var finger=model.webFingers
    var sweep=tan(model.wingSweep) if native else .093*(model.bend-1.)
    var width=model.wingChord if native else 1.
    pitch=.0 if native else (model.bend-1.)*.322
    cuff=pow(size.x,.74)*pow(size.y,.19)*pow(size.z,.07)*(1.122 if broad else .914 if sail else 1.)
    elbow=size*Vector3(-.116,.531,-.201-.192*sweep)
    wrist=size*Vector3(-.273 if broad else -.217,1.164 if sail else 1.121,.356 if broad else .219)
    wrist.z-=size.z*sweep*.61
    upper=elbow.length()
    fore=(wrist-elbow).length()
    root=anchor if native else size*Vector3(.04,.043,-1.161)
    for i in 5:
        var v:Vector3=RADII[profile][i]
        var reach=1.+(finger-1.)*(1.-.17*i)
        var q=v*size
        q.z*=width
        q.z-=size.z*sweep*(v.y-.28)
        q=wrist+(q-wrist)*reach
        rays.append(q)
    rays.append(root)
    for p in rays:lengths.append((p-wrist).length())
    fold=clampf(size.y,.287,1.46)

func put(rows,p:Vector3,n:Vector3,c:Vector3,bind:Vector3,u:float=.0,v:float=.0,channel:float=1.,shine:float=.0):
    rows.put(mount*p,mount.basis*n,c,bind,LAYER,u,v,channel,shine)

func rib(i:int,v:float)->Vector3:
    var q=wrist.lerp(rays[i],v)
    if i==5:return q
    var camber=sin(PI*v)
    var joint=maxf(.0,1.-absf(v-.57)/.57)
    var k=clampf(.056+.074*(1.23-tension),.036,.142)
    q.x-=size.x*(k*camber+.051*joint*(1.-v))
    var direction=rays[i]-wrist
    var arc=Vector3(.0,-direction.z,direction.y).normalized()
    q+=arc*lengths[i]*(.049*camber+.033*joint*(1.-v))
    return q

func blend(i:int,u:float,v:float)->Vector3:
    var bow=sin(PI*u)
    var cut=notch*bow*pow(v,3.7)*(1.-.22*i/4.)
    var t=v*(1.-cut)
    var p=rib(i,t).lerp(rib(i+1,t),u)
    var width=(rays[i]-rays[i+1]).length()
    var slack=(1.696-tension)*.159
    # Uneven longitudinal pleats die into the smooth bones, with the
    # deepest pocket just behind the leading edge of each cell.
    var pleat=.009*sin((9.+i)*PI*u+2.483*v)+.007*cos(5.36*PI*u-3.11*v)
    p.x-=bow*(slack*width*sin(PI*t*.926)+size.x*pleat*v)
    return p

func patch(rows,i:int):
    var base=rows.verts.size()
    var steps=[15,8,4][rows.lod]
    var across=[12,6,3][rows.lod]
    var stride=across+1
    var first_bone=start+2+i
    var span=rays[i+1]-rays[i]
    var n=(rays[i]-wrist).cross(span).normalized()
    if n.length_squared()<.1:n=Vector3.LEFT
    var flip=reflected
    if n.x>.0:n=-n;flip=not flip
    put(rows,wrist,n,dark,Vector3(first_bone,first_bone,0.),.5,.0,-1.-i)
    for y in range(1,steps+1):
        var v=float(y)/steps
        for x in across+1:
            var u=float(x)/across
            var p=blend(i,u,v)
            var w=sin(PI*u)
            var body=tint.lerp(edge,.32*w+.089*sin((i+1)*5.84))
            var shade=dark.lerp(body,(.24+.76*pow(maxf(.0,w),.55))*(.44+.56*v))
            if y==steps:shade=shade.lerp(dark,.467)
            put(rows,p,n,shade,Vector3(first_bone,first_bone+1,u),u,v,-1.-i)
            if not x:continue
            var j=rows.verts.size()-1
            if y==1:
                rows.indices.append(base)
                rows.indices.append(j-1 if flip else j)
                rows.indices.append(j if flip else j-1)
            else:Wild.Wings.quad(rows,j-stride-1,j-stride,j-1,j,flip)
    # Derive each normal from the sculpt itself. At the narrowing wrist
    # always take the previous sample at the vertex shared by all columns.
    for y in steps:
        var k=base+1+y*stride
        for x in across+1:
            var j=k+x
            var delta=rows.verts[j+1 if x<across else j]-rows.verts[j-1 if x else j]
            var radial=rows.verts[j+stride if y<steps-1 else j]-rows.verts[j-stride if y else base]
            var face=radial.cross(delta)
            if face.length_squared()>1.e-16:rows.normals[j]=face.normalized()*(-1. if flip else 1.)


# Inner web has two stationary attachments on a natural wing, one at
# the shoulder and one at the flank. A dedicated basis fixes those two
# points and follows the wrist exactly, including during a downstroke.
func inner(rows):
    var base=rows.verts.size()
    var span=[16,9,4][rows.lod]
    var across=[12,6,3][rows.lod]
    var stride=across+1
    var bind=Vector3(start+7,start+7,.0)
    var n=-wrist.cross(root).normalized()
    var flip=reflected
    if n.x>.0:n=-n;flip=not flip
    if n.length_squared()<.001:n=Vector3.LEFT
    put(rows,wrist,n,dark,bind,.5,.0,-6.)
    for j in range(1,span+1):
        var v=float(j)/span
        for k in across+1:
            var u=float(k)/across
            var p=wrist.lerp(root*u,v)
            var crease=sin(PI*u)
            p.x-=.097*size.x*crease*sin(PI*v)
            var c=dark.lerp(tint,(.17+.62*crease)*(.52+.43*v))
            put(rows,p,n,c,bind,u,v,-6.)
            if not k:continue
            var a=rows.verts.size()-1
            if j==1:
                rows.indices.append(base)
                rows.indices.append(a-1 if flip else a)
                rows.indices.append(a if flip else a-1)
            else:Wild.Wings.quad(rows,a-stride-1,a-stride,a-1,a,flip)

func tendon(rows,path:Array,sizes:Array,id:int,ink:Vector3,tip:Vector3,horn=false,elliptic=1.,weights:Array=[]):
    var count=path.size()
    var sides=[12,8,5][rows.lod] if sizes[0]>.041 or path.size()>21 else [7,5,3][rows.lod]
    var base=rows.verts.size()
    var plane=Vector3.LEFT
    for k in count:
        var v=k/float(count-1)
        var previous=path[maxi(0,k-1)]
        var next=path[mini(count-1,k+1)]
        var direction=(next-previous).normalized()
        if absf(plane.dot(direction))>.97:plane=Vector3.BACK if absf(direction.z)<.916 else Vector3.UP
        plane=plane.slide(direction).normalized()
        var tangent=plane.cross(direction)
        var radius=cuff*sizes[k]
        var rise=(sizes[mini(count-1,k+1)]-sizes[maxi(0,k-1)])*cuff/maxf(.001,next.distance_to(previous))
        var band=ink.lerp(tip,smoothstep(.14,.89,v))
        var bind=Vector3(id,id,.0) if not weights else Vector3(id,id+1,weights[k])
        for j in sides:
            var u=TAU*j/sides
            var sn=sin(u)
            var cn=cos(u)
            var offset=plane*cn*elliptic+tangent*sn
            var normal=(plane*cn/elliptic+tangent*sn-rise*direction).normalized()
            var tone=band*(.884+.083*cn+.052*cos(4.*u+.617*v))
            var pt=path[k]+offset*radius*(1.+.046*sin(3.*u-1.146*v))
            put(rows,pt,normal,tone,bind,v,cn,-9. if horn else -8.,.231 if horn else .046)
    rows.row_indices(base,sides,count,reflected)

func finger(rows,i:int):
    var steps=[18,9,4][rows.lod]
    var line=[]
    var radii=[]
    var scale=1.609 if i==0 else (.282 if sail else 1.)
    for k in steps+1:
        var v=k/float(steps)
        var hinge=exp(-843.*(v-.544)*(v-.544))+.791*exp(-587.*(v-.833)*(v-.833))
        var radius=.0314*(1.224-.853*v+.263*hinge)
        line.append(rib(i,v))
        radii.append(radius*scale)
    var axis=(line.back()-line[-2]).normalized()
    line.append(rays[i]+axis*.018*cuff)
    radii.append(.0029)
    var id=start+2+i
    tendon(rows,line,radii,id,dark,edge)
    if rows.lod==2:return
    var rim=[]
    var rim_radius=[]
    var rim_weights=[]
    var width=[12,6,3][rows.lod]
    for j in width+1:
        var u=float(j)/width
        rim.append(blend(i,u,1.))
        rim_radius.append((.0067 if broad else .0049)*(1.+.52*cos(u*TAU)))
        rim_weights.append(u)
    tendon(rows,rim,rim_radius,id,dark,dark.lerp(edge,.38),false,.673,rim_weights)
    var peak=rays[i]
    var length=(.159 if broad else .028 if sail else .043)*(1.11-.089*i)*(.48+.52*claw)*cuff
    var arc=Vector3.LEFT*length*.59
    tendon(rows,[peak-axis*.018,peak,peak+axis*.41*length+arc*.121,
        peak+axis*.804*length+arc*.514,peak+axis*length+arc],
        [.003,.026 if broad else .017,.022 if broad else .012,.011,.0009],id,edge,bone,true)

func thumb(rows):
    var l=claw*cuff*1.149
    var p=wrist+Vector3(-.051,.061,.121)*l
    var end=wrist+Vector3(-.081,.043,.201)*l
    var hook=wrist+Vector3(-.079,-.038,.258)*l
    var tip=wrist+Vector3(-.026,-.123,.246)*l
    tendon(rows,[wrist,p,end,hook,tip],[.061,.046,.032,.019,.001],start+1,dark,bone,true)
    if rows.lod==2:return
    # A gripping pollex emerges from a fleshy thenar pad. Drakes and
    # sail-wings retain short accessory digits with keratin sheaths.
    tendon(rows,[wrist-Vector3(.0,.04,.053)*cuff,wrist,p,p+(end-p)*.271],
        [.042,.069,.056,.018],start+1,dark,edge)
    for j in 2:
        var s=(.627 if sail else .52 if broad else .139)*l*(1.-.27*j)
        var q=wrist+Vector3(.01,-.08-.078*j,-.003-.05*j)*cuff
        var a=Vector3(-.041,-.073,.269)*s
        var c=Vector3(-.019,-.11,.054)*s
        var g=.019 if sail or broad else .008
        tendon(rows,[q,q+a*.493,q+a,q+a+c],[g*1.18,g,g*.501,.0007],start+1,dark,bone,true)

func draw(rows,ink:Vector3):
    first=rows.verts.size()
    var coat:Vector3=rows.coat
    var light:Vector3=rows.belly
    dark=rows.dark.lerp(ink,.193)*.823
    edge=coat.lerp(light,.285).lerp(ink,.253)
    tint=ink.lerp(coat,.373).lerp(Vector3(.412,.28,.29),.353)
    if sail:tint=tint.lerp(light,.271)
    elif not broad:tint=tint.lerp(Vector3(.296,.243,.274),.312)
    bone=Vector3(.793,.668,.499).lerp(light,.331)
    inner(rows)
    for i in 5:patch(rows,i)
    var elbow_mid=elbow.lerp(wrist,.5)
    var upper_tone=coat.lerp(edge,.149)
    # A continuous sleeve crosses the elbow, with the smooth weight
    # change confined to the fleshy hinge. The humerus and ulna stay rigid.
    var path=[-elbow*.32,-elbow*.196,-elbow*.042,elbow*.124,elbow*.294,elbow*.457,elbow*.643,
        elbow*.794,elbow*.888,elbow*.958,elbow,elbow.lerp(wrist,.048),elbow.lerp(wrist,.094),
        elbow.lerp(wrist,.159),elbow.lerp(wrist,.236),elbow.lerp(wrist,.361),elbow_mid,
        elbow.lerp(wrist,.624),elbow.lerp(wrist,.743),elbow.lerp(wrist,.829),elbow.lerp(wrist,.903),
        elbow.lerp(wrist,.974),wrist,wrist+(wrist-elbow)*.05,wrist+(wrist-elbow)*.105]
    var radius=[.003,.144,.187,.199,.184,.165,.151,.132,.123,.114,.116,.107,.113,.119,
        .112,.097,.083,.078,.079,.083,.096,.106,.112,.087,.004]
    var influence=[]
    for j in path.size():influence.append(smoothstep(7.,13.,float(j)))
    tendon(rows,path,radius,start,upper_tone,dark,false,.884,influence)
    if rows.lod!=2:
        var rise=Vector3.LEFT*cuff
        var tangent=rise.normalized().cross(wrist-elbow).normalized()
        for i in [-1.,1.]:
            var s=tangent*.071*i*cuff
            tendon(rows,[elbow,elbow.lerp(wrist,.197)+s*.83+rise*.066,
                    elbow.lerp(wrist,.323)+s*.77+rise*.068,elbow_mid+s*.692+rise*.056,
                    elbow.lerp(wrist,.696)+s*.52+rise*.059,elbow.lerp(wrist,.849)+s*.411+rise*.067,wrist],
                    [.013,.024,.021,.017,.014,.021,.016],start+1,upper_tone,edge)
        tendon(rows,[Vector3.ZERO,wrist*.296,wrist*.571,wrist*.836,wrist],
            [.071,.048,.034,.038,.061],start+7,upper_tone,dark,false,.693)
    thumb(rows)
    for i in 5:finger(rows,i)
    count=rows.verts.size()-first

# Picking takes place on the highest detail membrane. Reconstruct just
# that surface during LOD builds and retain it for sibling attachments.
func contact(rows,site:Dictionary)->Array:
    var source=rows
    var begin=first
    if rows.fitting_only or rows.lod>0:
        if not rows.fitted_sources.has(start):
            var sample=rows.get_script().new()
            sample.lod=0
            var saved=first
            draw(sample,Vector3.ZERO)
            rows.fitted_sources[start]=sample
            first=saved
        source=rows.fitted_sources[start]
        begin=0
    var p=Vector3.ZERO
    var n=Vector3.ZERO
    var weights={}
    for k in 3:
        var i=int(site.ids[k])
        if i<0 or i>=count:return []
        i+=begin
        var u=site.mix[k]
        p+=source.verts[i]*u
        n+=source.normals[i]*u
        for j in 2:
            var offset=i*4+j
            var joint_id=source.bones[offset]
            weights[joint_id]=weights.get(joint_id,.0)+source.weights[offset]*u
    if n.length_squared()<.0001:return []
    return [p,n,rows.Grafts.local_binding(weights,start)]

static func joint(a:Vector3,b:Vector3,p:Vector3,q:Vector3)->Transform3D:
    var from=b-a
    var to=q-p
    var n=from.normalized()
    var rotation=Basis(Quaternion(n,to.normalized()))
    var extend=n*(to.length()/maxf(.0001,from.length())-1.)
    var basis=rotation*Basis(Vector3.RIGHT+n.x*extend,Vector3.UP+n.y*extend,Vector3.BACK+n.z*extend)
    return Transform3D(basis,p-basis*a)

func web_basis(q:Vector3,anchor:Vector3)->Basis:
    var u=root.normalized()
    var f=Basis(root,u.cross(wrist).normalized(),wrist)
    return Basis(anchor,anchor.cross(q).normalized(),q)*f.inverse()

func animate(b,base:Transform3D,open:float,lift:float,fan:float,sweep:float,twist:float,flap:float):
    var chest=base*mount
    var anchor=root if flank.x<.0 else chest.affine_inverse()*b.bound(mount*root,flank)
    var bend=smoothstep(.0,.835,open)
    var follow=smoothstep(.143,1.,open)
    var swing=Basis(Vector3.BACK,lift)*Basis(Vector3.RIGHT,-sweep)
    var closed_elbow=Vector3(-.186+flap,.39,-.864).normalized()
    var raised=(swing*elbow).normalized()
    var e=closed_elbow.slerp(raised,bend)*upper
    var fore_dir=Vector3(-.603+flap,.143,.797).normalized()
    var reach=Basis(Vector3.BACK,fan-.451*pitch)*Basis(Vector3.RIGHT,-sweep-.214*pitch)
    var w=e+fore_dir.slerp((reach*(wrist-elbow)).normalized(),smoothstep(.026,.922,open))*fore
    b.pose[start]=chest*joint(Vector3.ZERO,elbow,Vector3.ZERO,e)*inverse
    b.pose[start+1]=chest*joint(elbow,wrist,e,w)*inverse
    b.pose[start+7]=chest*Transform3D(web_basis(w,anchor),Vector3.ZERO)*inverse
    for i in 5:
        var t=i*.25
        var v=rays[i]-wrist
        var bend_angle=fan-.076-.282*pitch+.052*t
        var plane=Basis(Vector3.UP,-twist)*Basis(Vector3.BACK,bend_angle)*Basis(Vector3.RIGHT,-sweep)
        var airfoil=plane*v
        var parked=Vector3((.212+.293*t+.027*sin(PI*t)+.25*flap)*fold,
            (.202-.279*t+.067*sin(PI*t))*fold,-lengths[i]*(.893-.084*t))
        var deployed=parked.normalized().slerp(airfoil.normalized(),follow)
        var delta=deployed*lerpf(parked.length(),lengths[i],follow)
        b.pose[start+2+i]=chest*joint(wrist,rays[i],w,w+delta)*inverse

func glide(b,slot:Dictionary,base:Transform3D,time:float):
    var beat=time*4.97+slot.part.phase
    var lift=.116+.053*sin(beat)+.254*sin(PI*b.spread)
    var fan=lift-.073+.061*sin(beat-.48)
    if b.wing_beat>.0:
        lift+=b.wing_beat*.617*sin(b.animation_phase+slot.part.phase)
        fan+=b.wing_beat*.736*sin(b.animation_phase+slot.part.phase-.531)
    lift+=.239*b.braking
    fan+=.141*b.braking
    var flap=.037*sin(beat)+.046*b.walking*sin(b.phase)
    animate(b,base,b.spread,lift,fan,.012+.031*sin(beat),.084-.093*b.air+.041*sin(beat-.4),flap)

