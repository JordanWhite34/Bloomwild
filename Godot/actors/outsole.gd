extends RefCounted

# Fit the normal over the actual weight-bearing triangle of each paw.
# A single infinitesimal slope under the heel leaves long toes hovering
# above a convex bank, especially under an animal several metres tall.
var left:Vector3
var right:Vector3
var steer:float
var first=-1
var rays:Array=[]

# Forward toes and an opposed hallux flex about local, mirrored axes.
var tendons:Array[Dictionary]=[]
var width:float

func _init(l:Dictionary,palm:Transform3D,giant:bool,start:int):
    width=palm.basis.y.length()
    var kind:String=l.sole+str(l.digits)+"_light"
    var shell=Wild.mesh_data("fauna","sole_"+kind)
    var fore:=.0
    var side:=.0
    for p:Vector3 in shell.xyz:
        fore=maxf(fore,p.z)
        side=maxf(side,absf(p.x))
    var claw=fore
    if l.nails!="bare" and l.sole!="hoof":
        var nail=Wild.mesh_data("fauna","ungual_"+kind)
        var chunk=int(nail.count/l.digits)
        for j in l.digits:
            var v=chunk*(j+1)-1
            var tip:Vector3=nail.xyz[v]
            var attr:Vector4=nail.joints[v]
            tip+=Vector3(attr.x,.0,attr.z)*(l.nail_size-1.)
            if giant:
                tip.z-=.029*minf(1.,l.nail_size*1.286)*smoothstep(.081,.39,l.nail_size)
                tip.y=maxf(.004,tip.y-.021*.385)
            tip.y+=.035*maxf(.0,1.-l.nail_size)
            claw=maxf(claw,tip.z)
            if not giant or l.sole!="rake":continue
            # The rake pivots at the metacarpal and the final knuckle.
            # Sample the contact under the compressed pad before the
            # hard nail is seated. Use one skeleton across all LODs.
            first=start
            var root:Vector3=nail.xyz[v+1-chunk]
            var base=palm*Vector3(.625*root.x,.124,.098)
            var center=palm*Vector3(.938*root.x,.089,.818*root.z)
            var pad=palm*Vector3(.938*root.x,.0,.818*root.z)
            tip=palm*tip
            rays.append([base,center,pad,tip])
    var forward:=lerpf(fore,claw,.574 if giant else .852)
    var reach:=maxf(.081,forward*(.877 if l.sole!="bird" else .723))
    var spread:=maxf(.041,side*.694)
    left=palm.basis*Vector3(-spread,.0,reach)
    right=palm.basis*Vector3(spread,.0,reach)
    var bias=.002 if l.nails in ["bare","short"] or l.sole=="hoof" else .0119
    steer=palm.basis.y.length()*bias

func normal_at(b,at:Vector3,h:float)->Vector2:
    var a:=left
    var c:=right
    a.y=b.ground_at(at+a)-h-steer
    c.y=b.ground_at(at+c)-h-steer
    var n:=a.cross(c)
    if n.y<.0:n=-n
    var pitch=atan2(n.z,n.y)
    var bank=atan2(-n.x,sqrt(n.y*n.y+n.z*n.z))
    return Vector2(clampf(pitch,-.911,.911),clampf(bank,-.737,.737))

# The first joint sets the soft pad on the substrate. The second lets
# each individual rake tip follow the next contour. Corrections fade out
# early in swing and on takeoff. No previous-frame state is required.
func support(b,t:Transform3D,lift:float):
    var weight:float=b.weight_on_legs*(1.-smoothstep(.0,.325,lift))
    for j in rays.size():
        var start=first+2*j
        if weight<.001:
            b.pose[start]=t
            b.pose[start+1]=t
            continue
        var digit:Array=rays[j]
        var proximal=bend(b,t,digit[0],digit[2],weight,.524)
        var distal:=bend(b,proximal,digit[1],digit[3],weight,.627)
        # At a ledge the rigid lengths alone may leave the horn in
        # the air, or inside stone. Let the soft tissue at the base of
        # the toe press into or out of the pad before the claw sinks.
        if weight>.739:
            var tip:Vector3=distal*digit[3]
            var residual:float=b.ground_at(tip)-tip.y
            var settle:=clampf(residual,-.064*width,.064*width)*smoothstep(.739,.992,weight)
            proximal.origin.y+=.481*settle
            distal.origin.y+=settle
        b.pose[start]=proximal
        b.pose[start+1]=distal

func bend(b,t:Transform3D,pivot:Vector3,probe:Vector3,weight:float,limit:float)->Transform3D:
    var base:=t*pivot
    var lever:=t*probe-base
    var span:=Vector3.UP.cross(lever)
    if span.length_squared()<.000001:return t
    var axis:=span.normalized()
    var reach:=maxf(.01,span.length())
    var gap:float=base.y+lever.y-b.ground_at(base+lever)
    var angle:=clampf(atan2(gap,reach),-limit,limit)
    if absf(gap)>.00045:
        var point:=base+Basis(axis,angle)*lever
        var residual:float=point.y-b.ground_at(point)
        var gain:=gap/(gap-residual) if absf(gap-residual)>.0001 else 1.
        angle=clampf(angle+atan2(residual,reach)*clampf(gain,.518,1.831),-limit,limit)
        if absf(residual)>.0047:
            point=base+Basis(axis,angle)*lever
            residual=point.y-b.ground_at(point)
            angle=clampf(angle+atan2(residual,reach),-limit,limit)
    var rotation:=Basis(axis,angle*weight)
    return Transform3D(rotation,base-rotation*base)*t

# Separate the extensor rays on a flying bird foot. The light sole carries
# each toe's central end caps and the indices of its original Blender skin.
# The same two pivots drive all three mesh levels, scutes and nail beds.
func flying(l:Dictionary,palm:Transform3D,start:int):
    var shell=Wild.mesh_data("fauna","sole_bird"+str(l.digits)+"_light")
    var caps:=PackedInt32Array()
    caps.resize(l.digits)
    for i in shell.count:
        var tag:int=-1-int(shell.joints[i].x)
        if tag>=0 and tag<l.digits:caps[tag]=i
    if caps.has(0):return
    first=start
    var forward:=palm.basis.z.normalized()
    var back:=palm.basis.y.normalized()
    for j in caps.size():
        var v:=caps[j]
        var end:Vector3=shell.xyz[v]
        var root:Vector3=shell.xyz[v-1]
        var guide:=end-root
        var tip:=palm*end
        var axis:Vector3=back.cross(palm.basis*guide).normalized()
        var angle:=forward.signed_angle_to(axis.cross(back),back)
        var opposed:=guide.z<.0
        if opposed:angle=.0
        var base:=root+guide*(.582 if opposed else .409)
        var middle:=root+guide*(.792 if opposed else .707)
        base.y=lerpf(root.y,end.y,.612 if opposed else .568)
        middle.y=lerpf(root.y,end.y,.827 if opposed else .899)
        var hold:=.649 if opposed else 1. if absf(angle)<.24 else .882
        rays.append([palm*base,palm*middle,palm*middle,tip])
        tendons.append({"axis":axis,"back":back,"twist":-angle*.716,"hold":hold,
            "root":root,"direction":guide/guide.length_squared(),"opposed":opposed})

# The original ankle weights reach farther over the opposed digit.
# Start each knuckle just beyond those fibres so their edge stays smooth.
func skin(j:int,p:Vector3,bone:int)->Vector3:
    var ray:Dictionary=tendons[j]
    var u:float=(p-ray.root).dot(ray.direction)
    var a=first+j*2
    var hinge:=.686 if ray.opposed else .557
    if u<hinge:return Vector3(bone,a,smoothstep(.531 if ray.opposed else .311,hinge,u))
    return Vector3(a,a+1,smoothstep(hinge,.916 if ray.opposed else .862,u))

func gather(b,t:Transform3D,tuck:float,lag:float):
    var weight:=smoothstep(.086,.946,tuck)*(.936+.057*lag)
    for j in rays.size():
        var slot:int=first+2*j
        if weight<=.0:
            b.pose[slot]=t
            b.pose[slot+1]=t
            continue
        var ray:Dictionary=tendons[j]
        var curl:float=weight*ray.hold
        var base:Vector3=rays[j][0]
        var knuckle:Vector3=rays[j][1]
        var joint:=Basis(ray.back,weight*ray.twist)*Basis(ray.axis,.671*curl)
        var tip:=Basis(ray.axis,.747*curl)
        var first_fold:=t*Transform3D(joint,base-joint*base)
        b.pose[slot]=first_fold
        b.pose[slot+1]=first_fold*Transform3D(tip,knuckle-tip*knuckle)

