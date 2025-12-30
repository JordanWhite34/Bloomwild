extends Node3D
const World=preload("res://simulation/simulation.gd")
const Population=preload("res://world/population.gd")
const Lens=preload("res://world/lens.gd")
const DT=1./30.
var checks=0
var failures=0

func check(condition:bool,label:String):
    checks+=1
    if not condition:
        failures+=1
        push_error("Brood check failed "+label)

func visit(id:String,offset:Vector2)->World:
    var w=World.new()
    w.settle(w.ranges.dens[id].pos+offset)
    w.p.zones=Wild.regions.duplicate()
    w.p.seen=Wild.book.species.duplicate()
    w.b.safe=0.
    w.started=true
    return w

# Check the actual animation and camera rather than just the AI state.
func framing(w:World,den:Dictionary,patrol:Dictionary):
    var group=Population.new()
    var cam=Lens.new()
    add_child(group)
    add_child(cam)
    group.setup(w)
    cam.current=true
    w.camera_yaw=1.01
    w.camera_pitch=.048
    w.camera_zoom=.82
    group.player(w,DT,true)
    cam.move(w,group.hero,DT,true)
    group.move(w,cam,DT,true)
    var bounds=get_viewport().get_visible_rect()
    for id in [patrol.guard.id,patrol.hunter.id]+den.young:
        var a=w.actors[id]
        var head=group.label_point(a,true)
        check(a in group.visible_animals and not cam.is_position_behind(head) and bounds.has_point(cam.unproject_position(head)),"visible at Stonehorn "+id)
    var guard=group.models[patrol.guard.id].beast
    check(guard.call_amt>.48 and guard.walking>.4,"adult runs and calls")
    group.queue_free()
    cam.queue_free()

func stonehorn():
    var w=visit("den15",Vector2(7.5,1.9))
    var den=w.ranges.dens.den15
    var count=w.animals.size()
    var dna=w.player.dna
    var stages=[]
    var shown=false
    var safe=false
    var whistle=false
    var reaction=false
    var blocked=false
    var fled=false
    var hunter={}
    for i in 288:
        w.update(DT)
        for e in w.events:
            if e.event=="sound" and e.id=="call":whistle=true
            if e.event=="burst" and e.kind=="dust":reaction=true
        w.events.clear()
        var p=w.broods.patrol
        if not p:continue
        if p.phase not in stages:stages.append(p.phase)
        hunter=p.hunter
        if p.phase=="withdraw" and hunter.pos.distance_to(den.pos)>11.:fled=true
        if p.phase!="alarm":continue
        if not shown and w.wildlife_time-p.since>.26:
            framing(w,den,p)
            shown=true
        var pt=Geometry2D.get_closest_point_to_segment(p.guard.pos,hunter.pos,den.pos)
        if p.guard.mode=="guard" and p.guard.pos.distance_to(pt)<.77 and pt.distance_to(den.pos)>2.:
            blocked=den.adults.any(func(id):return w.actors[id].mode=="cover")
        var sheltered=0
        for id in den.young:
            var cub=w.actors[id]
            var delta=cub.pos-den.pos
            if cub.mode=="shelter" and delta.dot(p.side)<-.75 and delta.length()<3.:sheltered+=1
        if sheltered==den.young.size():safe=true
    check(stages==["stalk","alarm","withdraw"] and not w.broods.patrol,"one patrol then a quiet interval")
    check(shown and whistle and reaction,"visible and audible warning")
    check(blocked and safe and fled,"parents shield the young and the hunter leaves")
    check(hunter and hunter.role=="wild" and hunter.kind=="cinder" and w.animals.size()==count,"existing hunter")
    check(w.p.defeated==0 and w.p.events==0 and w.player.health==w.health_max and w.player.dna==dna,"no combat or payout")
    check(w.neighbors(den.pos,5.3).size()<w.awake.size(),"local neighbor search")
    for id in den.young:
        var cub=w.actors[id]
        check(cub.hp==Wild.book.bestiary[cub.kind].health and not w.legal(cub),"untargetable "+id)

func rushbank():
    var w=visit("den0",Vector2(4.6,-4.4))
    var den=w.ranges.dens.den0
    var runners=[]
    var tags=[]
    var followed=false
    var trip=[]
    var fruit={}
    for i in 330:
        w.update(DT)
        var g=w.broods.groups[den.id]
        for id in den.young:
            var cub=w.actors[id]
            if cub.mode=="follow" and cub.pace>.25:followed=true
            if cub.mode=="play" and cub.pace>.73:
                if id not in runners:runners.append(id)
                var other=w.actors[den.young[1-cub.order]]
                if cub.goal.distance_to(other.pos)<.21 and id not in tags:tags.append(id)
        if g.trip:
            fruit=g.trip.plant
            if g.trip.phase not in trip:trip.append(g.trip.phase)
    check(followed and runners.size()==2 and tags.size()==2,"siblings alternate following a parent and chasing one another")
    check(trip==["forage","graze","carry"],"adult travels out to forage and back")
    check(fruit and fruit.timer==0. and w.player.fruits==0,"wild foraging leaves the pickup available")
    w.day=.86
    for i in 160:w.update(DT)
    for id in den.young:
        var cub=w.actors[id]
        check(cub.asleep and cub.pos.distance_to(den.pos)<3.1,"sleep near the den "+id)
    check(den.adults.any(func(id):return w.actors[id].mode=="watch"),"one parent keeps watch")

# Click the actual nest as the parent warns, then choose Feed brood when
# the visitor reaches it. No teleporting through a predator's danger radius.
func visit_stonehorn():
    var w=visit("den15",Vector2(7.5,1.9))
    var den=w.ranges.dens.den15
    w.player.fruits=1
    var walked=false
    var fed=false
    var retired=false
    var greeter={}
    for i in 224:
        w.update(DT)
        var p=w.broods.patrol
        if not walked and p.get("phase")=="alarm" and w.wildlife_time-p.since>.12:
            w.interact(den)
            walked=not w.route.is_empty()
        if not fed and w.events.any(func(e):return e.event=="den" and e.id==den.id):
            check(p.get("phase")=="alarm" and w.player.pos.distance_to(den.pos)<3.47,"approach reaches the nest during the standoff")
            fed=w.ranges.nourish(w,den.id)
        if fed and p.get("phase")=="withdraw":
            if p.hunter.pos.distance_to(den.pos)>12.:retired=true
            for id in den.adults:
                var a=w.actors[id]
                if a.tame>0. and a.mode=="idle" and a.pos.distance_to(w.player.pos)<5.:
                    if absf(angle_difference(a.yaw,Wild.aim(w.player.pos-a.pos)))<.17:greeter=a
        w.events.clear()
    check(walked and fed and retired and w.player.health==w.health_max,"feed through normal nest interaction and see a safe withdrawal")
    check(greeter and not greeter.ally,"a grateful parent turns to face the visitor")

func alarm()->World:
    var w=visit("den23",Vector2(-8.1,1.8))
    for i in 15:w.update(DT)
    check(w.broods.patrol.get("phase")=="alarm","Hanging Cap alarm")
    return w

func interrupt():
    var w=alarm()
    var den=w.ranges.dens.den23
    var leaving=w.broods.patrol.get("hunter",{})
    w.player.fruits=1
    w.settle(den.pos+Vector2(0.,3.1))
    var dna=w.player.dna
    check(w.ranges.nourish(w,den.id),"feed brood")
    w.update(.08)
    check(w.broods.patrol.get("phase")=="withdraw" and w.player.fruits==0 and w.player.dna==dna+9,"feeding ends the standoff at the usual price")
    check(not w.ranges.nourish(w,den.id),"no repeat payout")
    for i in 22:w.update(DT)
    check(leaving and leaving.mode=="withdraw" and leaving.aggro<=0. and leaving.tame<=0. and leaving.pos.distance_to(den.pos)>6.,"the departing hunter ignores proximity without being tamed")
    if leaving:
        w.settle(leaving.pos+Vector2.RIGHT*1.7)
        w.attack(leaving)
        w.update(.08)
        check(leaving.aggro>0. and not w.broods.patrol,"a deliberate bite can interrupt the retreat")
    w=alarm()
    if not w.broods.patrol:return
    var hunter=w.broods.patrol.hunter
    w.player.fruits=1
    w.settle(hunter.pos+Vector2.RIGHT*2.4)
    w.select(hunter)
    w.act("offer")
    check(w.duet.get("animal",{}).get("id")==hunter.id and w.player.fruits==0,"offer a hunter fruit")
    w.leave_song()
    w.update(.08)
    check(hunter.tame>0. and not w.broods.patrol,"calmed predator leaves the hunt")
    w=alarm()
    den=w.ranges.dens.den23
    w.settle(den.pos)
    check(w.ranges.begin(w,den.id,"stray"),"start a lost yearling rescue")
    w.update(.08)
    var chick=w.actors[w.ranges.job.chick]
    check(not w.broods.patrol and chick.mode=="lost" and chick.pos.distance_to(den.pos)>11.,"the rescue takes priority")
    w.ranges.finish(w,false)
    check(w.ranges.begin(w,den.id,"defend"),"begin a raid")
    w.update(.08)
    check(not w.broods.groups and w.actors.raider0.role=="raider" and w.ranges.job.shells==4,"raiders retain their own rules")

func terrain():
    var w=visit("den6",Vector2(-4.,6.))
    var den=w.ranges.dens.den6
    var clear=true
    for i in 362:
        w.update(DT)
        for id in den.adults+den.young:
            var a=w.actors[id]
            if not a.pos.is_finite() or a.pos.distance_to(Wild.resolve(a.pos,.32*a.size,a.ground+.29))>.1:clear=false
    check(clear,"Pearl Strand adults and young clear the shoreline rocks")
    check(not w.broods.clear_path(Vector2(-40.34,46.33),Vector2(-42.89,45.87),.44),"no path through a rock")
    check(not w.broods.clear_path(w.ranges.dens.den12.pos,Vector2(-84.,4.),.44),"no land crossing through deep water")

func _ready():
    stonehorn()
    rushbank()
    visit_stonehorn()
    interrupt()
    terrain()
    print("Broods ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)
