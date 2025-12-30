extends RefCounted
# Use a handful of points on the ventral skin, in the same rest coordinates
# and skin weights as the generated mesh. Solve with rigid rotations about
# the existing knuckles. No offsets of the tip and no per-vertex warping.
var fitted
var tail:=PackedVector3Array()
var weights:=PackedVector3Array()
var faces:=PackedVector3Array()
var face_joint:=PackedVector3Array()
var belly:=PackedVector3Array()
var belly_joint:=PackedVector3Array()
var last:=PackedFloat32Array([0.,0.,0.])
var contact_time=-1.
var probes:=PackedVector3Array()
var depths:=PackedFloat32Array()
var strength:=PackedFloat32Array()
var chain:=PackedInt32Array()


static func surface(b,pt:Vector3)->float:
    return b.ground_at(pt) if b.ground_enabled else .0

static func influence(b)->float:
    if b.swimming or b.asleep or b.glide:return .0
    return clampf(b.weight_on_legs if b.ground_enabled else 1.-b.air,.0,1.)

func fit(r):
    fitted=r
    probes.resize(12)
    depths.resize(12)
    strength.resize(12)
    for j in 12:strength[j]=1.-.554*smoothstep(3.,8.,float(j))
    tail.clear()
    weights.clear()
    faces.clear()
    face_joint.clear()
    belly.clear()
    belly_joint.clear()
    if r.creeping:
        for u in [.0,.135,.336,.48,.624,.757,.89]:
            belly.append(r.point_on("body",u,PI))
            belly_joint.append(r.binding("body",u,PI))
    if not r.caudal.stub:
        # Flanks need clearance too when a high bank crosses a broad fin.
        for station in [.228,.284,.322,.443,.52,.675,.792,.914]:
            for turn in [PI-.62,PI+.62]:
                faces.append(r.caudal.surface(station,turn))
                face_joint.append(r.binding("tail",1.-station/.931))
        for i in range(1,13):
            var f=i/12.
            tail.append(r.caudal.surface(f,PI))
            weights.append(r.binding("tail",1.-f/.931))
    contact_time=-1.
    last.fill(.0)

static func spin(b,center:Vector3,axis:Vector3,angle:float)->Transform3D:
    # Bend inside the breathing body's coordinate system. A world-space
    # rotation outside its nonuniform scale adds shear to local bone data,
    # which cannot be stored as a rotation in glTF or a Blender pose.
    var body:Basis=b.pose[b.BODY].basis
    var inverse=body.inverse()
    var basis=body*Basis((inverse*axis).normalized(),angle)*inverse
    return Transform3D(basis,center-basis*center)

func support(b):
    if fitted!=b.r:fit(b.r)
    var load=influence(b)
    var lift=-.18
    for i in [2,3,4]:
        var floor_pt=b.bound(belly[i],belly_joint[i])
        lift=maxf(lift,surface(b,floor_pt)-floor_pt.y)
    lift=clampf(lift-.014,-.086,.22)*load
    for bone in [b.BODY,b.PELVIS,b.CHEST]:b.pose[bone].origin.y+=lift
    # A long limbless animal folds across the lip of a rock instead of
    # pivoting on the belly like a rigid board.
    for fore in [false,true]:
        var k=b.CHEST if fore else b.PELVIS
        var center=b.pose[k]*Vector3(.0,b.r.core.y, (.43 if fore else -.46)*b.r.half)
        var edge=b.pose[k]*belly[6 if fore else 0]
        var axis=(edge-center).cross(Vector3.UP).normalized()
        if axis.length_squared()<.5:continue
        var rise=-.275
        for j in ([5,6] if fore else [0,1]):
            var pt=b.bound(belly[j],belly_joint[j])
            var d=maxf(.255,Vector2(pt.x-center.x,pt.z-center.z).length())
            var target=surface(b,pt)-pt.y+(.024 if fore else .119)
            rise=maxf(rise,atan2(target,d))
        b.pose[k]=spin(b,center,axis,clampf(rise,-.139,.667)*load)*b.pose[k]

func adjust(b):
    var load=influence(b)
    if load<.001 or b.r.caudal.stub:
        contact_time=-1.
        return
    if fitted!=b.r:fit(b.r)
    if chain.is_empty():chain=PackedInt32Array([b.TAIL,b.MID,b.TIP])
    var poses:Array[Transform3D]=b.pose
    var bones:PackedVector3Array=b.r.tail
    var terrain:bool=b.ground_enabled
    var placement:Transform3D=b.transform if terrain else Transform3D.IDENTITY
    var baseline:float=b.surface_y
    var size_y:=maxf(.033,b.scale.y) if terrain else 1.
    var changed=true
    var speed=b.contact_patch.dt if b.contact_patch.live and contact_time>=.0 and b.contact_patch.instant>contact_time and b.contact_patch.instant-contact_time<.18 else .0
    # Revisiting an identical pose at the same simulation instant must
    # not consume a second relaxation step on a loaded tail.
    var hold:bool=b.balance and b.balance.repeated and b.contact_patch.live and contact_time==b.contact_patch.instant
    contact_time=b.contact_patch.instant if b.contact_patch.live else -1.
    var low:bool=b.r.creeping
    var check_edges=low
    for link in 3:
        var index:=chain[link]
        var root:=poses[index]*bones[link]
        var vector:=poses[index]*bones[link+1]-root
        var side:=vector.cross(Vector3.UP).normalized()
        if side.length_squared()<.5:continue
        var angle:float=-.235 if low and link>0 else .0
        # Probes overlap between knuckles. The skin and its ground point
        # change only after an actual turn, even on nonplanar terrain.
        if changed:
            for i in range(link*4,12):
                var blend:=weights[i]
                var rest:=tail[i]
                var base:Vector3=(poses[int(blend.x)]*rest).lerp(poses[int(blend.y)]*rest,blend.z)
                var ground=.0
                if terrain:
                    var pos:=placement*base
                    ground=(Wild.height(pos.x,pos.z)-baseline)/size_y
                probes[i]=base
                depths[i]=ground-base.y+.023
            changed=false
        for i in range(link*4,12):
            var height:=depths[i]
            if height<=.0 and angle>=.0:continue
            var lever:=side.cross(probes[i]-root).y
            if lever<.13:continue
            var needed:=atan2(height,lever)
            if needed<0.:needed*=.31
            angle=maxf(angle,needed*strength[i-link*4])
        angle=clampf(angle,-.36,.772)*load
        if speed>0.:angle=maxf(angle,minf(last[link],angle+.214)-speed*2.76)
        if hold:angle=last[link]
        last[link]=angle
        if angle>.091:check_edges=true
        if absf(angle)<.0001:continue
        var turn=spin(b,root,side,angle)
        for j in range(link,3):poses[chain[j]]=turn*poses[chain[j]]
        changed=true
    if not check_edges or load<.93:return
    var root=b.pose[b.TAIL]*b.r.tail[0]
    var side=(b.pose[b.TIP]*b.r.tail[3]-root).cross(Vector3.UP).normalized()
    if side.length_squared()<.5:return
    var clearance=.0
    for i in faces.size():
        var point=b.bound(faces[i],face_joint[i])
        var gap=surface(b,point)-point.y+.028
        if gap<.0:continue
        var lever=side.cross(point-root).y
        if lever>.13:clearance=maxf(clearance,atan2(gap,lever))
    if clearance>.0001:
        var turn=spin(b,root,side,minf(.192,1.16*clearance))
        for j in chain:b.pose[j]=turn*b.pose[j]

