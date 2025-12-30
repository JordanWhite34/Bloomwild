extends Node
const World=preload("res://simulation/simulation.gd")
const Archive=preload("res://simulation/archive.gd")
const STEP=.05
# Recorded stops on each animal's own island circuit. The player waits off
# the trail, outside attack distance. None of the forward views has food.
const PLACES={
    "sentinel":[Vector2(51.439,-251.586),-.4243,"browse"],
    "leviathan":[Vector2(-491.621,246.697),2.7018,"sift"],
    "drifter":[Vector2(-193.357,-72.061),-1.9559,"cache"],
    "redwind":[Vector2(329.264,-93.124),1.4955,"mantle"]
}
var checks=0
var failures=0

func check(ok:bool,label:String):
    checks+=1
    if ok:return
    if failures<16:push_error("Wanderer calls "+label)
    failures+=1

func prepare(w,k:String,solo=false):
    var a=w.ranges.rares[k]
    a.pos=PLACES[k][0]
    a.home=a.pos
    a.yaw=PLACES[k][1]
    a.ground=Wild.floor_at(a.pos)
    a.y=a.ground
    a.mode="idle"
    a.swim=Wild.soil(a.pos)<-.248
    a.goal=a.pos+Wild.dir(a.yaw)*12.
    a.timer=4.
    if solo:
        w.animals=[a]
        w.flock_revision+=1
    w.started=true
    w.p.level=4
    w.p.stage=3
    w.p.zones=Wild.regions.duplicate()
    w.p.seen=Wild.book.species.duplicate()
    w.refresh_stats()
    w.refresh_goals()
    w.player.health=w.health_max
    w.player.fruits=2
    w.day=.44
    w.settle(a.pos-Wild.dir(a.yaw)*(15. if a.role=="giant" else 13.6))
    w.b.safe=.0
    w.camera_yaw=a.yaw+PI
    w.player.yaw=a.yaw
    w.context()
    return a

func reload_game(w):
    return Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(w))))

func check_stop(k:String):
    var w=World.new()
    var a=prepare(w,k)
    var old_goal=a.goal
    var old_index=a.route_index
    var start=a.pos
    var stand=w.player.pos
    var t=w.ranges.tracks
    check(not t.location(w,a),k+" no passive stop")
    w.act("hail")
    check(w.contact_call.target==a.id,k+" real singer")
    var heard=false
    var steps=0
    var turned=false
    var planned=false
    var moved=false
    var near=INF
    var jump=.0
    var time=.0
    var mode=""
    for i in 310:
        var pos=a.pos
        w.update(STEP)
        time+=STEP
        if is_same(w.contact_call.caller,a):heard=true
        if t.watching:
            for event in w.events:
                if event.event=="sound" and event.id=="giant" and event.at.distance_squared_to(a.pos)>.461:steps+=1
            planned=planned or t.watching.site.get("point",start).distance_to(start)>.3
            turned=turned or absf(angle_difference(a.yaw,Wild.aim(stand-a.pos)))<.43
            moved=moved or a.pos.distance_to(start)>.46
        jump=maxf(jump,pos.distance_to(a.pos))
        near=minf(near,a.pos.distance_to(stand))
        if k in t.active:mode=a.mode
        if k in t.finds:break
        w.events.clear()
    check(heard and turned,k+" turns to the answer")
    check(planned and moved and jump<.61,k+" walks from the original position")
    if a.role=="giant":check(steps>=1 and steps<=11,k+" footfalls follow gait")
    check(near>10. and w.player.health==w.health_max,k+" keeps a safe distance")
    check(old_goal==a.goal and old_index==a.route_index,k+" route untouched")
    check(mode==PLACES[k][2],k+" species display")
    check(w.player.fruits==2 and a.tame<=.0 and not w.duet and not w.p.friendships,k+" no gift or trust")
    check(k in t.finds and not k in t.falling,k+" loose find")
    if not k in t.finds:return
    var f=t.finds[k]
    check(f.type==t.FOOD[k] and t.dry(f.pos) and f.id=="find_"+k,k+" local food on dry ground")
    var saved=reload_game(w)
    var again=saved.ranges.tracks
    check(again.finds.size()==1 and k in again.finds and again.ready[k]>saved.p.elapsed,k+" one saved reward and cooldown")
    check(not again.watching and not again.active,k+" never restart a finished approach on load")
    check(w.foods.count(f)==1 and t.listen_after[k]>w.p.elapsed,k+" only one collection")
    print("Answered ",k," in ",snapped(time,.01)," s, ",snapped(near,.01)," m")

func interruptions():
    for action in ["steer","jump","offer","attack","save"]:
        var w=World.new()
        var k="sentinel"
        var a=prepare(w,k,true)
        var t=w.ranges.tracks
        w.act("hail")
        for i in 70:
            w.update(STEP)
            if t.watching:break
        check(t.watching.size()>0,action+" during reply")
        match action:
            "steer":w.update(.114,Vector2.UP)
            "jump":
                w.act("jump")
                w.update(.114)
            "offer":
                w.select(a)
                w.act("offer")
                w.update(.114)
                check(is_same(w.destination,a) and w.player.fruits==2,"approach selected giant, pay later")
            "attack":
                w.strike(a,3.1)
                w.update(.114)
                check(a.aggro>0.,"anger wins")
            "save":
                var result=reload_game(w)
                check(not result.ranges.tracks.watching and not result.ranges.tracks.active and not result.ranges.tracks.finds,"no pending reward on restore")
                continue
        check(not t.watching and not t.active and not t.falling and not t.finds,action+" ends observation")

func boundaries():
    var w=World.new()
    var a=prepare(w,"drifter",true)
    var t=w.ranges.tracks
    var origin=w.player.pos
    w.act("hail")
    for i in 72:
        w.update(STEP,Vector2.DOWN)
        if w.contact_call.speaker:break
    check(not t.watching,"no stopped reply while running")
    w.settle(origin)
    w.b.jump=84.
    w.b.glide=true
    check(not t.quiet(w,a,15.),"airborne calls belong to the sky")
    w.b.jump=.0
    w.b.glide=false
    w.auto_walk=Vector2.ZERO
    check(not t.quiet(w,a,9.),"no forced peace up close")
    check(not t.quiet(w,a,31.),"no distant approach")
    w.ranges.job={"type":"stray"}
    check(not t.quiet(w,a,15.),"nest has priority")
    w.ranges.job={}
    w.trial={"site":"tide"}
    check(not t.quiet(w,a,15.),"trial has priority")
    w.trial={}
    w.outing.index=1
    check(not t.quiet(w,a,15.),"yearling has priority")

func no_site():
    var w=World.new()
    var a=prepare(w,"sentinel",true)
    # Out in the open meadow, with no canopy in reach.
    a.pos=Vector2(57.559,-276.249)
    a.yaw=.228
    a.home=a.pos
    a.ground=Wild.floor_at(a.pos)
    a.y=a.ground
    a.goal=a.pos+Wild.dir(a.yaw)*22.
    a.timer=11.
    w.settle(a.pos-Wild.dir(a.yaw)*15.)
    w.camera_yaw=a.yaw+PI
    w.player.yaw=a.yaw
    var before=a.pos
    var goal=a.goal
    var t=w.ranges.tracks
    var held=false
    var found=false
    var natural=false
    w.act("hail")
    for i in 132:
        w.update(STEP)
        if t.watching:
            held=held or absf(angle_difference(a.yaw,Wild.aim(w.player.pos-a.pos)))<.37
            found=found or t.watching.site.size()>0
        natural=natural or t.active.size()>0
    check(held and not found and not t.watching,"stops and looks even with no food")
    check(before==a.pos and goal==a.goal,"stays on route in open ground")
    check(not natural and not t.finds and not t.falling and not t.ready,"no find in an empty meadow")
    for i in 60:
        if w.clock>w.contact_call.ready:break
        w.update(STEP)
    w.act("hail")
    var spoke=false
    var again=false
    for i in 66:
        w.update(STEP)
        spoke=spoke or w.contact_call.speaker==a.id
        again=again or t.watching.size()>0
    check(spoke and not again and not t.ready and not t.finds,"another call cannot pin a wanderer in place")
    for i in 37:w.update(STEP)
    check(before.distance_to(a.pos)>.89 and a.goal==goal,"resumes patrol after answering")


func arrival():
    var w=World.new()
    var a=prepare(w,"sentinel",true)
    # The map stops a safe stride inside 9.73 m. This was a resting
    # Mossback seen on the meadow route after the player's last stride.
    a.pos=Vector2(20.851,-268.598)
    a.yaw=2.617
    a.ground=Wild.floor_at(a.pos)
    a.y=a.ground
    a.mode="graze"
    a.timer=15.
    a.home=a.pos
    a.goal=a.pos+Wild.dir(a.yaw)*17.
    w.settle(Vector2(19.501,-259.325))
    w.camera_yaw=Wild.aim(w.player.pos-a.pos)
    w.chart_point(w.Locations.animal_at(w,a),true)
    w.update(STEP)
    var d=w.player.pos.distance_to(a.pos)
    check(is_same(w.selected,a) and not w.command and d>9. and d<9.73,"stopped at the tracked giant")
    var t=w.ranges.tracks
    var start=a.pos
    var turned=false
    w.act("hail")
    for i in 113:
        w.update(STEP)
        if t.watching and absf(angle_difference(a.yaw,Wild.aim(w.player.pos-a.pos)))<.43:turned=true
    check(turned and a.pos==start,"a resting giant acknowledges a caller at the map stop in place")
    check(not t.quiet(w,a,8.9),"never ask a giant to turn at the player's feet")
    check(w.player.fruits==2 and w.player.health==w.health_max,"no cost at the map stop")


func after_mantle():
    var w=World.new()
    var a=prepare(w,"redwind",true)
    # An approach from the south triggered a natural wing display just
    # before the player stopped tracking. Call as the animal turns away.
    a.pos=Vector2(447.533,-247.94)
    a.yaw=3.534
    a.ground=Wild.floor_at(a.pos)
    a.y=a.ground
    a.home=a.pos
    a.goal=a.pos+Wild.dir(a.yaw)*26.
    a.timer=.0
    w.settle(Vector2(450.985,-238.224))
    w.camera_yaw=Wild.aim(w.player.pos-a.pos)
    var t=w.ranges.tracks
    var k=a.kind
    for i in 98:
        w.update(STEP)
        if k in t.finds:break
    check(k in t.finds and k in t.active,"naturally shed a feather just before calling")
    if not k in t.finds:return
    var first=t.finds[k]
    var next=t.ready[k]
    var held=false
    var again=false
    w.act("hail")
    for i in 112:
        w.update(STEP)
        if t.watching:
            held=held or absf(angle_difference(a.yaw,Wild.aim(w.player.pos-a.pos)))<.35
            again=again or t.watching.site.size()>0
    check(held and not again,"looks back after a display without starting a new one")
    check(is_same(t.finds.get(k),first) and w.foods.count(first)==1 and t.ready[k]==next,"single feather and unchanged recovery")


func _ready():
    for k in PLACES:check_stop(k)
    interruptions()
    boundaries()
    no_site()
    arrival()
    after_mantle()
    print("Wanderer calls ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)

