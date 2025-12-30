extends RefCounted

# A graft has its own optical frame. Local +Z looks out through the cornea,
# +X is the lid hinge. The mount includes every scale and reflection chosen
# in Parts. Never decompose it into Euler angles or discard its handedness.
const Grafts=preload("res://simulation/grafts.gd")
const BLACK=Vector3(.038,.029,.045)
const LIMBUS=.733
const UPPER=.635
const LOWER=-.469
const CREASE=-.071
const ROOT=0
const LOOK=1
const PUPIL=2
const TOP=3
const BOTTOM=4
const SHAFT=5
const BULB=6
var start:int
var support:int
var stalk:bool
var mount:Transform3D
var globe:Transform3D
var inverse:Transform3D
var normal:Basis
var holder:Basis
var axis:Basis
var mirrored:bool
var center:Vector3
var aperture:Vector2
var expansion:float
var seed:float

static func count(kind:String)->int:
    return 7 if kind=="stalk" else 5

func _init(t:Transform3D,first:int,part:Dictionary,shape:String,ordinal:int):
    mount=t
    start=first
    stalk=part.type=="stalk"
    support=start+(BULB if stalk else ROOT)
    holder=t.basis.orthonormalized()
    mirrored=holder.determinant()<0.
    center=Vector3(0,.565,.137) if stalk else Vector3(0,.058,.009)
    var turn=Basis(Vector3.RIGHT,-.59 if stalk else -1.22)
    # Level the eyelid on the underlying surface first. The chosen Euler
    # rotation still turns the complete eye, including its pupil and lids.
    var sign_=1. if ordinal==0 else -1.
    var rotation=Basis.from_euler(Vector3(part.tilt,part.twist*sign_,part.get("roll",.0)*sign_))
    var flip=Basis.FLIP_X if mirrored else Basis.IDENTITY
    var natural=holder*flip*rotation.transposed()*flip*turn
    var level=atan2(-natural.x.y,natural.y.y)
    turn*=Basis(Vector3.BACK,level)
    axis=holder*turn
    var radii=Vector3(.093,.087,.088) if stalk else Vector3(.167,.149,.136)
    globe=t*Transform3D(turn.scaled_local(radii),center)
    inverse=globe.affine_inverse()
    normal=inverse.basis.transposed()
    aperture=Vector2(.132,.485)
    if shape=="horizontal":aperture=Vector2(.504,.139)
    elif shape=="round":aperture=Vector2(.282,.282)
    expansion=.109 if shape=="round" else .066
    seed=mount.origin.dot(Vector3(3.11,4.32,-1.37))+(.86 if mirrored else .0)

func bend(parent:Transform3D,at:Vector3,angles:Vector3)->Transform3D:
    var pivot=mount*at
    var rotation=holder*Basis.from_euler(angles)*holder.transposed()
    return parent*Transform3D(rotation,pivot-rotation*pivot)

func pose(b,base:Transform3D,t:float):
    var shut=b.close_lids
    if not b.asleep and b.eye_override<0.:
        shut=b.blink_amount(t-.022-.017*sin(seed))
    var sway=sin(t*2.638+seed)
    if stalk:
        # The broad foot stays planted. The two flexible sections lag each
        # other, and the distal cup steadies the pupil through each footfall.
        var nod=b.nod+.493*b.bite
        var pulse=b.walking*sin(b.phase+seed)
        var rest=1. if b.asleep else .0
        var side=-1. if mirrored else 1.
        b.pose[start]=bend(base,Vector3.ZERO,Vector3(.038*sway+.08*nod,.031*side*b.glance,-.046*pulse))
        var flex=Vector3(.109*sway+.092*nod+.233*rest,.109*side*b.glance,.079*cos(2.914*t+seed)-.083*pulse)
        b.pose[start+SHAFT]=bend(b.pose[start],Vector3(.039,.181,.04),flex)
        flex=Vector3(.123*nod+.066*sin(2.638*t+seed-.83)+.399*rest+.038*shut,
            side*(.122*b.glance+.313*b.iris_shift.x),.046*pulse-.031*sway)
        b.pose[support]=bend(b.pose[start+SHAFT],Vector3(.016,.394,.084),flex)
    else:b.pose[start]=base
    # Project the animal's fixation into this particular eye's tangent
    # plane. Eyes along the flanks retain their outward resting direction.
    # A reflected or rolled eye sees the same target as its partner.
    var socket:Transform3D=b.pose[support]
    var optic=(socket.basis*axis).orthonormalized()
    var head:Transform3D=b.pose[1]
    var delta=head.basis*Vector3(b.iris_shift.x,-b.iris_shift.y,.156)
    delta-=(socket*globe.origin-head*b.r.head).limit_length(.814)*.129
    var gaze=Vector2(optic.x.dot(delta),-optic.y.dot(delta))
    var sweep=.067 if stalk else .031
    gaze+=sweep*Vector2(sin(t*1.377+seed),.711*cos(t*2.163-seed))
    gaze=gaze.clamp(Vector2(-.389,-.281),Vector2(.389,.248))*(1.-.73*shut)
    var look=Basis.from_euler(Vector3(gaze.y,gaze.x,.0))
    var posed=socket*globe
    var optical=posed*Transform3D(look,Vector3.ZERO)
    b.pose[start+LOOK]=optical*inverse
    # The pupil and the inner iris share a moving boundary. Adding the
    # same squared radius on both axes keeps a slit on the curved dome.
    var gain=clampf((b.aperture-.944)/.856,.0,1.)*expansion
    var scale=Vector3(sqrt(1.+gain/(aperture.x*aperture.x)),sqrt(1.+gain/(aperture.y*aperture.y)),1.)
    b.pose[start+PUPIL]=optical*Transform3D(Basis.IDENTITY.scaled(scale),Vector3(0.,0.,-.553*gain))*inverse
    # The upper waterline slides just in front of the lower one.
    var top=Basis(Vector3.RIGHT,(UPPER-CREASE+.037)*shut)
    var bottom=Basis(Vector3.RIGHT,(LOWER-CREASE-.012)*shut)
    b.pose[start+TOP]=posed*Transform3D(top,Vector3.ZERO)*inverse
    b.pose[start+BOTTOM]=posed*Transform3D(bottom,Vector3.ZERO)*inverse

func draw(s,ink:Vector3):
    if stalk:stem(s)
    cup(s)
    lens(s,ink)
    lid(s,true)
    lid(s,false)

# Emit a closed ring fan with a single pole. The dome, cup and stalk
# use clockwise winding in Godot, including independently flipped parts.
func cap(s,ring:int,n:int,pole:int,flip:bool):
    for i in n:
        var a=ring+i
        var b=ring+(i+1)%n
        s.indices.append(pole)
        s.indices.append(a if flip else b)
        s.indices.append(b if flip else a)

func lens(s,ink:Vector3):
    var n=[36,16,8][s.lod]
    var polar=[2,1,1][s.lod]
    var rings=[4,2,1][s.lod]
    var sclera=[5,3,2][s.lod]
    var joint=start+LOOK
    var base=s.verts.size()
    var bind=Vector3(joint,joint+1,.0)
    var shade=BLACK*.358
    s.put(globe*Vector3.BACK,normal.z.normalized(),shade,bind,-8.,.0,.0,3.,.39)
    # Duplicate boundary vertices to keep the iris ink and pupil ink
    # separate. Their matching positions and weights seal the moving seam.
    for row in polar+rings+1:
        var pupil=row<polar
        var t=float(row+1)/polar if pupil else float(row-polar)/rings
        # Release the radial stretch quickly, to keep even a dilated
        # slit inside the lower lid without flattening the iris.
        var narrow=minf(aperture.x,aperture.y)
        var falloff=narrow/lerpf(narrow,LIMBUS,t)
        var mix=t*t if pupil else (1.-t)*falloff*falloff
        bind.z=mix
        for i in n:
            var angle=TAU*i/n
            var ray=Vector2(cos(angle),sin(angle))
            var q=ray*aperture*t if pupil else (ray*aperture).lerp(ray*LIMBUS,t)
            var p=Vector3(q.x,q.y,sqrt(1.-q.length_squared()))
            var spoke=.044*sin(17.*angle+t)+.078*cos(9.*angle-1.35*t)
            var dye=shade if pupil else ink*(.739+.214*sin(t*PI)+spoke)
            if not pupil and row==polar:dye*=1.491 if rings==1 else .597
            if not pupil and row==polar+rings:dye=dye.lerp(BLACK,.213 if rings==1 else .677)
            s.put(globe*p,(normal*p).normalized(),dye,bind,-8.,q.x/LIMBUS,q.y/LIMBUS,3. if pupil else 2.,.39)
    cap(s,base+1,n,base,mirrored)
    s.row_indices(base+1,n,polar,mirrored)
    s.row_indices(base+1+polar*n,n,rings+1,mirrored)
    base=s.verts.size()
    var rim=asin(LIMBUS)
    var ivory=s.belly.lerp(Vector3(.543,.653,.607),.646)
    bind=Vector3(joint,joint,.0)
    for j in sclera:
        var phi=lerpf(rim,1.873,pow(float(j)/(sclera-1),1.219))
        for i in n:
            var theta=TAU*i/n
            var p=Vector3(cos(theta)*sin(phi),sin(theta)*sin(phi),cos(phi))
            var pigment=.698-.222*p.y-.187*sin(phi*2.+.76)+.061*cos(7.*theta+phi)
            var color=ivory*pigment
            var side=smoothstep(.711,.969,absf(p.x))
            color=color.lerp(Vector3(.412,.247,.211),side*(.379+.111*cos(theta*12.-phi*4.)))
            if not j:color=color.lerp(BLACK,.641)
            s.put(globe*p,(normal*p).normalized(),color,bind,-8.,p.x/LIMBUS,p.y/LIMBUS,4.,.365)
    s.row_indices(base,n,sclera,mirrored)
    cap(s,s.verts.size()-n,n,s.verts.size(),not mirrored)
    s.put(globe*Vector3.FORWARD,-normal.z.normalized(),ivory,bind,-8.,.0,.0,4.,.365)

func cup(s):
    # The canthi project farther to the sides than the upper and lower
    # margins. A recessed fold joins the two hinged lids to the fixed brow.
    var profile=[Vector2(.0,.984),Vector2(-.009,1.076),Vector2(.0,1.148),Vector2(.027,1.186),
        Vector2(.062,1.194),Vector2(.086,1.166),Vector2(.119,1.195),Vector2(.161,1.224),
        Vector2(.238,1.239),Vector2(.336,1.224),Vector2(.453,1.192),Vector2(.583,1.163),
        Vector2(.709,1.153),Vector2(.824,1.172),Vector2(.923,1.176)]
    var bands=[range(profile.size()),[0,2,4,8,10,13],[0,3,9,12]][s.lod]
    var n=[36,16,8][s.lod]
    var begin=s.verts.size()
    var attach=Vector3(support,support,.0)
    # Preserve the distinction between a new fixed rim and an old
    # unarticulated ornament whose local weights were all zero.
    if not stalk:attach.y=start+LOOK
    # A doubled ring separates moist tissue from the ordinary coat.
    var split=[5,2,1][s.lod]
    var muscle=(inverse*(mount*shaft_center(.789))).normalized()
    for k in bands.size()+1:
        var dry=k>split
        var j=bands[k-1 if dry else k]
        var strip=profile[j]
        for i in n:
            var theta=TAU*i/n
            var cs=cos(theta)
            var sn=sin(theta)
            var phi=lerpf(.715+.386*cs*cs+.081*sn,PI,strip.x)
            var wrinkle=(.015*sin(7.*theta+1.31*phi)+.011*sin(11.*theta-.68*phi))*smoothstep(.061,.404,strip.x)
            var radius=strip.y+wrinkle
            var p=Vector3(cs*sin(phi),sn*sin(phi),cos(phi))*radius
            p.y*=1.+.071*sn*smoothstep(.03,.166,strip.x)
            if stalk:
                p+=muscle*(.438*pow(maxf(.0,p.normalized().dot(muscle)),4.)*smoothstep(.1,.45,strip.x))
            else:
                p.x*=1.+.183*pow(absf(cs),6.)*exp(-36.*(strip.x-.369)*(strip.x-.369))
            var pigment=s.coat.lerp(s.belly,.184*maxf(.0,-sn))
            if j<2:pigment=s.dark.lerp(BLACK,.228)
            elif j==2:pigment*=.726
            elif j==5:pigment*=.681
            elif j==6:pigment*=.78
            elif j in [3,4,8]:pigment*=1.161
            var ridge=pow(absf(cs),5.)*smoothstep(.106,.314,strip.x)
            pigment=pigment.lerp(s.accent,.341*ridge*(.7+.3*sin(31.*strip.x)))
            if dry:pigment*=lerpf(.817,1.,smoothstep(.09,.31,strip.x))
            s.put(globe*p,(normal*p).normalized(),pigment,attach,9. if dry else -3.)
    s.row_indices(begin,n,split+1,mirrored)
    s.row_normals(begin,n,split+1,mirrored)
    var rear=begin+n*(split+1)
    s.row_indices(rear,n,bands.size()-split,mirrored)
    s.row_normals(rear,n,bands.size()-split,mirrored)
    cap(s,s.verts.size()-n,n,s.verts.size(),not mirrored)
    s.put(globe*(Vector3.FORWARD*1.17),-normal.z.normalized(),s.coat,attach,9.)

func lid(s,top:bool):
    var n=[32,12,8][s.lod]
    var bands=[[0,1,2,3,4,5,7,8,9],[0,2,5,7,9],[0,3,7,9]][s.lod]
    var arc=[-.012,.0,.031,.071,.132,.206,.304,.504,.851,1.271]
    var curve=[1.019,1.046,1.053,1.051,1.039,1.046,1.043,1.038,1.039,1.041]
    var sign_=1. if top else -1.
    var joint=start+(TOP if top else BOTTOM)
    var travel=(UPPER if top else LOWER)-CREASE
    var attach=Vector3(support,joint,.0)
    var tissue=s.coat if top else s.coat.lerp(s.belly,.18)
    var margin=BLACK.lerp(Vector3(.237,.108,.082),.315)
    for j in bands:
        var ink=tissue
        if j<3:ink=margin if j else margin*.71
        elif j==3:ink=tissue.lerp(margin,.652)
        elif j==4:ink=tissue*.762
        elif j==5:ink=tissue*1.147
        var slope=[.613,.432,.0,-.22,-.131,.0,.04,.0,.0,.0][j]
        for i in n+1:
            var x=.971*sin((2.*i/n-1.)*1.362)
            var q=sqrt(1.-x*x)
            # Taper the hinge weight to zero at both canthi. Solve the
            # open angle against the actual two-bone blend so both margins
            # meet along the same curved seam on a full blink.
            var w=maxf(.0,1.-pow(absf(x)/(.826 if top else .872),2.867))
            var angle=CREASE+atan2(w*sin(travel),1.-w+w*cos(travel))
            angle+=sign_*arc[j]+.076*x-.036*q
            attach.z=w
            var radial=Vector3(x,q*sin(angle),q*cos(angle))
            var tangent=Vector3(.0,cos(angle),-sin(angle))
            var radius=curve[j]+(.057 if top else .0)
            var norm=(normal*(radial-sign_*slope*tangent)).normalized()
            var corner=.483*smoothstep(.695,.91,absf(x)) if j<4 else .0
            var dye=ink.lerp(Vector3(.292,.141,.119),corner)
            s.put(globe*(radial*radius),norm,dye,attach,-4.,.0,.0,1.,.155 if j<4 else .049)
            if i and j:
                var d=s.verts.size()-1
                var b=d-n-1
                if top!=mirrored:s.indices.append_array(PackedInt32Array([b-1,d-1,d,b-1,d,b]))
                else:s.indices.append_array(PackedInt32Array([b-1,d,d-1,b-1,b,d]))

func shaft_center(u:float)->Vector3:
    return Vector3(.043*sin(PI*u)-.011*u,.648*u-.117,.096*smoothstep(.103,.972,u))

func stem(s):
    var n=[16,10,6][s.lod]
    var bands=[23,11,6][s.lod]
    var begin=s.verts.size()
    var shaft_normal=mount.basis.inverse().transposed()
    for j in bands:
        var u=float(j)/(bands-1)
        var p=shaft_center(u)
        var root=exp(-48.*(u-.187)*(u-.187))
        var flex=smoothstep(.268,.644,u)
        var attach=Vector3(start,start+SHAFT,flex)
        if u>.644:attach=Vector3(start+SHAFT,support,smoothstep(.644,.897,u))
        var pinch=cos(39.*u+1.789)
        var radius=.048+.057*root+.0039*pinch-.014*smoothstep(.814,.991,u)
        radius+=.012*exp(-56.*(u-.79)*(u-.79))
        var back=s.coat.lerp(s.dark,.183*u+.067*pinch)
        for i in n:
            var theta=TAU*i/n
            var vein=sin(5.*theta+6.*u)
            var dir=Vector3(cos(theta),.0,sin(theta))
            var muscle=dir*radius*(1.+.066*vein)
            var edge=pow(maxf(.0,cos(theta+2.83-.873*u)),9.)
            var pigment=back.lerp(s.belly,.429*edge)*(1.+.147*vein)
            var stripe=pow(maxf(.0,cos(theta-.579-.938*u)),13.)
            pigment=pigment.lerp(s.accent,stripe*(.416+.338*pinch))
            s.put(mount*(p+muscle),(shaft_normal*dir).normalized(),pigment,attach,9.)
    s.row_indices(begin,n,bands,mirrored)
    s.row_normals(begin,n,bands,mirrored)
    cap(s,begin,n,s.verts.size(),mirrored)
    s.put(mount*shaft_center(.0),-holder.y,s.coat,Vector3(start,start+SHAFT,.0),9.)

# A lash saved on the globe follows its hinge even when the user moves
# this eye from the forehead to a flank. The shaft keeps the mount frame.
func frame(weights:Vector3)->Transform3D:
    if stalk and (weights.x==SHAFT or weights.y==SHAFT):return mount
    return globe

# Saved eyes were static, and old stalks had just one bone. Cast from
# outside to the first exposed triangle at the same bearing. The build
# owns the temporary high mesh, reused for all old children of this eye.
func legacy(s,p:Vector3)->Array:
    var origin=center
    if stalk and p.y<.424:
        origin=shaft_center(clampf((p.y+.117)/.648,.0001,.999))
    var ray=(p-origin).normalized()
    if ray.length_squared()<.5:return []
    if not s.fitted_sources.has(self):
        var high=s.get_script().new()
        high.lod=0
        draw(high,Vector3.ZERO)
        var points=PackedVector3Array()
        var local=mount.affine_inverse()
        for id in high.indices:points.append(local*high.verts[id])
        var surface=TriangleMesh.new()
        surface.create_from_faces(points)
        s.fitted_sources[self]=[high,points,surface]
    var source=s.fitted_sources[self]
    var temp=source[0]
    var faces=source[1]
    var hit=source[2].intersect_ray(origin+.424*ray,-ray)
    if hit.is_empty():return []
    var idx=3*int(hit.face_index)
    var mix=Geometry3D.get_triangle_barycentric_coords(hit.position,faces[idx],faces[idx+1],faces[idx+2])
    var norm=Vector3.ZERO
    var binds={}
    for i in 3:
        var id=temp.indices[idx+i]
        norm+=temp.normals[id]*mix[i]
        for k in 2:
            var bone=temp.bones[4*id+k]
            binds[bone]=binds.get(bone,.0)+mix[i]*temp.weights[4*id+k]
    return [mount*hit.position,norm,Grafts.local_binding(binds,start)]
