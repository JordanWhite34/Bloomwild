extends Node
const World=preload("res://simulation/simulation.gd")
const Archive=preload("res://simulation/archive.gd")
const Herd=preload("res://simulation/migration.gd")
const Shelters=preload("res://simulation/shelters.gd")
var errors=0
var checks=0

func check(result:bool,msg:String):
    checks+=1
    if not result:
        errors+=1
        push_error("Migration "+msg)

func visit(w,band:int):
    var r=w.ranges
    var f=r.flocks[band]
    var lane=Herd.LANES[band]
    var a=r.point(f.path[-1])
    var nearest=INF
    var along=.0
    var found=.0
    for i in f.path.size():
        a=r.point(f.path[i])
        var b=r.point(f.path[(i+1)%f.path.size()])
        var at=Geometry2D.get_closest_point_to_segment(lane[0],a,b)
        if at.distance_squared_to(lane[0])<nearest:
            nearest=at.distance_squared_to(lane[0])
            found=along+a.distance_to(at)
        along+=a.distance_to(b)
    w.p.elapsed=fposmod(found-f.start,f.length)/f.rate
    r.migrate_time=w.p.elapsed
    w.started=true
    w.p.stage=3
    w.p.level=4
    w.refresh_stats()
    w.refresh_goals()
    w.day=.5
    r.position_flocks(w,.0,true)
    var dir=(lane.back()-f.mid).normalized()
    w.settle(f.mid-dir*7.)
    w.player.yaw=Wild.aim(dir)
    w.player.stamina=26.
    w.events=[]
    return f

func survey():
    var w=World.new()
    for band in Herd.LANES:
        var f=visit(w,band)
        var lane=Herd.LANES[band]
        var name="band "+str(band)
        check(not Herd.plant(w,band).is_empty(),name+" edible plant")
        check(f.mid.distance_squared_to(lane[0])<324.,name+" reachable grazing point")
        var path=true
        for i in range(1,lane.size()):
            var a=lane[i-1]
            var b=lane[i]
            var n=ceili(a.distance_to(b)*3.)
            var prev=Wild.soil(a)
            for j in n:
                var point=a.lerp(b,(j+1.)/n)
                var y=Wild.soil(point)
                if y<.1 or absf(y-prev)>.251 or Wild.resolve(point,.91,y+.16).distance_to(point)>.02:path=false
                prev=y
        check(path,name+" footing and trunk clearance")
        w.b.sprint=true
        w.b.speed=6.
        w.ranges.position_flocks(w,.25)
        check(not f.trip.is_empty(),name+" departure")
        if not f.trip:continue
        var start=f.trip.path[0]
        for i in 103:
            if not f.trip or f.trip.feed>.0:break
            w.ranges.position_flocks(w,.25)
        check(f.mid.distance_squared_to(lane.back())<.01 and f.mood=="graze",name+" reached plant")
        for i in 230:
            if not f.trip:break
            w.ranges.position_flocks(w,.25)
        check(not f.trip and f.mid.distance_to(start)<.01 and f.rest>0.,name+" rejoined original path")

func guards():
    var w=World.new()
    var f=visit(w,15)
    var r=w.ranges
    var fruit=Herd.plant(w,15)
    w.b.sprint=true
    w.b.speed=6.
    w.p.stage=1
    r.position_flocks(w,.25)
    check(not f.trip,"early game")
    w.p.stage=3
    w.trial={"site":"tide"}
    r.position_flocks(w,.25)
    check(not f.trip,"trial")
    w.trial={}
    r.job={"type":"pace"}
    r.position_flocks(w,.25)
    check(not f.trip,"nest activity")
    r.job={}
    w.battle=2.
    r.position_flocks(w,.25)
    check(not f.trip,"combat")
    w.battle=.0
    w.waypoint={"actor_id":f.units[0]}
    r.position_flocks(w,.25)
    check(not f.trip,"tracking")
    w.waypoint={}
    w.contact_call.quiet_until=1.
    r.position_flocks(w,.25)
    check(not f.trip,"contact call")
    w.contact_call.quiet_until=.0
    r.offer={"id":"den5"}
    r.position_flocks(w,.25)
    check(not f.trip,"invitation")
    r.offer={}
    fruit.timer=30.
    r.position_flocks(w,.25)
    check(not f.trip,"harvested")
    fruit.timer=.0
    w.orders.scouting=true
    r.position_flocks(w,.25)
    check(not f.trip,"scouting")
    w.orders.scouting=false
    for i in f.units.size()-1:w.actors[f.units[i]].ally=true
    r.position_flocks(w,.25)
    check(not f.trip,"recruited")
    for id in f.units:w.actors[id].ally=false
    w.player.yaw+=PI
    r.position_flocks(w,.25)
    check(not f.trip,"other direction")
    w.player.yaw-=PI
    r.position_flocks(w,.25)
    check(not f.trip.is_empty(),"regular sprint")
    if not f.trip:return
    for i in 9:r.position_flocks(w,.25)
    check(r.migration.joined==-1,"membership requires physical runners")
    w.settle(f.mid)
    w.act("dash")
    check(f.flee_time>.0 and f.trip.back and r.migration.joined<0,"dash scatters herd")
    var old=w.player.stamina
    Shelters.passage_of_time(w,63.)
    check(not f.trip and f.flee_time<=.0 and r.migration.joined<0 and w.player.stamina==old,"shelter travel")

func roundtrip(w,band:int):
    var raw=JSON.parse_string(JSON.stringify(Archive.pack(w)))
    var resumed=Archive.unpack(raw)
    var former=w.ranges.flocks[band]
    var f=resumed.ranges.flocks[band]
    check(f.mid.distance_to(former.mid)<.06 and f.mood==former.mood,"save restores current phase")
    check(not f.trip.is_empty() and absf(f.trip.along-former.trip.along)<.01,"save restores progress")
    check(resumed.ranges.migration.joined==-1,"save never grants a sprint")
    for id in f.units:
        if w.actors[id].pos.distance_to(w.player.pos)<31.:
            check(resumed.actors[id].pos.distance_to(w.actors[id].pos)<.4,"save restores nearby "+id)
    return resumed

func run_along():
    var w=World.new()
    var f=visit(w,15)
    var spot=Herd.plant(w,15)
    var distance=w.p.distance
    var calls=0
    var with_herd=.0
    var peak=26.
    var max_step=.0
    var fed={}
    var restored=false
    # First stand and watch. When the mature animal calls, run after them
    # by the usual navigation input. Keep the plant and leave it available.
    for i in 730:
        var where={}
        for id in f.units:where[id]=w.actors[id].pos
        w.update(.05,Vector2.ZERO,not f.trip.is_empty())
        for id in f.units:
            var a=w.actors[id]
            if a.mode=="graze" and a.pos.distance_squared_to(spot.pos)<25.:fed[id]=true
            max_step=maxf(max_step,where[id].distance_to(a.pos))
        for event in w.events:
            if event.event=="cry" and event.get("owner_id") in f.units:
                calls+=1
                w.player.stamina=26.
                w.approach(spot.pos)
        w.events=[]
        if w.ranges.migration.joined==15:
            with_herd+=.05
            peak=maxf(peak,w.player.stamina)
        if not restored and with_herd>=2.:
            roundtrip(w,15)
            var herd=w.ranges.migration
            var held=w.player.stamina
            w.player.yaw+=PI
            herd.breathe(w,.1)
            check(herd.joined<0 and w.player.stamina==held,"turning away")
            w.player.yaw-=PI
            herd.joined=15
            for j in f.units.size()-1:w.actors[f.units[j]].ally=true
            herd.breathe(w,.1)
            check(herd.joined<0 and w.player.stamina==held,"one remaining runner")
            for id in f.units:w.actors[id].ally=false
            restored=true
        if f.mood=="graze" and fed.size()==f.units.size():break
    check(calls==1,"mature departure call")
    check(with_herd>8. and peak>65. and w.p.distance-distance>90.,"joined run")
    check(max_step<.72,"no sudden displacement")
    check(fed.size()>=3 and spot.timer<=.0,"individuals graze without consuming pickup")
    check(not w.ranges.job and w.ranges.migration.joined<0,"no task or reward to turn in")
    if not f.trip:return
    var g=roundtrip(w,15)
    var patch=Herd.plant(g,15)
    patch.timer=30.
    var r=g.ranges
    var herd=r.flocks[15]
    for i in 14:r.position_flocks(g,.25)
    check(herd.mood=="return","harvest ended browsing")
    roundtrip(g,15)
    var saved=Archive.pack(w)
    saved.herds={"15":[null,INF,"wrong",[],{},"bad",null],"16":[],"17":"wrong"}
    var safe=Archive.unpack(saved)
    check(safe!=null and safe.ranges.flocks[15].mid.is_finite(),"invalid data")
    saved.erase("herds")
    safe=Archive.unpack(saved)
    check(safe!=null and not safe.ranges.flocks[15].trip,"old archive")

func interruption():
    # Put a mature hunter within sight of one of the runners. Only the
    # existing perception check can start the pursuit and raise the alarm.
    var w=World.new()
    var f=visit(w,15)
    var r=w.ranges
    w.b.sprint=true
    w.b.speed=6.
    for i in 18:r.position_flocks(w,.25)
    var m=w.actors[f.units[0]]
    m.pos=f.mid
    m.mode="migrating"
    var hunter={}
    for a in w.animals:
        if a.role=="wild" and w.fauna[a.kind].temper=="hunter":
            hunter=a
            break
    check(not hunter.is_empty() and not f.trip.is_empty(),"predator and herd available")
    if not hunter or not f.trip:return
    w.settle(f.mid-Vector2.RIGHT*10.)
    hunter.home=f.mid+Vector2.RIGHT*2.
    hunter.pos=hunter.home
    hunter.mode="idle"
    hunter.prey=""
    hunter.delay=.0
    w.awake=[m]
    w.cells={Vector2i((m.pos/w.CELL_WIDTH).floor()):[0]}
    r.migration.joined=15
    for i in 80:
        if hunter.prey:break
        w.observe(hunter,12.,w.fauna[hunter.kind])
    check(hunter.prey==m.id and f.flee_time>0. and f.trip.back and r.migration.joined<0,"predator flushes grazing herd")
    roundtrip(w,15)

func distant():
    var w=World.new()
    w.started=true
    # Herd 1 is moving towards this camera from its starting position.
    var herd=w.ranges.flocks[1]
    var member=w.actors[herd.units[2]]
    for distance in [67.,155.]:
        w.settle(herd.mid-Wild.dir(herd.heading)*distance)
        var start=member.pos
        var worst=.0
        for i in 281:
            var at=member.pos
            w.update(.05)
            worst=maxf(worst,member.pos.distance_to(at))
            w.events.clear()
        check(member.pos.distance_to(start)>2. and worst<.7,"smooth movement %.0f m"%distance)

func listen_to_herd():
    # Follow a mippit just inside earshot as the herd drifts away.
    var w=World.new()
    w.started=true
    w.day=.394
    var f=w.ranges.flocks[0]
    var a=w.actors[f.units[8]]
    var start=a.pos
    w.settle(start+w.prowl.drift(w.day,w.days,start)*11.83)
    w.select(a)
    w.act("sense")
    for i in 168:
        var to=a.pos-w.player.pos
        if to.length()<6.1:break
        w.update(1./30.,to.normalized() if i>=14 else Vector2.ZERO,false,false,true)
    check(start.distance_to(a.pos)>.02 and w.player.pos.distance_to(a.pos)<6.1,"follow a moving grazer")
    for i in 15:w.update(1./30.,Vector2.ZERO,false,false,true)
    var held=a.pos
    var center=f.mid
    for i in 120:
        w.update(1./30.,Vector2.ZERO,false,false,true)
        if w.prowl.learned:break
    check(w.prowl.learned==a.id and held.distance_to(a.pos)<.08 and center.distance_to(f.mid)>.3,"only the singer pauses")
    w.ranges.scatter(w,f)
    for i in 26:w.update(1./30.,Vector2.ZERO,false,false,true)
    check(w.prowl.hush>.0 and a.mode=="migrating" and held.distance_to(a.pos)>.1,"stampede interrupts reply window")

func _ready():
    survey()
    guards()
    run_along()
    interruption()
    distant()
    listen_to_herd()
    print("Migration ",checks," checks, ",errors," failures")
    get_tree().quit(1 if errors else 0)
