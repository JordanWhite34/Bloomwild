extends RefCounted

# Treat the leg as three independent links in flight. A splayed
# pastern rotates less than a straight ankle in a running animal.
# Rotate the designed shafts from their own angles and interpolate
# their directions to leave the shoulder and carpus free to bend.
static func flight(thigh:Vector3,lower:Vector3,foot:Vector3,rear:bool,lag:float,paw:float)->Vector3:
    var length:=maxf(.004,foot.length())
    var yaw:=absf(foot.x)/length
    var side:=smoothstep(.239,.592,yaw)
    var angle:=atan2(foot.z,-foot.y)
    var knee:=atan2(thigh.z,-thigh.y)
    var shin:=atan2(lower.z,-lower.y)
    var ankle:=angle-shin
    var hinge:=.0
    var clearance:=1.-smoothstep(.34,.76,absf(lower.x)/maxf(.01,lower.length()))
    var load:=.0
    var turn:=.0
    # A short wrist above a heavy paw needs more room for the extensor.
    var reach:=length/maxf(.001,paw)
    if rear:
        load=.472+.048*lag
        load+=clearance*(.217-.358*smoothstep(.37,.86,knee))
        hinge=.483+clearance*(.109*smoothstep(.369,.76,knee)+.216*smoothstep(-1.23,-.788,shin))
        turn=minf(1.676+.236*clearance,angle+1.601)
        turn*=1.-.155*(1.-smoothstep(.97,1.641,ankle))
    else:
        var sweep:=clearance*smoothstep(.36,1.049,shin)
        load=.382+.029*lag+.296*clearance*smoothstep(-.91,-.16,knee)+.129*sweep
        hinge=.191-.167*clearance+.106*sweep
        turn=clampf(1.853+ankle+.419*sweep,.927,1.797)
        var room:=smoothstep(.145,.271,reach)
        hinge+=.169*(1.-room)
        turn=minf(turn,angle+1.557)
        turn-=.131*(1.-room)
    turn*=1.-(.669-.145*clearance)*side
    return Vector3(load,hinge-.046*lag,turn-.053*lag)

# Keep the digital extensor in line with the pastern as a foot
# recovers. Longer heels allow more rotation. A wide ankle has less
# room for the same roll. Stance remains under the contact solver.
static func toe_rotation(basis:Basis,wrist:Vector3,scale:float,pitch:float,travel:float,tuck:float)->float:
    if travel<=.012 and tuck<=.0:return pitch
    var behind:=atan2(-basis.z.y,basis.z.z)
    var length:=maxf(.001,wrist.length())
    var splay:=absf(wrist.x)/length
    var reach:=length/maxf(.011,.094*scale)
    var arc:=.592+.146*smoothstep(1.691,1.988,reach)+.301*smoothstep(2.79,4.06,reach)
    arc-=.297*smoothstep(.187,.527,splay)
    arc-=.111*smoothstep(.35,.631,splay)*smoothstep(2.61,3.197,reach)
    arc-=.216*smoothstep(.578,.781,absf(wrist.z)/length)*(1.-smoothstep(4.04,5.358,reach))
    var room:=maxf(.0,behind+arc)
    var term:=lerpf(pitch,minf(pitch,room),smoothstep(.012,.197,travel))
    if tuck<=.0:return term
    # The ankle is already rotating as the knee folds. Let the toe catch
    # its new tangent early so the nail doesn't whip at full extension.
    var extension:=(.315+.19*smoothstep(1.49,3.181,reach))*(1.-smoothstep(.216,.554,splay))
    return lerpf(term,behind+extension,tuck*(2.-tuck))

# Keep some of the stifle opening of the designed pose when the thigh
# and shank are too thick to scissor. The hock can swing farther out
# to take up the slack. The planted foot and all bone lengths stay fixed.
static func support(leg:Dictionary,hip:Vector3,foot:Vector3,aim:Vector3,load:float)->Vector3:
    var rest:Vector3=leg.foot-leg.hip
    var axis:=foot-hip
    var d:=axis.length()
    var radius:float=leg.foot.distance_to(leg.heel)
    if d<.001 or radius<.001 or rest.length_squared()<.000001:return aim
    var pole:Vector3=(leg.heel-leg.foot).slide(rest.normalized())
    if pole.length_squared()<.00001:return aim
    var reach:float=leg.heel.distance_to(leg.hip)+.234*(d-rest.length())
    var along:=clampf((reach*reach-d*d-radius*radius)/(2.*d),-radius,radius)
    var turn:=Quaternion(rest.normalized(),axis/d)
    var opening:=sqrt(maxf(.0,radius*radius-along*along))
    var offset:Vector3=axis*(along/d)+turn*pole.normalized()*opening
    # Keep the ankle clear of the sole when a short shank passes
    # under the pelvis. Accommodate the remaining bend at the knee.
    var margin:=.126*radius
    if offset.y<margin:
        offset.y=.0
        if offset.length_squared()<.000001:offset=Vector3(leg.side,.0,.0)
        offset=offset.normalized()*sqrt(radius*radius-margin*margin)
        offset.y=margin
    return aim.slerp(offset,load)

# Rotate around the hip-to-ankle axis only. When the paw would touch
# the calf, the knee opens laterally without displacing either endpoint.
# The signed sine avoids snapping between antiparallel bend directions.
static func abduct(bend:Vector3,direction:Vector3,shaft:Vector3,side:int,amount:float)->Vector3:
    var away:=Vector3(side,.0,.0).slide(direction).normalized()
    var room:Vector3=(away-.71*shaft.slide(direction).normalized()).normalized()
    var sine:=direction.cross(bend).dot(room)
    return bend.rotated(direction,.96*amount*sine/sqrt(.1024+sine*sine))

# A hock rotates about the planted foot. Its end lies on a sphere and the
# upper and lower bones have a finite range from the hip. Intersect those
# ranges analytically. Projecting in the intended direction preserves the
# animal's own hock angle whenever the returning ankle has room.
static func hock(hip:Vector3,foot:Vector3,aim:Vector3,upper:float,lower:float,size:float)->Vector3:
    var line=hip-foot
    var distance=line.length()
    if distance<.0001 or size<.0001:return foot+aim.normalized()*size
    var normal=line/distance
    var ray=aim.normalized()
    var maximum=upper+lower
    var margin=minf(.008*maximum,.19*minf(upper,lower))
    var high=maximum-margin
    var low=sqrt((upper-lower)*(upper-lower)+.236*upper*lower)+margin
    # Keep the ankle farther from the hip when the last segment
    # is long. Otherwise the knee could swing across the whole body
    # in a single frame at the apex of a very short stride.
    var safe=minf(high*.71,maximum*.517)
    var fold=smoothstep(.2,.64,size/maximum)
    low=maxf(low,safe*fold)
    # When even the straight limb cannot reach a ledge, distribute
    # residual tension along the chain and keep a small bend in the knee.
    var reach=high+size
    var stretch=maxf(1.,distance/reach)
    var radius=size*stretch
    high*=stretch
    var center=distance*distance+radius*radius
    var width=2.*distance*radius
    var a=clampf((center-high*high)/width,-1.,.99994)
    var b=clampf((center-low*low)/width,a,1.)
    var x=ray.dot(normal)
    # Ease into the limit. A hard stop at a straight knee shows up
    # as a single-frame hitch as the animal passes an upright shin.
    var ease=minf(.082,.267*(b-a))
    if x>=a+ease and x<=b-ease:return foot+ray*radius
    var c=clampf(x,a,b)
    if ease>.0001:
        if x<a+ease and x>a-ease:c=a+(x-a+ease)*(x-a+ease)/(4.*ease)
        if x>b-ease and x<b+ease:c=b-(b-x+ease)*(b-x+ease)/(4.*ease)
    var radial=ray-x*normal
    # At maximum knee flexion a tiny change of lean used to make
    # a nearly vertical hock snap from a forward bend to a rearward one.
    # Keep the joint on the animal's lateral side through this arc.
    if c<x:
        var out=Vector3(signf(foot.x),.0,.0).slide(normal)
        var spread=(.525+.718*fold)*(1.-smoothstep(.015,.81,radial.length_squared()))
        var misaligned=1.-smoothstep(.0,.73,radial.length())
        var bias=lerpf(.06,.327,misaligned)
        radial+=out*spread*smoothstep(.0,bias,x-c)
    if radial.length_squared()<.0000001:
        radial=Vector3.FORWARD.slide(normal)
        if radial.length_squared()<.0000001:radial=Vector3.UP.slide(normal)
    var out=normal*c+radial.normalized()*sqrt(maxf(.0,1.-c*c))
    return foot+out*radius

# Find the shortest shift of the shoulder or pelvis that leaves a little
# flexion for the stance. Evaluate the unbanked ground plane so neither
# stepping stones nor a sudden camera LOD change kick the spine around.
static func carry(b):
    var frame=b.r
    if b.walking<.001 or b.asleep or b.swimming or b.glide or b.air>.999 or not frame.ground_pairs:return
    var heels=Vector3.ZERO
    var shoulders=Vector3.ZERO
    var near_load=.0
    var far_load=.0
    var motion=(1.-b.air)*(1.-b.browser.weight)*clampf(1.-b.rear_up-b.paw_brace-b.slam_down,.0,1.)
    motion*=smoothstep(.0,.47,b.walking)
    if motion<=.0001:return
    for i in frame.legs.size():
        var leg=frame.legs[i]
        if leg.off or leg.hand:continue
        var c=b.Gait.cycle(frame,i,b.phase,b.walking,b.run)
        var load=1.-smoothstep(.061,.883,c.y)
        if load<=.0001:continue
        var socket:Vector3=b.pose[b.PELVIS if leg.rear else b.CHEST]*leg.hip
        var target=leg.foot+Vector3(leg.side*(.05+.042*b.run)*c.y,
            c.y*clampf((leg.hip.y-leg.foot.y)*.221,.124,.295)*(1.+.274*b.run),c.x)
        if b.balance and b.contact_patch.live:
            target=b.balance.support(b,i,leg,target,c)
        target.y+=b.slope_rise-b.slope_angles.x*target.z+b.slope_angles.y*target.x
        var delta=target-socket
        var distance=delta.length()
        var strain=distance-leg.span*.964
        if strain<=-.071:continue
        # Soften both the transition into support and the transfer from
        # one supporting side to the other.
        if strain<.071:strain=(strain+.071)*(strain+.071)/.284
        var pull=delta*(minf(strain,.434*leg.span)*load/maxf(distance,.02))
        if leg.rear:
            heels.y=minf(heels.y,pull.y)
            heels.x+=pull.x
            heels.z+=pull.z
            near_load+=load
        else:
            shoulders.y=minf(shoulders.y,pull.y)
            shoulders.x+=pull.x
            shoulders.z+=pull.z
            far_load+=load
    if near_load+far_load==.0 and not b.balance:return
    var weights=Vector3(.841*motion,1.046*motion,1.074*motion)
    heels*=weights/Vector3(maxf(1.,near_load),1.,maxf(1.,near_load))
    shoulders*=weights/Vector3(maxf(1.,far_load),1.,maxf(1.,far_load))
    if frame.ground_pairs==1:
        if near_load>.0:shoulders=heels
        else:heels=shoulders
    if b.balance:
        heels=b.balance.rebound(false,heels)
        shoulders=b.balance.rebound(true,shoulders)
    var center=(heels+shoulders)*.5
    var difference=(shoulders-heels).limit_length(.255)*.5
    # A short pair can need the entire torso to lower through a bound.
    center.y=minf(center.y,minf(heels.y,shoulders.y)+absf(difference.y))
    b.pose[b.BODY].origin+=center
    b.pose[b.PELVIS].origin+=center-difference
    b.pose[b.CHEST].origin+=center+difference

# During recovery a swinging foot follows the animal. During stance
# the contact patch owns the entire footprint and cannot be moved here.
static func fold(origin:Vector3,target:Vector3,span:float,lift:float)->Vector3:
    if lift<=.002:return target
    var ray=target-origin
    var distance=ray.length()
    var excess=distance-span*.968
    if excess<=-.029:return target
    if excess<.029:excess=(excess+.029)*(excess+.029)/.116
    return target-ray*(smoothstep(.002,.241,lift)*excess/maxf(.03,distance))
