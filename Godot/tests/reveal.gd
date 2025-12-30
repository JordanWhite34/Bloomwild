extends Node3D
# Measure the full 3D warning, independent of rendering back end.
const Sim=preload("res://simulation/simulation.gd")
const Lens=preload("res://world/lens.gd")
const Beast=preload("res://actors/beast.gd")
const Pose=preload("res://simulation/epic_pose.gd")
const Sculpt=preload("res://actors/sculpt.gd")
const Stampede=preload("res://world/stampede.gd")
const Climate=preload("res://world/climate.gd")
var checks=0
var errors=0
var hero=Beast.new(false)
var sky=Climate.new()

func check(condition:bool,msg:String):
    checks+=1
    if condition:return
    errors+=1
    push_error("Longwater reveal • "+msg)

func uv(cam:Lens,p:Vector3)->Vector2:
    var local=cam.global_transform.affine_inverse()*p
    if local.z>=.0:return Vector2(-2.,-2.)
    var focus=-.5/(local.z*tan(deg_to_rad(cam.fov)*.5))
    return Vector2(.5+focus*local.x/1.6,.5-focus*local.y)

func frame(offset:Vector2,rate:int,report=false):
    var w=Sim.new()
    w.started=true
    w.p.level=2
    w.p.stage=1
    w.settle(w.epic.BANK+offset)
    w.camera_pitch=.0
    w.camera_zoom=1.
    hero.position=Wild.point(w.player.pos)
    var e=w.epic
    var label=str(offset)+" "+str(rate)+" Hz "
    var cam=Lens.new()
    add_child(cam)
    var marks=Stampede.new()
    add_child(marks)
    marks.setup(sky)
    w.act("sense")
    w.act("use")
    check(e.present,label+"entry allowed")
    if not e.present:
        cam.free();marks.free()
        return
    cam.face(w,e.FORD,2.71)
    var dt=1./rate
    var braced=false
    var raised=-1000.
    var pose=e.anatomy.sample(w,e)
    add_child(pose)
    var previous=cam.eye
    var max_delta=.0
    for i in 11*rate:
        w.update(dt)
        cam.move(w,hero,dt)
        if e.stage!="bellow":continue
        if i>rate*7:max_delta=maxf(max_delta,cam.eye.distance_to(previous))
        previous=cam.eye
        Pose.shape(w,e,pose)
        pose.animate(w.clock*.707)
        if not braced:
            for sole in Pose.impact_pads(pose):
                if sole.bone==23:raised=maxf(raised,sole.pad.origin.y)
        marks.step(dt,pose)
        if e.elapsed>=.645 and not braced:
            marks.brace(pose,e.elapsed-.645)
            braced=true
        if e.elapsed<.935:continue
        var press:Dictionary={}
        for hit in marks.trail:
            if hit.force>.891:
                check(press.is_empty(),label+"only one impact")
                press=hit
        check(braced and press!=null and not press.is_empty(),label+"front paw landed")
        var mouth=uv(cam,Pose.mouth(pose))
        var splash=uv(cam,press.transform.origin) if not press.is_empty() else Vector2.ZERO
        var brow=uv(cam,hero.position+Vector3.UP*1.5)
        hero.rotation.y=w.player.yaw
        hero.scale=Vector3.ONE*w.scale
        hero.glance=w.b.look
        hero.animate(w.clock)
        var tip=uv(cam,hero.transform*(hero.pose[Beast.HEAD]*(hero.r.head+Vector3(.137,.93,.15))))
        var muzzle=uv(cam,Pose.mouth(hero))
        var throat=uv(cam,pose.transform*(pose.pose[Beast.HEAD]*pose.r.head))
        var danger=Rect2(.09,.04,.861,.741)
        check(danger.has_point(mouth),label+"mouth in frame "+str(mouth))
        check(Rect2(.015,.204,.708,.786).has_point(brow),label+"player in frame "+str(brow))
        if report:print(label," tip ",tip," muzzle ",muzzle," mouth ",mouth," skull ",throat," chest ",brow," brace ",splash," eye ",cam.eye)
        if offset==Vector2.ZERO:
            check(not press.is_empty() and press.wet,label+"right paw in water")
            check(Rect2(.18,.331,.787,.63).has_point(splash),label+"wet landing in frame")
            if not press.is_empty():
                check(raised-press.transform.origin.y>.95,label+"lift before contact")
                check(press.age>=.28 and press.age<.37,label+"spray timed")
                var contact=press.transform.origin
                var water=marks.shoreline(Wild.pos(contact))
                check(water>Wild.soil(Wild.pos(contact))+.012 and absf(contact.y-water)<.008,label+"in channel")
        check(max_delta*rate<16.,label+"smooth reveal")
        break
    check(braced,label+"strike taken")
    cam.orbit(w,Vector2(140.,-7.))
    var override_yaw=w.camera_yaw
    cam.move(w,hero,dt)
    check(absf(override_yaw-w.camera_yaw)<.0001,label+"keeps manual heading")
    pose.free()
    marks.free()
    cam.free()

func _ready():
    if DisplayServer.get_name()=="headless":get_tree().root.min_size=Vector2i(1440,900)
    Wild.settings.follow=true
    Wild.settings.reduce_motion=false
    add_child(sky)
    sky.setup()
    add_child(hero)
    hero.r=Sculpt.new().rig_only(Wild.book.base,0)
    hero.g=hero.r.g
    hero.browser.fit(hero.r)
    for i in hero.r.joint_count:hero.pose.append(Transform3D.IDENTITY)
    for rate in [17,30,60]:frame(Vector2.ZERO,rate,true)
    for i in 6:frame(Vector2.RIGHT.rotated(i*TAU/6.)*2.841,30,true)
    for id in Founders.KIN:
        stone(id)
    print("Longwater framing ",checks," checks, ",errors," failures")
    get_tree().quit(1 if errors else 0)


const Founders=preload("res://simulation/founders.gd")
# Repeat the first return call with each unmodified body. Use the live
# player movement and the real animated beak to follow the entire windup.
func stone(id:String):
    var w=Sim.new()
    w.started=true
    w.p.level=2
    w.p.stage=1
    w.player.model=Founders.design(id)
    w.refresh_stats()
    var e=w.epic
    w.settle(e.BANK)
    w.player.health=w.health_max
    w.player.fruits=1
    w.b.immunity=.0
    w.b.safe=.0
    w.b.peace=.0
    w.act("use")
    check(e.present,id+" at Longwater")
    if not e.present:return
    var cam=Lens.new()
    add_child(cam)
    cam.face(w,e.FORD,2.71)
    var model=Beast.new(false)
    model.r=Sculpt.new().rig_only(w.player.model,0)
    model.g=model.r.g
    var colossus=e.anatomy.sample(w,e)
    var dt=1./30.
    var low=1.
    var high=.0
    var low_hero=.0
    var low_road=.0
    var near=100.
    var projected=.0
    var swing=.0
    var before=Vector3.INF
    var previous=Vector2.INF
    var turns=0
    var time=-1.
    var reacted=false
    var dash=false
    var tell=""
    var travel=.0
    var stage=""
    var asked=false
    var last=""
    var healthy=true
    for frame_no in 1090:
        if stage!=e.stage:
            stage=e.stage
            if stage in ["rear","inhale"]:
                time=-1.
                reacted=false
                tell=""
        if not e.hit and e.stage in ["rear","slam","inhale","sweep"] and e.urgent:
            if time<0.:
                time=frame_no*dt
                tell=e.warning
            if not reacted and frame_no*dt-time>=.26:
                dash=e.stage=="sweep"
                w.press_movement("dash" if dash else "jump",Vector2.RIGHT)
                reacted=true
            if reacted and "now" in e.warning and e.warning!=tell:asked=true
        if stage=="rest" and e.elapsed>=1.15:
            w.act("sing" if e.notes==0 else "offer")
        w.update(dt)
        model.position=Wild.point(w.player.pos)
        model.position.y=w.b.y
        cam.move(w,model,dt)
        healthy=healthy and w.player.health==w.health_max
        w.events.clear()
        if e.stage=="calm":break
        if e.stage!="inhale" and e.stage!="sweep":continue
        Pose.shape(w,e,colossus)
        colossus.animate(w.clock*.707)
        var tip=Pose.mouth(colossus)
        var jaw=uv(cam,tip)
        var head=uv(cam,colossus.transform*(colossus.pose[Beast.HEAD]*colossus.r.head))
        if previous.is_finite():
            projected=maxf(projected,previous.distance_to(jaw))
            swing=maxf(swing,tip.distance_to(before))
        if last=="inhale" and e.stage=="sweep":
            travel=tip.distance_to(before)
            var gap=(e.threat-Wild.pos(tip)).dot(Wild.dir(e.yaw))
            var height=tip.y-Wild.floor_at(e.threat)
            check(gap>1. and height>1.,id+" throw clears the beak")
            print("Release ",id," forward ",gap," m at ",tip)
        last=e.stage
        previous=jaw
        before=tip
        near=minf(near,cam.eye.distance_to(tip))
        low=minf(low,minf(jaw.y,head.y))
        high=maxf(high,maxf(jaw.y,head.y))
        low_hero=maxf(low_hero,uv(cam,model.position).y)
        low_road=maxf(low_road,uv(cam,Wild.point(e.threat)).y)
        turns+=1
    print("Stone ",id," near %.2f m  mouth y %.3f–%.3f  ground %.3f  feet %.3f  largest step %.3f m / %.3f frame  release %.3f m"%[near,low,high,low_road,low_hero,swing,projected,travel])
    check(e.stage=="calm" and dash and healthy,id+" complete reply after delay")
    check(not asked,id+" no conflicting move on a successful dodge")
    check(turns>=100 and low>.107 and high<.93,id+" head in frame throughout windup")
    check(low_hero<.92 and low_road<.955,id+" landing area in view")
    check(travel<.318 and projected<.126,id+" continuous release")
    colossus.free()
    model.free()
    cam.free()

