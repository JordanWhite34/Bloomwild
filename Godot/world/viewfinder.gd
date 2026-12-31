extends RefCounted
# Only sample the posed meshes and fish submitted to the current camera.
# The simulation stays frozen while the photographer composes the frame.
const Studies=preload("res://simulation/studies.gd")
var cam:Camera3D
var eye:Vector3
var aspect:Vector2
var garden
var factor=1.
var choices:Array=[]
var subjects:Array=[]
var best={}
var requested=""
var hidden_by=[]
const MOTH_SPAN=.31
const MOTH_REACH=.92
const CLEAR_OF_SEA=1.3
const BEHIND=-.17

func clear_ray(to:Vector3,underwater=false,own=null)->bool:
    var delta=to-eye
    var length=delta.length()
    if length<.36 or length>79.:return false
    var steps=ceili(length/.36)
    var stride=delta/steps
    for i in range(1,steps):
        var p=eye+stride*i
        var flat=Wild.pos(p)
        if Wild.soil(flat)>p.y+.035:return false
        if not underwater and p.y<-.08:return false
        if p.y>0 and (Wild.resolve(flat,-.11,p.y)-flat).length_squared()>.005:return false
    for other in hidden_by:
        if own==other.owner:continue
        var t=clampf((other.center-eye).dot(delta)/(length*length),0.,1.)
        if t<.03 or t>.95:continue
        if (eye+delta*t).distance_squared_to(other.center)<other.radius2:return false
    return garden.trace_foliage(eye,to)

func screen(p:Vector3)->Vector2:
    if cam.is_position_behind(p):return Vector2.INF
    return cam.unproject_position(p)/aspect

func projected(p:Vector3,scale:float)->float:
    return scale*factor/maxf(.001,cam.basis.z.dot(eye-p))

func add_blocker(body):
    if not body.visible:return
    var center=body.transform*(body.pose[0]*body.r.core)
    var chest=body.transform*(body.pose[30]*(body.r.core+Vector3.BACK*body.r.half*.48))
    var head=body.transform*(body.pose[1]*body.r.head)
    var flank=body.scale.x*minf(body.r.width,body.r.depth)*.94
    if flank<.066:return
    hidden_by.append({"owner":body,"center":center,"radius2":pow(flank,2)})
    hidden_by.append({"owner":body,"center":chest,"radius2":pow(flank*.84,2)})
    hidden_by.append({"owner":body,"center":head,"radius2":pow(.266*body.scale.x*body.r.size,2)})

# A leaf can cover the precise midpoint of an otherwise visible animal.
# If the centre ray is blocked, require a visible patch on two sides.
func clear_patch(p:Vector3,radius:float,under:bool,body)->bool:
    if clear_ray(p,under,body):return true
    var open=0
    var x=cam.basis.x*radius
    var y=cam.basis.y*radius
    for offset in [y,-y,x,-x]:
        if clear_ray(p+offset,under,body):
            open+=1
            if open==2:return true
    return false

func frame(body,sp:String,under:bool=false)->Dictionary:
    if not body.visible or not body.body.visible:return {}
    var center=body.transform*(body.pose[0]*body.r.core)
    var head=body.transform*(body.pose[1]*body.r.head)
    var mid=center.lerp(head,.377)
    var uv=screen(mid)
    if not Rect2(.021,.03,.958,.94).has_point(uv):return {}
    var scale=body.scale.x*clampf(.49*body.r.size+.51*body.r.core.y,.664,1.667)
    var height=projected(mid,scale)
    if height<.021 or height>1.14:return {}
    var radius=clampf(scale*.113,.024,.315)
    if not clear_patch(mid,radius,under,body):return {}
    var score=(uv-Vector2(.5,.5)).length()-.37*minf(height,.37)
    var margin=clampf(height*.21,.041,.123)
    var border=Vector2(margin/aspect.aspect(),margin)
    var full=Rect2(border,Vector2.ONE-border*2.)
    var in_frame=height>.051 and height<.58 and full.has_point(screen(head)) and full.has_point(screen(center)) and clear_patch(head,radius*.712,under,body) and clear_patch(center,radius,under,body)
    var row={"subject":sp,"at":mid,"score":score,"ready":in_frame,"size":scale,"uv":uv}
    subjects.append(row)
    return row

func offer(id:String,row:Dictionary):
    if not row or not row.ready:return
    if id in best and best[id].score<=row.score:return
    var entry=row.duplicate()
    entry.id=id
    best[id]=entry

func fish(shoals):
    if shoals.veilrays.is_empty() or -cam.basis.z.y>-.177:return
    var scope=Rect2(.027,.039,.946,.922)
    var fry=[]
    for p in shoals.opalfins:
        if scope.has_point(screen(p)) and projected(p,.34)>.008 and clear_ray(p,true):fry.append(p)
    for p in shoals.veilrays:
        var uv=screen(p)
        if not scope.has_point(uv) or projected(p,1.)<.033 or not clear_ray(p,true):continue
        var partners=0
        for q in fry:
            if q.distance_squared_to(p)<33.64:partners+=1
        var row={"subject":"veilray","at":p,"ready":partners>=2 and projected(p,1.)>.068,"score":uv.distance_to(Vector2(.5,.5))-.047,"size":.91,"uv":uv}
        subjects.append(row)
        offer("shoal",row)

# A bird at the edge of the shot can count toward the other studies, but
# company needs two separate animals, each large enough to recognize.
func pair_up(a:Dictionary,b:Dictionary,id:String)->Dictionary:
    var pair=a.duplicate()
    pair.subject=id
    pair.at=a.at.lerp(b.at,.5)
    pair.uv=a.uv.lerp(b.uv,.5)
    pair.size=maxf(maxf(a.size,b.size),.43*a.at.distance_to(b.at))
    pair.ready=a.ready and b.ready
    return pair

func company(w,row:Dictionary,wing:Array):
    if row and wing.size()<2 and w.sky.company.size()==2 and not w.sky.answering:wing.append(row)

# Use the light chosen by the simulation. Relighting the photograph must
# neither hide a visitor nor bring one to an unlit tail.
func visitor(swarm):
    if not swarm or not swarm.guest or not swarm.beacon:return
    var moth=swarm.guest
    var light:Vector3=swarm.beacon.focus
    if not light.is_finite() or not swarm.beacon.invitation:return
    var gap=moth.pos.distance_to(light)
    if gap>swarm.beacon.radius+MOTH_REACH:return
    var span=MOTH_SPAN*moth.size
    var uv=screen(moth.pos)
    var lamp=screen(light)
    var scope=Rect2(.041,.05,.918,.9)
    var height=projected(moth.pos,span)
    if not scope.has_point(uv) or height<.012 or not clear_ray(moth.pos):return
    var middle=moth.pos.lerp(light,.42)
    var row={"subject":"moth","at":middle,"score":screen(middle).distance_to(Vector2(.5,.5))-.37*minf(height,.37),
        "ready":height>.034 and height<.71 and scope.has_point(lamp) and clear_ray(light),"size":maxf(span,gap*.87),"uv":uv}
    subjects.append(row)
    offer("moth",row)

func moments(view,w,wing:Array):
    if wing.size()==2:
        var pair=pair_up(wing[0],wing[1],"wingmates")
        subjects.append(pair)
        offer("wingmates",pair)
    if "crossing" in view and view.crossing.beast and w.epic.present:
        var giant=view.crossing.beast
        var row=frame(giant,"roar")
        # The jaw opens and closes inside this stage.
        # From behind, its shoulders and scutes hide the head.
        if row and w.epic.stage=="bellow" and giant.call_amt>.31:
            var toward=Wild.pos(eye-row.at).normalized()
            if toward.dot(Wild.dir(w.epic.yaw))>BEHIND:offer("roar",row)
    if "deepbells" in view and view.deepbells and view.deepbells.visible and view.deepbells.actors:
        var air=w.tidebells.breach
        var row=frame(view.deepbells.actors[0],"breach")
        if air.active and air.age>air.OUT and air.age<air.ENTRY and w.tidebells.adult.y>CLEAR_OF_SEA:offer("breach",row)
    if "signs" in view and view.signs:visitor(view.signs.pollinators)

func scan(view,w)->Array:
    subjects.clear()
    best.clear()
    choices.clear()
    hidden_by.clear()
    cam=view.cam
    garden=view.garden
    eye=cam.global_position
    aspect=cam.get_viewport().get_visible_rect().size
    if aspect.x<1 or aspect.y<1:return []
    factor=.5/tan(deg_to_rad(cam.fov*.5))
    if cam.keep_aspect==Camera3D.KEEP_WIDTH:factor*=aspect.aspect()
    var actors=view.actors
    add_blocker(actors.hero)
    for a in actors.visible_animals:
        if a.mode!="dead":add_blocker(actors.models[a.id].beast)
    for b in actors.family:add_blocker(b)
    if "crossing" in view and view.crossing.beast:add_blocker(view.crossing.beast)
    if "deepbells" in view and view.deepbells and view.deepbells.visible:
        for b in view.deepbells.actors:add_blocker(b)
    var wing=[]
    if "skyflocks" in view:
        for rider in view.skyflocks.airborne:add_blocker(rider.beast)
        for rider in view.skyflocks.airborne:
            var image=frame(rider.beast,rider.kind)
            if image:
                offer("portrait",image)
                if rider.kind=="zephyr":offer("flight",image)
                if w.sky.company.any(func(a):return a.id==rider.id):company(w,image,wing)
    var playmates={}
    for a in actors.visible_animals:
        if a.mode=="dead":continue
        var beast=actors.models[a.id].beast
        var q=frame(beast,a.kind)
        if not q:continue
        if not a.ally and a.role in ["wild","young"]:offer("portrait",q)
        if a.role in ["giant","rogue"]:offer(a.role,q)
        if a.mode=="soar" and a.kind=="zephyr" and a.y-a.ground>.91:offer("flight",q)
        if a.mode in ["guard","cover"]:offer("defense",q)
        if a.mode=="play" and a.role=="young" and q.ready:
            if a.den in playmates:
                var one=playmates[a.den]
                var pair=q.duplicate()
                pair.at=q.at.lerp(one.at,.5)
                pair.uv=q.uv.lerp(one.uv,.5)
                pair.size=maxf(q.size,.43*one.at.distance_to(q.at))
                offer("play",pair)
            else:playmates[a.den]=q
    for cub in actors.family:offer("home",frame(cub,"yearling"))
    fish(view.shoals)
    moments(view,w,wing)
    for key in best:
        var q=best[key]
        var scored=key in Studies.ledger(w.p,key)
        # A study opened from the field guide leads, even for a new print.
        q.priority=(0. if scored else -5.)+(-9. if key==requested else 0.)+q.score+(.81 if key=="portrait" else 0.)
        choices.append(q)
    choices.sort_custom(func(a,b):return a.priority<b.priority)
    subjects.sort_custom(func(a,b):return a.score<b.score)
    return choices

func focus(view,selected:Dictionary={}):
    if not subjects and not choices:return
    var row=selected
    if not row and requested:
        # Focus on the moment the player came for before it is ready.
        for q in subjects:
            if q.subject==requested:
                row=q
                break
    if not row:row=choices.front() if choices else subjects.front()
    var lens=view.cam
    var delta=eye-row.at
    var distance=maxf(.7,delta.length())
    lens.photo_yaw=Wild.aim(Wild.pos(delta))
    lens.photo_pitch=clampf(asin(delta.y/distance),-1.161,1.512)
    var wanted=clampf(row.size*factor*(8.42 if row.subject=="veilray" else 9.48 if row.subject=="zephyr" else 5.92),1.79,44.)
    lens.photo_dist=clampf(wanted,maxf(1.7,distance*.21),maxf(3.,distance*1.81))
    lens.frame_point=row.at

