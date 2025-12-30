extends Node3D
const Sim=preload("res://simulation/simulation.gd")
const Lens=preload("res://world/lens.gd")
const Beast=preload("res://actors/beast.gd")
const Sculpt=preload("res://actors/sculpt.gd")
const Forms=preload("res://simulation/founders.gd")
var parent=Beast.new(false)
var cub=Beast.new(false)
var checks=0
var errors=0
var maximum=.0
var minimum=1.
var closest=1.
var encounters=0
var w:Sim

func check(ok:bool,note:String):
    checks+=1
    if ok:return
    errors+=1
    if errors<=7:push_error("Family lens · "+note)

func uv(cam:Lens,p:Vector3)->Vector2:
    var rel=cam.global_transform.affine_inverse()*p
    var focus=-.5/(rel.z*tan(deg_to_rad(cam.fov)*.5))
    return Vector2(.5+focus*rel.x/1.6,.5-focus*rel.y)

func rig(g:Dictionary):
    for a in [parent,cub]:
        a.r=Sculpt.new().rig_only(g,0)
        a.g=a.r.g
        a.browser.fit(a.r)
        a.pose.resize(Wild.BONE_NAMES.size()+a.r.joint_count)
        a.pose.fill(Transform3D.IDENTITY)

func examine(id:String,at:Vector2,heading:float,hz:int,index:int):
    var o=w.outing
    w.player.pos=at
    w.player.yaw=heading
    w.b.y=Wild.floor_at(at)
    w.b.swim=Wild.soil(at)<-.248
    var dt=1./hz
    var note="%s %d %d @ %.3f "%[id,hz,index,heading]
    o.reset()
    o.index=index
    o.child=o.body(index,at+Wild.dir(heading-.44)*3.14,heading)
    o.stage=o.CALL
    o.gap=3.14
    for j in 2*hz:
        w.clock+=dt
        o.step(w,dt)
        if not o.active:break
    check(o.ready(w),note+"prompt")
    if not o.active:return
    check(o.gap>2.44 and o.gap<5.41,note+"separate bodies "+str(o.gap))
    check(absf(angle_difference(o.child.yaw,Wild.aim(at-o.child.pos)))<.667,note+"faces parent")
    parent.position=Wild.point(at)
    parent.scale=Vector3.ONE*w.scale
    parent.rotation.y=heading
    parent.call_amt=.58
    parent.swimming=w.b.swim
    parent.surface_y=parent.position.y
    parent.animate(w.clock)
    cub.position=Wild.point(o.child.pos)
    cub.scale=Vector3.ONE*o.child.size
    cub.rotation.y=o.child.yaw
    cub.juvenile=Beast.Growth.immaturity(o.child.size)
    cub.swimming=o.child.swim
    cub.surface_y=cub.position.y
    cub.animate(w.clock)
    var focus=Wild.aim(at-o.child.pos)
    var cam=Lens.new()
    add_child(cam)
    for orbit in [0.,-.56,1.31,-2.38,PI]:
        cam.family_orbit=.0
        cam.manual=.0
        w.camera_yaw=wrapf(focus+orbit,-PI,PI)
        w.camera_zoom=1.
        w.camera_pitch=.113
        cam.move(w,parent,dt,true)
        for j in floori(hz*1.38):
            var prior=w.camera_yaw
            cam.move(w,parent,dt)
            var rate=absf(angle_difference(prior,w.camera_yaw))/dt
            maximum=maxf(rate,maximum)
            check(rate<=2.161,note+"turn rate")
        var p=uv(cam,parent.transform*(parent.pose[0]*parent.r.core))
        var y=uv(cam,cub.transform*(cub.pose[0]*cub.r.core))
        var a=uv(cam,parent.transform*(parent.pose[1]*parent.r.head))
        var b=uv(cam,cub.transform*(cub.pose[1]*cub.r.head))
        var zone=Rect2(.069,.139,.862,.693)
        var d=absf(p.x-y.x)
        minimum=minf(minimum,d)
        closest=minf(closest,a.distance_to(b))
        check(zone.has_point(a) and zone.has_point(b),note+"both muzzles "+str(a)+" "+str(b))
        check(zone.has_point(p) and zone.has_point(y),note+"centres in frame "+str(p)+" "+str(y))
        check(d>.194,note+"separate silhouettes "+str(d))
        check(a.distance_to(b)>.068,note+"two faces "+str(a)+" "+str(b))
        encounters+=1
    cam.orbit(w,Vector2(130.,-6.))
    var manual=w.camera_yaw
    cam.move(w,parent,dt)
    check(manual==w.camera_yaw,note+"manual orbit")
    cam.manual=.0
    Wild.settings.reduce_motion=true
    cam.move(w,parent,dt)
    check(manual==w.camera_yaw,note+"reduce motion")
    Wild.settings.reduce_motion=false
    Wild.settings.follow=false
    cam.move(w,parent,dt)
    check(manual==w.camera_yaw,note+"follow off")
    Wild.settings.follow=true
    cam.free()

func _ready():
    if DisplayServer.get_name()=="headless":get_tree().root.min_size=Vector2i(1440,900)
    add_child(parent)
    add_child(cub)
    w=Sim.new()
    w.p.nursery=2
    w.p.finished=true
    w.p.stage=6
    w.p.level=6
    w.p.visits=["den0"]
    w.p.blooms=["grove","ember","tide","star"]
    w.started=true
    w.day=.38
    Wild.settings.follow=true
    Wild.settings.reduce_motion=false
    for id in Forms.KIN:
        w.player.model=Forms.design(id)
        w.refresh_stats()
        rig(w.player.model)
        examine(id,Vector2(1.129, .93),2.462,24,0)
        examine(id,Vector2(-10.208,-13.559),-2.781,60,1)
        examine(id,Vector2(-8.777,23.048),-.349,41,2)
    print(encounters," frames, smallest separation ",minimum," face gap ",closest," max angular speed ",maximum)
    print("Family camera ",checks," checks, ",errors," failures")
    get_tree().quit(1 if errors else 0)

