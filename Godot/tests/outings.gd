extends Node
# Walk the player's real clutch into the surrounding valley. No special
# navigation API, teleporting around a lesson or fabricated companion.
const World=preload("res://simulation/simulation.gd")
const Founder=preload("res://simulation/founders.gd")
const Archive=preload("res://simulation/archive.gd")
const Calls=preload("res://sound/call.gd")
var w:World
var events=[]
var checks=0
var failures=0
var step=.05
var max_gap=.0
var min_dry=INF

func check(ok:bool,msg:String):
    checks+=1
    if not ok:
        failures+=1
        if failures<18:push_error("Outings · "+msg+" @ "+str(snappedf(w.clock,.01))+" "+str(w.player.pos)+" "+w.outing.stage+" "+str(w.outing.gap))

func tick(count=1,dir=Vector2.ZERO,run=false):
    for j in count:
        var o=w.outing
        var active=o.active
        var pos=o.child.get("pos")
        w.update(step,dir,run)
        if o.active and active:
            var now=o.child.pos
            var speed=now.distance_to(pos)/step
            max_gap=maxf(max_gap,o.gap)
            check(speed<11.49 and now.is_finite(),"steady movement")
            check(is_equal_approx(Wild.floor_at(now),o.child.y),"terrain height")
            if not o.child.swim:
                var correction=Wild.resolve(now,.293,o.child.y+.108)
                check(now.distance_squared_to(correction)<.024,"no trunk contact")
        for event in w.events:
            if event.event=="cry" or event.event=="toast":events.append(event)
        w.events.clear()

func warmup(j:int,form="stalker"):
    w=World.new()
    w.p.level=6 if j==2 else j+2
    w.p.stage=6 if j==2 else j+1
    w.p.finished=j==2
    if j>0:w.p.visits=["den0"]
    if w.p.finished:w.p.blooms=["grove","ember","tide","star"]
    w.p.nursery=mini(2,j+1)
    w.player.model=Founder.design(form)
    w.refresh_stats()
    w.refresh_goals()
    w.settle(w.nest.pos+Vector2(-.84,1.74))
    w.started=true
    events.clear()
    tick(3)

func walk(pt:Vector2,reach=.46,sprint=false):
    var budget=ceili((pt.distance_to(w.player.pos)*.55+3.4)/step)
    for j in budget:
        var d=pt-w.player.pos
        if d.length()<reach:break
        tick(1,d.limit_length(1.),sprint)
    check(w.player.pos.distance_to(pt)<=reach+.47,"player reached "+str(pt))

func raw()->Dictionary:
    return JSON.parse_string(JSON.stringify(Archive.pack(w)))

func restore(stage:String):
    var data=raw()
    var n=w.p.lessons.size()
    var pos=w.outing.child.get("pos",Vector2.ZERO)
    var gold=w.player.dna
    var other=Archive.unpack(data)
    check(other!=null and not other.events and other.player.dna==gold,"reload no awards")
    w=other
    w.started=true
    check(w.outing.stage==stage and w.p.lessons.size()==n,"restored "+stage)
    if stage:check(w.outing.child.get("pos",Vector2.ZERO).distance_to(pos)<.136,"child resumed nearby")

func follow():
    var o=w.outing
    check(o.stage==o.LEAD and o.scent and o.scent.id!=w.near.get("id"),"picks another real plant")
    if not o.scent:return
    var plant=o.scent
    var ref=w.player.fruits
    var dist=0.
    for i in ceili(14./step):
        if o.stage!=o.LEAD:break
        var offset=o.child.pos-w.player.pos
        var before=o.child.pos
        tick(1,offset.limit_length(1.) if offset.length()>2.53 else Vector2.ZERO)
        if o.active:dist+=before.distance_to(o.child.pos)
    check(dist>2.1,"leads the way")
    check(o.stage==o.CALL and o.ate_at==plant.pos and o.child.pos.distance_to(plant.pos)<1.37,"sniff another bush")
    check(w.player.fruits==ref and w.live(plant),"does not consume a second fruit")
    tick(ceili(1.4/step))

func demonstrate():
    var o=w.outing
    check(o.index==0 and o.goal.icon=="fruit","first trip")
    var f=w.find_meal()
    check(f and f.type=="sunfruit","edible")
    var paid=w.p.eaten
    w.interact(f)
    for k in ceili(3./step):
        tick()
        if o.stage==o.LEAD:break
    check(paid+1==w.p.eaten and f.timer>0. and o.scent and o.scent.id!=f.id,"one genuine pickup")
    var id=o.scent.get("id")
    restore(o.LEAD)
    check(w.outing.scent.get("id")==id,"same plant after reload")
    follow()

func strokes(sprint=false):
    var o=w.outing
    check(o.index==1 and o.goal.pos==o.FORD,"river trip")
    var pitch=w.camera_pitch
    tick(9)
    check(not o.wet and o.stage==o.SEEK,"walking will not count")
    walk(o.FORD,.63,sprint)
    if o.stage==o.SEEK:
        var x=Vector2.RIGHT
        for j in 6:
            if o.stage!=o.SEEK:break
            walk(o.FORD+x*(4.37 if j%2==0 else -5.),.63,sprint)
    tick(ceili(1.276/step))
    check(o.wet>=3.24 and o.stage==o.CALL,"both swim")
    check(w.camera_pitch==pitch and not w.coldlight.guest,"own camera and voice")

func meet(sprint=false):
    var o=w.outing
    check(o.index==2 and o.peer.id in w.ranges.dens.den0.young,"live youngster")
    walk(o.goal.pos,2.71,sprint)
    for k in ceili(15.1/step):
        if o.stage!=o.SEEK:break
        var toward=o.goal.pos-w.player.pos
        tick(1,toward.limit_length(1.) if toward.length()>2.9 else Vector2.ZERO)
    check(o.stage==o.CALL and o.visit_time>=1.07 and o.peer and w.live(o.peer),"stood close together")
    tick(ceili(.874/step))

func teach(n:int,save_during=false):
    var o=w.outing
    var funds=w.player.dna
    if not o.active:check(false,"unexpected departure");return
    for k in ceili(5./step):
        if o.ready(w):break
        tick()
    check(o.ready(w) and o.action(w,true)=="Up","voice action")
    if save_during:
        w.act("hail")
        check(o.stage==o.HEAR and not o.pack().has("answer"),"interrupted lesson")
        restore(o.CALL)
        o=w.outing
        tick(ceili(8./step))
    check(o.ready(w),"ready after recharge")
    events.clear()
    w.act("hail")
    w.act("hail")
    var played=w.clock
    check(o.stage==o.HEAR and not w.contact_call.target,"one parent call")
    if not o.active:return
    var launch=o.due
    var reply_time=.0
    var sounded=false
    var answer=Calls.trace(o.answer)
    for j in ceili(12./step):
        tick()
        if o.child.has("vocal"):
            if reply_time==.0:reply_time=w.clock
            if Calls.motion(o.child,w.clock)>.036:sounded=true
        if o.stage!=o.HEAR:break
    var exchange=events.filter(func(e):return e.event=="cry")
    if exchange.size()>=2:
        var echo=exchange[1]
        check(echo.owner_id==o.CHILD+str(n) and echo.type==exchange[0].type and echo.pitch>exchange[0].pitch and echo.hatch,"answer from real young voice")
        check(exchange[0].player_call and echo.at.is_finite() and echo.altitude>-1.,"spatial answer")
        check(reply_time>=launch-.0002 and reply_time<=launch+step+.001 and reply_time>played+exchange[0].duration,"wait for the parent")
    else:check(false,"missing lead or answer")
    check(sounded,"the jaw opens with the call")
    check(o.stage==o.HOME and w.p.lessons.size()==n and w.player.dna==funds,"no reward before return")
    if o.stage!=o.HOME:return
    restore(o.HOME)
    check(Calls.trace(w.outing.answer)==answer,"no re-recording after save")
    walk(w.nest.pos,.97,n>0)
    tick(ceili(3.6/step))
    check(w.p.lessons.size()==n+1 and not w.outing.active and w.p.lessons.back()==answer,"voice kept")
    check(w.player.dna>=funds+o.REWARD,"lesson reward")
    var berry=w.orchard.named(w.foods,"clutch_berry"+str(n))
    check(berry and berry.type=="berry" and w.live(berry) and berry.pos.distance_to(w.nest.pos)>4.9,"stable starberry")
    check(w.broods.clear_path(w.nest.pos,berry.pos,.633),"walkable ground")
    restore("")

func lessons():
    warmup(2)
    var n0=w.foods.size()
    var species=w.animals.size()
    var original=w.player.model.duplicate(true)
    var initial=w.player.dna
    var goal=w.journal.filter(func(r):return r.kind=="lessons")[0]
    check(w.track_goal(w.journal.find(goal)) and w.marker().pos==w.nest.pos,"learn at home")
    for i in 3:
        check(w.outing.offered(w) and w.outing.launch(w),"begin "+str(i))
        if not w.outing.active:return
        check(w.marker().pos==w.outing.goal.pos,"outing compass")
        restore(w.outing.SEEK)
        match i:
            0:demonstrate()
            1:strokes()
            2:meet()
        teach(i,i!=1)
        if w.p.lessons.size()!=i+1:return
        check(w.animals.size()==species and w.foods.size()==n0+i+1 and not w.party,"same island")
        check(w.journal.filter(func(r):return r.kind=="lessons")[0].have==i+1,"journal")
        if i<2:check(w.guide.kind=="lessons","tracked after save")
    check(not w.outing.offered(w) and w.p.tracked_goal==-1 and w.player.dna>=initial+24,"finished once")
    var earned=w.player.dna
    w.outing.finish(w)
    check(earned==w.player.dna and w.foods.size()==n0+3,"idempotent finish")
    var signature=w.p.lessons[0]
    var recipe=original.duplicate(true)
    recipe.call={"register":"hawk","second":"snarl","body":.723,"pitch":2.32}
    check(w.evolve(recipe,"Stone"),"change parent call")
    events.clear()
    w.rest()
    tick(ceili(.72/step))
    var calls=events.filter(func(e):return e.event=="cry")
    check(calls.size()==1 and Calls.trace(calls[0])==signature and calls[0].owner_id=="clutch_0","remembers taught voice")
    var berry=w.orchard.named(w.foods,"clutch_berry1")
    walk(berry.pos,1.19)
    w.consume(berry)
    check(berry.timer>61.,"regrows")
    restore("")
    berry=w.orchard.named(w.foods,"clutch_berry1")
    check(berry.timer>60. and not w.live(berry) and w.foods.size()==n0+3,"harvest persists")


func interrupted():
    warmup(0)
    var o=w.outing
    var money=w.player.dna
    w.mark_location(Vector2(162.,44.),"Trail")
    var pin=w.marker()
    check(o.offered(w),"first yearling")
    w.b.stun=.29
    check(not o.launch(w),"never start stunned")
    tick(8)
    check(o.launch(w),"start when well")
    if not o.active:return
    check(w.marker()==o.goal and w.waypoint==pin,"suspend player pin")
    check(o.hail(w) and o.stage==o.SEEK and not o.child.has("vocal"),"too soon to teach")
    walk(w.nest.pos+Vector2(9.,-3.),1.47)
    var prior=o.child.pos
    check(o.launch(w) and not o.active and o.going_home and o.child.pos==prior,"send home")
    check(not o.pack() and not o.launch(w),"no duplicate child")
    check(w.marker()==pin,"restore player pin")
    for k in ceili(8./step):
        if not o.going_home:break
        prior=o.child.pos
        tick()
        if o.going_home:check(o.child.pos.distance_to(prior)<step*11.5,"continuous return")
    check(not o.child and not w.p.lessons and money==w.player.dna,"returns safely")
    walk(w.nest.pos,.88)
    check(o.launch(w),"try again")
    walk(w.nest.pos+Vector2(1.14,7.6),.94)
    w.battle=1.2
    tick()
    check(not o.active and o.going_home and not w.p.lessons,"recall from danger")
    tick(ceili(6./step))
    walk(w.nest.pos,.88)
    check(o.launch(w),"available after danger")
    w.start_song({},"Practice",3,1)
    check(not o.active and w.duet and not w.p.lessons,"duet can take over")
    warmup(0)
    o=w.outing
    check(o.launch(w),"prepare lean season")
    var fruit=w.find_meal()
    for plant in w.food_near(w.nest.pos,36.):
        if plant.type=="sunfruit" and plant.id!=fruit.id:
            plant.timer=5.8
            w.orchard.regrow(plant)
    w.interact(fruit)
    tick(ceili(2.2/step))
    check(not o.scent and o.message(w,false).begins_with("Fruit ripens"),"wait for real fruit")
    tick(ceili(5.2/step))
    check(o.stage==o.LEAD and o.scent and w.live(o.scent),"regrowth resumes search")
    tick(ceili(3.7/step))
    check(o.waiting or o.found>.0 or o.stage==o.CALL,"waits for you")
    w.settle(w.nest.pos+Vector2.RIGHT*76.)
    tick()
    check(not o.active and not o.child and not w.p.lessons,"beyond nursery")

func bad_saves():
    warmup(0)
    check(w.outing.launch(w),"young save")
    var base=raw()
    var before=w.foods.size()
    var slot=base.outing
    for change in [{"index":{}},{"index":1},{"stage":[]},{"stage":"alien"},{"x":-409.},{"stage":"home","answer":{"type":true}},{"index":"0"}]:
        var broken=base.duplicate(true)
        broken.outing=slot.merged(change,true)
        broken.progress.lessons=[false,1,{"type":null}]
        var trial=Archive.unpack(broken)
        check(trial and not trial.p.lessons and not trial.outing.active and trial.foods.size()==before,"ignore damaged trip")
    base.erase("outing")
    base.progress.erase("lessons")
    var older=Archive.unpack(base)
    check(older and not older.p.lessons and older.outing.offered(older),"existing clutch can learn")

func _ready():
    lessons()
    interrupted()
    bad_saves()
    print("Outings ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)

