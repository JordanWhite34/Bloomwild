extends RefCounted

# Estimate the resting mass of the body from consecutive elliptical
# cross-sections. These are the same stations used to skin the model.
# This checks the posture of a standing animal, not dynamic stability.
var weight=.0
var moment=Vector3.ZERO
var center=Vector3.ZERO
var front=-INF
var back=INF
var left=INF
var right=-INF
var feet=0
var footprint=PackedVector3Array()
var _last=Vector3.ZERO
var _area=.0
var width=.0
var mid=.0
var overhang=.0
var bias=.0
var margin=.0

func slice(point:Vector3,radii:Vector2,density:float,first:bool):
    var area=PI*radii.x*radii.y*density
    if not first:
        var span=point.distance_to(_last)
        var v=span*(_area+area)*.5
        if v>.000001:
            # First moment of the linearly interpolated area.
            var t=(_area+area*2.)/(3.*(_area+area))
            weight+=v
            moment+=_last.lerp(point,t)*v
    _last=point
    _area=area

func contact(rig,i:int):
    var leg=rig.legs[i]
    var kind=leg.sole+str(leg.digits)+"_light"
    var palm=rig.paw_transform(i)
    var sole=Wild.mesh_data("fauna","sole_"+kind).xyz
    var a=Vector3(INF,INF,INF)
    var b=-a
    var min_y=INF
    for point in sole:min_y=minf(min_y,point.y)
    for point in sole:
        if point.y>min_y+.047:continue
        var v=palm*point
        a=a.min(v)
        b=b.max(v)
    if not a.is_finite():return
    seat(a,b)

func seat(a:Vector3,b:Vector3):
    front=maxf(front,b.z)
    back=minf(back,a.z)
    left=minf(left,a.x)
    right=maxf(right,b.x)
    footprint.append((a+b)*.5)
    feet+=1

func estimate(rig,n:int=16):
    weight=.0
    moment=Vector3.ZERO
    feet=0
    front=-INF
    back=INF
    left=INF
    right=-INF
    footprint.clear()
    for j in n+1:
        var q=rig.section(j/float(n))
        slice(Vector3(.0,q.y,q.z),Vector2(q.x,q.w),1.,j==0)
    for j in n+1:
        var q=rig.throat_section(j/float(n))
        slice(Vector3(.0,q.y,q.z),Vector2(q.x,q.w),.893,j==0)
    for j in n+1:
        var q=rig.skull(lerpf(.088,1.,j/float(n)))
        slice(rig.head+Vector3(.0,q.y,q.x),Vector2(q.z,q.w),.946,j==0)
    if not rig.caudal.stub:
        for j in n+1:
            var t=j/float(n)
            slice(rig.caudal.point(t),rig.caudal.radii(t),.959,j==0)
    for i in rig.legs.size():
        var leg=rig.legs[i]
        if leg.off:continue
        var profile=rig.leg_rings[i]
        var thickness=(.221 if leg.rear else .184)*leg.thickness
        for j in profile.size():
            var v=profile[j]
            # The hip volumes overlap the ribcage. Taper their contribution.
            var density=.213+.831*smoothstep(.08,.33,v[4])
            slice(v[0],v[1]*thickness,density,j==0)
        if leg.hand:continue
        contact(rig,i)
    for piece in rig.living:
        if not piece.has("chain") or not piece.chain.planted:continue
        var p=piece.chain.points[3]
        seat(p-Vector3(.059,.0,.041),p+Vector3(.059,.0,.115))
    center=moment/maxf(weight,.00001)
    if not feet:
        back=center.z
        front=center.z
        left=center.x
        right=center.x
    width=front-back
    mid=(back+front)*.5
    bias=center.z-mid
    margin=width*.5-absf(bias)
    overhang=maxf(.0,-margin)


const Sculpt=preload("res://actors/sculpt.gd")
const Joints=preload("res://simulation/appendages.gd")

# Bring the support interval towards the center of mass using only
# the user's foot-reach adjustment. Never move a grasping arm, a socket,
# or the attachment of a separately bought part. The test is optional.
func fit(g:Dictionary)->Dictionary:
    var draft=g.duplicate(true)
    var best=g
    var peak=INF
    var parts=3 if g.form.feet=="six" else 2
    var basis=get_script().new()
    var initial=.0
    for j in 6:
        var stage=Sculpt.new().rig_only(draft,0)
        basis.estimate(stage)
        if not basis.feet:return g
        if j==0:initial=absf(basis.bias)
        var cost=absf(basis.bias)
        if cost<peak:
            best=draft.duplicate(true)
            peak=cost
        if cost<maxf(.014,.021*basis.width):break
        var tweak=clampf(basis.bias*1.061,-.212,.212)
        var changed=false
        for k in parts:
            if Joints.kind(draft,k)!="walk":continue
            var limb=Joints.limb(draft,k)
            var limit=Joints.RANGES.reach
            var reach=clampf(limb.reach+tweak,limit[1],limit[2])
            if not is_equal_approx(limb.reach,reach):
                limb.reach=reach
                changed=true
        if not changed:break
    return best if initial-peak>.008 else g

