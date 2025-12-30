extends RefCounted

# A travelling player can change direction faster than a foot can pivot.
# Keep input, distance and stride on the simulation clock. Distribute
# the turn from the neck to the hips around a weight-bearing foot.
var instant:=-1.
var center:=Vector2.ZERO
var speed:=.0
var yaw:=.0
var rate:=.0
var bank:=.0
var drive:=.0
var settling:=-1.
var dt:=.0
var previous:=Transform3D.IDENTITY
var root:=Transform3D.IDENTITY
var planted:={}
var next:={}
var urgency:=.0
var direction:=Vector2.ZERO
var starting:=false
var memo:={}
var request:=Transform3D.IDENTITY
var stride:=Vector4.ZERO
var size:=.0
var state:=Vector4.ZERO
var condition:=Vector4.ZERO
var repeated:=false
var shoulders:=Vector3.ZERO
var hips:=Vector3.ZERO

func stepping()->bool:
    return speed>=.009 or settling>=.0 and instant-settling<.391

func prepare(a,w,force:bool):
    var body=w.b
    var clock:float=w.clock
    var point:Vector2=w.player.pos
    var facing:float=w.player.yaw
    dt=clock-instant
    starting=false
    repeated=false
    var busy:bool=w.down or w.tailwind.active or w.special.action or body.swim or body.glide
    if force or busy or body.dash>=.001 or body.jump>=.001 or body.air>=.005 or body.bite>.0 or body.eat>.0 or body.rest>.0:
        if a.balance:a.contact_patch.clear()
        a.balance=null
        instant=-1.
        return
    var step:=Vector4(a.phase,a.walking,a.run,a.prowl)
    var load:=Vector4(a.lean,a.guard_amt,a.surface_y,a.air)
    var shape:=Vector4(a.call_amt,a.hurt,a.joy,a.nod)
    var old:bool=a.balance==self and instant>=.0 and absf(a.scale.y-size)<.001
    repeated=old and dt==.0 and request==a.transform and step==stride and state==load and condition==shape
    request=a.transform
    stride=step
    state=load
    condition=shape
    size=a.scale.y
    if not repeated:memo.clear()
    if not old or dt<=.0 and not repeated or dt>.146 or center.distance_to(point)>a.scale.y*1.14:
        rate=.0
        drive=.0
        bank=.0
        settling=-1.
        yaw=facing
        dt=.0
        a.contact_patch.clear()
        a.clearance.contact_time=-1.
        planted.clear()
        next.clear()
        shoulders=Vector3.ZERO
        hips=Vector3.ZERO
        direction=Vector2.ZERO
        urgency=.0
    elif dt>.00001:
        previous=root
        planted=next
        next={}
        var moving:=smoothstep(.018,.19,maxf(speed,body.speed)) if absf(rate)<.04 else 1.
        var delta:=angle_difference(yaw,facing)
        var limit:=minf(8.74,sqrt(183.*absf(delta)))
        var target:=clampf(delta/dt,-limit,limit)
        var turn:=move_toward(rate,target,136.*dt)
        if signf(turn)!=signf(delta):turn=.0
        turn=signf(delta)*minf(absf(turn),absf(target))
        yaw=lerp_angle(facing,wrapf(yaw+turn*dt,-PI,PI),moving)
        rate=turn*moving
        var mass:=1.-exp(-13.3*dt)
        var thrust:=clampf((body.speed-speed)/dt*.043,-1.,1.)
        drive=lerpf(drive,thrust,mass)
        bank=lerpf(bank,clampf(rate*.136,-1.,1.)*smoothstep(.067,2.32,body.speed),mass)
        direction=(point-center).rotated(yaw)/(dt*a.scale.y)
        urgency=smoothstep(.67,7.03,absf(rate))
        starting=speed<.05 and body.speed>.05
        if body.speed>.28 or body.speed>speed:settling=-1.
        elif settling<.0 and speed>body.speed:settling=clock
    instant=clock
    center=point
    speed=body.speed
    a.balance=self
    a.rotation.y=yaw
    root=a.transform
    a.glance+=clampf(.19*angle_difference(yaw,facing)+.127*bank,-.344,.344)

func arc(at:Vector3,reach:float)->Vector2:
    if urgency<=.0:return Vector2(.0,reach)
    var path:=direction+rate*Vector2(at.z,-at.x)
    return Vector2(.0,reach).lerp(path.normalized()*.45*reach,urgency)

# A paw can slide across a full stride in a pivot before its normal
# swing. Carry the body on the opposing pair during a corrective step.
func shift(patch,b,key:int,pt:Vector3,phase:float,lift:float,reach:float,side:int,rest:Vector3)->Vector4:
    if memo.has(key):
        var cached:Vector4=memo[key]
        cached.y+=pt.y
        return cached
    var chosen=plant(patch,b,key,pt,phase,lift,reach,side,rest)
    memo[key]=Vector4(chosen.x,chosen.y-pt.y,chosen.z,chosen.w)
    return chosen

func plant(patch,b,key:int,pt:Vector3,phase:float,lift:float,reach:float,side:int,rest:Vector3)->Vector4:
    var h:=lift/maxf(.073,b.walking)
    var stopping:=settling>=.0
    if stopping:h*=smoothstep(.0,.349,b.walking)
    var lock:Dictionary=patch.contacts.get(key,{})
    var low:=pt.y-rest.y<.028
    if lock and absf(angle_difference(lock.phase,phase))>2.193:lock={}
    if h>=.39 and not low:
        patch.contacts.erase(key)
        planted.erase(key)
        return Vector4(pt.x,pt.y,pt.z,.0)
    var current:Vector3=patch.root*pt
    if not lock:
        if h>.038 and not low:
            patch.contacts.erase(key)
            planted.erase(key)
            return Vector4(pt.x,pt.y,pt.z,.0)
        lock={"at":current,"yaw":yaw,"phase":phase,"span":1.}
        if starting:
            lock.at=previous*rest
            lock.yaw=previous.basis.get_euler().y
        patch.contacts[key]=lock
    lock.phase=phase
    var joint:Vector3=patch.local*lock.at
    var shift:=Wild.pos(joint-pt)
    var gap:=shift.length()
    var twist:=angle_difference(yaw,lock.yaw)
    var room:=clampf(reach*.392,.211,.649)
    var ahead:=(side*(signf(rate) if rate!=.0 else 1.)>0.)==(rest.z>0.)
    var settle:=stopping and instant-settling>(.126 if ahead else .016)
    var companion:bool=planted.size()>int(planted.has(key)) or next.size()>0
    var edge:=lerpf(.832,.298 if ahead else .748,urgency)
    var limit:=lerpf(.57,.15 if ahead else .405,urgency)
    var urgent:=gap>room*1.64 or absf(twist)>.967 or joint.x*side<.116 and rest.x*side>.225
    var stepping:bool=gap>room*edge or absf(twist)>limit or settle and gap>.012 and not lock.get("landed",false)
    if not lock.has("start") and (urgent or stepping and companion):
        lock.start=instant-dt*.43
        lock.duration=lerpf(.127,.071,urgency)
        lock.height=minf(.251*room,clampf(.293*gap,.041,.13))
    var hop:=.0
    if lock.has("start"):
        var p:=clampf((instant-lock.start)/lock.duration,.0,1.)
        lock.span=1.-smoothstep(.051,.937,p)
        hop=lock.height*pow(maxf(.0,sin(PI*p)),.83)
        if settle:
            pt.x=lerpf(rest.x,pt.x,lock.span)
            pt.z=lerpf(rest.z,pt.z,lock.span)
        if p>=.933:
            patch.contacts[key]={"at":patch.root*pt,"yaw":yaw,"phase":phase,"span":1.,"landed":settle}
    var weight:float=lock.span*(1.-smoothstep(.015,.079,pt.y-rest.y))
    pt.x+=shift.x*weight
    if side!=0 and rest.x*side>.138:pt.x=side*maxf(.047,pt.x*side)
    pt.z+=shift.y*weight
    pt.y+=hop*(1.-h)
    if pt.y-rest.y<.018 and not patch.contacts[key].has("start"):next[key]=true
    else:planted.erase(key)
    return Vector4(pt.x,pt.y,pt.z,weight*clampf(twist,-.514,.514))

func support(b,i:int,leg:Dictionary,target:Vector3,c:Vector4)->Vector3:
    if urgency>.0:
        var tilt:=arc(leg.foot,c.x)
        target.x+=tilt.x
        target.z=leg.foot.z+tilt.y
    var placed:=shift(b.contact_patch,b,b.TOE+i,target,c.w,c.y,leg.hip.y-leg.foot.y,leg.side,leg.foot)
    return Vector3(placed.x,placed.y,placed.z)

# Releasing a loaded joint cannot raise the whole spine in a frame.
# Keep the downward response immediate and limit the spring back.
func rebound(fore:bool,shift:Vector3)->Vector3:
    var prior:=shoulders if fore else hips
    if repeated:return prior
    if dt>.0 and urgency>.02:
        var vertical:=minf(shift.y,prior.y+2.73*dt)
        shift=prior.move_toward(shift,5.21*dt)
        shift.y=vertical
    if fore:shoulders=shift
    else:hips=shift
    return shift
