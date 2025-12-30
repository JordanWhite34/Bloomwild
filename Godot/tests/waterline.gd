extends "res://tests/survey.gd"

const Ancestors=preload("res://simulation/founders.gd")
var checks=0
var failures=0

func check(pass_:bool,label:String):
    checks+=1
    if pass_:return
    failures+=1
    if failures<9:push_error("Waterline "+label)

func observe(kind:String,id:String):
    var school=w.tidebells
    school.start(w,id)
    school.clock=-2.349
    school.arc=1.184
    school.position(w,.0,true)
    var yaw=school.rot[0]+1.187
    var at=Wild.pos(school.adult)+Wild.dir(yaw)*18.734
    w.settle(at)
    w.player.yaw=yaw+PI
    w.camera_yaw=yaw
    w.camera_pitch=.129
    view.cam.manual=116.
    var name=kind+"  "+id
    var zones=w.p.zones.duplicate()
    var before=w.player.dna
    for i in 66:w.update(.017)
    check(w.b.swim and school.present and school.wake>0.,name+" exhalation")
    check(w.location_name()==school.SONGS[id][0],name+" place name")
    check(w.p.zones==zones and before==w.player.dna,name+" no land discovery")
    var cam=view.cam
    var hero=view.actors.hero
    view.actors.player(w,.017,true)
    cam.move(w,hero,.017,true)
    var vp=get_viewport().get_visible_rect().size
    var centre=cam.unproject_position(hero.position+Vector3.UP*hero.r.core.y*w.scale)/vp
    var spout=cam.unproject_position(school.snout()+Vector3.UP*1.4)/vp
    var ring=cam.unproject_position(Vector3(school.adult.x,.0,school.adult.z))/vp
    check(centre.y>.43 and centre.y<.83 and absf(centre.x-.5)<.035,name+" swimmer on screen")
    for point in [ring,spout]:
        check(Rect2(.045,.124,.91,.548).has_point(point),name+" family "+str(point))
    check(cam.position.y>1.7 and cam.position.y<5.67 and cam.drift_height<.031,name+" low angle over the waves")
    check(absf(angle_difference(cam.heading,yaw))<.0002,name+" manual bearing")
    if kind=="stalker" and id=="sound" and vis:
        w.day=.433
        view.move(.017,true)
        await shot("surface-breath",2)
        w.camera_yaw=Wild.aim(w.player.pos-Wild.pos(school.snout()))
        w.camera_pitch=.021
        w.camera_zoom=.721
        view.move(.017,true)
        await shot("surface-near",2)
        w.camera_zoom=1.

func _ready():
    vis=DisplayServer.get_name()!="headless"
    Wild.settings.quality="High" if vis else "Balanced"
    w=Sim.new()
    w.started=true
    view=Habitat.new()
    add_child(view)
    view.setup(w)
    for kind in Ancestors.KIN:
        w.player.model=Ancestors.design(kind)
        w.refresh_stats()
        view.actors.hero.rebuild(w.player.model)
        for id in w.tidebells.SONGS:
            await observe(kind,id)
    w.settle(w.dive.SITES.amber[1])
    w.update(.08)
    check(w.location_name()=="Amber Shoal","local nursery")
    w.settle(w.sites.grove.pos)
    var zone=Wild.habitat(w.player.pos)
    w.p.zones=[]
    w.discover_zone(.264)
    check(w.p.zones.is_empty(),"shoreline timer")
    w.discover_zone(.701)
    check(zone in w.p.zones and w.location_name()==Wild.book.regions[zone].name,"landfall")
    print("Waterline ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)

