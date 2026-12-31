extends Node
const World=preload("res://simulation/simulation.gd")
const Archive=preload("res://simulation/archive.gd")
const STEP=.05
const ORIGIN=Vector2(-7.,-6.)
var checks=0
var failures=0

func check(ok:bool,label:String):
    checks+=1
    if not ok:
        failures+=1
        push_error("Wanderer offers "+label)

func place(w,a:Dictionary,delta:Vector2):
    a.pos=ORIGIN+delta
    a.home=a.pos
    a.goal=a.pos+Vector2.RIGHT*16.
    a.y=Wild.floor_at(a.pos)
    a.ground=a.y
    a.swim=false
    a.mode="idle"
    a.timer=18.
    a.aggro=.0
    a.tame=.0
    a.ally=false
    a.prey=""
    w.animals.append(a)

# Stand on an open meadow alongside a tempting, much closer bystander.
func setup(w,id:String):
    w.started=true
    w.p.elapsed=92.
    w.p.stage=3
    # Giants only listen to an animal of their own standing.
    w.p.level=6
    w.player.fruits=2
    w.form.crown="ears"
    w.refresh_stats()
    w.player.health=w.health_max
    w.refresh_goals()
    w.settle(ORIGIN)
    w.b.safe=.0
    w.animals.clear()
    var a=w.ranges.rares[id]
    place(w,a,Vector2.RIGHT*(9.6 if a.role=="giant" else 10.6))
    place(w,w.actors.a3,Vector2(1.,2.8))
    w.flock_revision+=1
    w.context()
    return a

func saved(w):
    return Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(w))))

# Walk Here ends at observation distance and selects the subject. Animals
# can move back outside quick-target range during the introduction.
func drift(id:String,action:String):
    var w=World.new()
    var a=setup(w,id)
    var other=w.actors.a3
    w.chart_point(w.Locations.animal_at(w,a),true)
    w.update(STEP)
    check(is_same(w.selected,a) and not w.command and not w.waypoint,id+" safe map arrival")
    a.pos.x=ORIGIN.x+(12.77 if id=="leviathan" else 15.38)
    for i in 52:w.update(STEP)
    check(w.player.pos.distance_to(a.pos)>11. and is_same(w.selected,a),id+" retained selection")
    check(not w.offer_hint(other),id+" bystander has no misleading Offer shortcut")
    w.act(action)
    check(w.command==action and is_same(w.destination,a) and not w.duet and w.player.fruits==2,id+" approach selected animal before paying")
    if w.duet or not is_same(w.destination,a):return
    for i in 144:
        w.update(STEP)
        if w.duet or not w.destination:break
    var price=2 if a.role=="giant" else 1
    check(is_same(w.duet.get("animal"),a) and w.player.fruits==2-price and a.tame>0.,id+" paid once at intended animal")
    check(other.tame<=.0 and w.player.health==w.health_max,id+" no bystander gift or forced hit")
    if not w.duet:return
    w.leave_song()
    check(not w.offer_hint(a),id+" calming fruit never requested twice")
    if action=="offer":
        w.select(other)
        w.act("offer")
        check(not w.duet and not w.destination and w.player.fruits==2-price,id+" other gifts still cooling down")
    w.select(a)
    w.act(action)
    check(is_same(w.duet.get("animal"),a) and w.player.fruits==2-price,id+" same singer immediate retry")
    if id!="leviathan" or action!="offer" or not w.duet:return
    var loaded=saved(w)
    var same=loaded.ranges.rares[id]
    check(loaded.player.fruits==0 and same.tame>0. and not loaded.duet and not loaded.destination,"paid trust persists, not pending input")
    loaded.select(same)
    loaded.act(action)
    check(is_same(loaded.duet.get("animal"),same) and loaded.player.fruits==0,"no second charge on re-entry")

func interruption():
    var w=World.new()
    var a=setup(w,"sentinel")
    a.pos.x=ORIGIN.x+15.
    w.select(a)
    w.act("offer")
    var before=saved(w)
    check(not before.route and not before.destination and before.player.fruits==2 and before.ranges.rares.sentinel.tame<=.0,"saving before contact never queues the gift")
    w.update(STEP,Vector2.UP)
    check(not w.destination and not w.duet and w.player.fruits==2,"manual movement cancels without payment")
    w.select(a)
    w.act("offer")
    a.mode="dead"
    a.timer=12.
    w.update(.19)
    check(not w.destination and not w.duet and w.player.fruits==2,"lost subject cancels without payment")
    w.select(a)
    w.act("sing")
    check(not w.duet and not w.destination,"one press cannot fall through a stale selection")
    a.mode="idle"
    w.select(a)
    a.ally=true
    w.act("offer")
    check(not w.duet and w.player.fruits==2,"selecting an ally does not feed a stranger")
    a.ally=false
    w.select(a)
    w.encounter_time=.0
    w.act("offer")
    check(is_same(w.destination,a),"explicit selection outlasts the temporary camera focus")

func trail():
    var w=World.new()
    var a=setup(w,"redwind")
    a.pos.x=ORIGIN.x+41.
    w.chart_point(w.Locations.animal_at(w,a),true)
    w.events.clear()
    w.act("offer")
    check(w.command=="track" and is_same(w.destination,a) and w.waypoint.get("actor_id")==a.id and not w.duet and w.player.fruits==2,"distant selection retains safe track")
    check(w.events.any(func(e):return e.event=="toast" and "trail" in e.label),"useful cue while getting closer")
    a.pos.x=ORIGIN.x+10.9
    w.act("offer")
    check(w.command=="offer" and is_same(w.destination,a) and w.player.fruits==2,"nearby deliberate offer takes over")
    w.cancel_route()
    w.selected={}
    w.focus={}
    w.context()
    check(w.offer_hint(w.actors.a3),"quick offer prompt for the actual payee")
    w.act("offer")
    check(is_same(w.duet.get("animal"),w.actors.a3) and w.player.fruits==1,"quick offer without selection still works")

func preparations():
    var w=World.new()
    var a=setup(w,"leviathan")
    a.pos.x=ORIGIN.x+13.
    w.select(a)
    w.player.fruits=1
    w.events.clear()
    for key in ["offer","sing"]:w.act(key)
    check(not w.destination and not w.duet and w.player.fruits==1,"no approach on an unaffordable request")
    check(w.events.any(func(e):return e.event=="toast" and "two sunfruit" in e.label),"accurate cost from observation distance")
    w.player.fruits=2
    w.act("offer")
    w.player.fruits=1
    for i in 100:
        w.update(STEP)
        if not w.destination:break
    check(not w.destination and not w.duet and w.player.fruits==1,"recheck actual pouch at contact")
    w=World.new()
    a=setup(w,"drifter")
    w.player.fruits=0
    w.select(a)
    w.act("sing")
    check(not w.destination and not w.duet,"do not send an unprepared singer into a rogue")
    w.form.crown="antlers"
    w.act("sing")
    check(is_same(w.destination,a) and w.player.fruits==0,"antlers still permit a direct song")
    w.cancel_route()
    var other=w.actors.a3
    w.prowl.active=true
    w.prowl.subject=other
    w.prowl.learned=other.id
    w.prowl.readings[other.id]={"noticed":false}
    w.act("sing")
    check(is_same(w.duet.get("animal"),other) and w.duet.get("listening",false),"learned answer keeps priority")

func _ready():
    for k in ["sentinel","leviathan","drifter","redwind"]:
        drift(k,"offer")
        drift(k,"sing")
    interruption()
    trail()
    preparations()
    print("Wanderer offers ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)
