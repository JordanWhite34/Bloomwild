extends Node3D
const World=preload("res://simulation/simulation.gd")
const Population=preload("res://world/population.gd")
const Finder=preload("res://world/viewfinder.gd")
const Habitat=preload("res://world/habitat.gd")
const Archive=preload("res://simulation/archive.gd")
const DT=1./30.
# Observe from the edge of each range. These are player offsets, not scripted
# positions for the wildlife. The animals choose the sites on the real island.
const OBSERVE={
    "sentinel":[Vector2(1.,15.),"browse","chomp","Fallen sunfruit",2],
    "leviathan":[Vector2(12.,7.),"sift","splash","Lagoon scallop",4],
    "drifter":[Vector2(4.,11.),"cache","dig","Cached meat",4],
    "redwind":[Vector2(12.,3.),"mantle","whistle","Copper flight feather",2]}
# Shutter ticks and camera controls relative to the animal's stance.
# The survey changes world coordinates, not the size of a feeding giant.
const FRAME={
    "sentinel":[103,Vector2(3.167,5.59),-1.57,.246,21.08,39.],
    "leviathan":[92,Vector2(3.281,3.28),-1.41,.194,18.39,39.],
    "drifter":[94,Vector2(1.181,1.36),-1.32,.19,8.93,36.],
    "redwind":[48,Vector2(1.03,3.13),-1.17,.338,14.37,37.]}
var checks=0
var failures=0

func check(condition:bool,label:String):
    checks+=1
    if not condition:
        failures+=1
        push_error("Rare check failed "+label)

func visit(k:String)->World:
    var w=World.new()
    w.settle(w.ranges.rares[k].pos+OBSERVE[k][0])
    w.p.zones=Wild.regions.duplicate()
    w.p.seen=Wild.book.species.duplicate()
    w.started=true
    w.b.safe=0.
    return w

func replay(w:World)->World:
    return Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(w))))

func site(w:World,k:String,m):
    var spot=m.site
    check(w.ranges.tracks.dry(spot.land),k+" reachable landing")
    match k:
        "sentinel":
            check(spot.tree in Wild.island.trees and spot.tree.kind!="mooncap","living canopy")
            check(spot.from.y-Wild.floor_at(Wild.pos(spot.from))>3.,"hanging fruit")
        "leviathan":
            check(Wild.soil(Wild.pos(spot.from))<-.024,"rake in shallow water")
            check(Wild.soil(spot.land)<.61,"shellfish on wet sand")
        "drifter":
            check(spot.tree.kind=="mooncap" and spot.tree in Wild.island.trees,"scent under mooncap")
            check(m.walking>0. and w.ranges.rares[k].pos.distance_to(spot.approach)<.44,"nose follows trail")
        "redwind":
            check(Wild.soil(spot.approach)>2. and w.broods.clear_path(spot.approach,spot.finish,.82),"open ridge")
            check(spot.approach.distance_to(w.ranges.rares[k].pos)>2.,"running bound")
            check(w.ranges.tracks.wing_room(spot.approach,spot.dir),"room for wingbeats")
            check(w.ranges.flocks.any(func(f):return f.kind=="grazer" and f.flee_time>0.),"nearby Highhorn herd scatters")

func photograph(w:World,k:String,m)->Habitat:
    var view=Habitat.new()
    add_child(view)
    view.setup(w)
    var cam=view.cam
    cam.photo_start()
    var spec=FRAME[k]
    var a=w.ranges.rares[k]
    var center=a.pos+Wild.dir(a.yaw)*spec[1].x
    cam.frame_point=Vector3(center.x,a.y+spec[1].y,center.y)
    cam.photo_yaw=a.yaw+spec[2]
    cam.photo_pitch=spec[3]
    cam.photo_dist=spec[4]
    cam.photo_fov=spec[5]
    view.move(.001,true)
    var beast=view.actors.models[a.id].beast
    check(a in view.actors.visible_animals and beast.visible,k+" creature in photo")
    check(Finder.new().scan(view,w).any(func(q):return q.subject==k and q.id==a.role),k+" photo study")
    var eyes=true
    for eye in beast.r.orbits:
        var pupil=beast.pose[eye.bone]*eye.center
        if pupil.distance_to(beast.pose[1]*eye.center)>.014:eyes=false
    check(eyes,k+" gaze follows head")
    if k=="sentinel":
        check(not view.garden.traces.swaying.is_empty(),"actual tree moves with the bite")
    var finite=true
    for tr in beast.pose:
        if not tr.origin.is_finite() or not tr.basis.is_finite():finite=false
    check(finite,k+" finite skeleton")
    if k=="redwind":check(beast.position.y>a.y+.33,"wings lift hunter off the ground")
    var row=view.garden.traces.sets[k]
    check(row.cloud.visible and row.cloud.multimesh.visible_instance_count>0,k+" visible debris")
    var airborne=row.item.transform
    check(row.item.visible and row.item.position.y>Wild.floor_at(m.site.land)+.1,k+" loose find in flight")
    view.move(.1)
    check(row.item.transform.is_equal_approx(airborne),k+" suspended in photograph")
    return view

func exchange(w:World,k:String,find:Dictionary):
    var label=w.describe(find)
    check(label.title==OBSERVE[k][3] and label.verb==("Collect" if k=="redwind" else "Eat"),k+" field action")
    var value=OBSERVE[k][4]
    var before=w.player.dna
    var food=w.player.food
    var fruit=w.player.fruits
    w.settle(find.pos+Vector2(.44,.02))
    w.select(find)
    w.act("use")
    check(not w.live(find) and w.player.dna==before+value,k+" single pickup")
    check(w.player.fruits==fruit+int(k=="sentinel"),k+" normal gift supply")
    check((food==w.player.food)==(k=="redwind"),k+" edible effects")
    w.interact(find)
    check(w.player.dna==before+value and w.p.trophies.is_empty() and w.p.fossils.is_empty(),k+" no duplicate or trophy")
    var after=replay(w)
    check(k not in after.ranges.tracks.finds and k in after.ranges.tracks.ready,k+" cooldown follows consumption")
    w.update(DT)
    check(find not in w.foods,k+" picked object removed")
    # Return to suitable terrain either side of the deadline.
    var next=visit(k)
    var tr=next.ranges.tracks
    tr.restore(next,Archive.pack(w).finds)
    next.p.elapsed=tr.ready[k]-.05
    next.update(DT)
    check(k not in tr.active,k+" no farming on reload")
    next.update(.091)
    check(k in tr.active,k+" repeat opportunity after cooldown")

func observe(k:String):
    var w=visit(k)
    var a=w.ranges.rares[k]
    var tracks=w.ranges.tracks
    var goal=a.goal
    var dna=w.player.dna
    var heard=false
    var inspected=false
    var view:Habitat
    for i in 210:
        w.update(DT)
        for e in w.events:
            if e.event=="sound" and e.id==OBSERVE[k][2]:heard=true
        w.events.clear()
        if k not in tracks.falling:continue
        var m=tracks.falling[k]
        if not inspected:
            inspected=true
            check(a.mode==OBSERVE[k][1] and a.goal==goal,k+" route intact")
            site(w,k,m)
            check(k not in tracks.finds,k+" no early pickup")
            var stored=replay(w)
            check(k in stored.ranges.tracks.finds and stored.ranges.tracks.finds[k].pos.distance_to(m.site.land)<.01,k+" midair save reaches landing site")
        if i+1==FRAME[k][0]:view=photograph(w,k,m)
    check(inspected and heard and view!=null,k+" behavior and sound")
    check(w.battle<=0. and w.player.dna==dna and w.player.health==w.health_max,k+" safe to observe")
    check(k not in tracks.active and k not in tracks.falling and k in tracks.finds,k+" patrol resumed")
    if k not in tracks.finds:return
    var find=tracks.finds[k]
    if view:
        view.cam.photo_dist=4.4
        view.cam.photo_pitch=.97
        view.cam.frame_point=Wild.point(find.pos,.5)
        view.move(.001,true)
        check(find in view.garden.active_food,k+" visible to hit testing")
        var center=Wild.point(find.pos,(.22 if find.type=="meat" else .628)*find.size)
        check(view.find(view.cam.unproject_position(center)).get("id")==find.id,k+" can pick with cursor")
        var row=view.garden.traces.sets[k]
        check(row.item.visible and row.item.position.distance_to(Wild.point(find.pos))<.08 and not row.cloud.visible,k+" settled at site")
        check(view.garden.traces.swaying.is_empty(),k+" tree at rest")
        view.free()
    var again=replay(w)
    var q=again.ranges.tracks
    check(k in q.finds and absf(q.ready[k]-tracks.ready[k])<.01,k+" timer preserved")
    if k in q.finds:
        var old=q.finds[k]
        again.p.elapsed=old.expires+.02
        q.update(again)
        check(old not in again.foods and not again.live(old) and k not in q.finds,k+" loose find expires")
        check(q.ready[k]>again.p.elapsed,k+" cooldown outlasts residue")
    exchange(w,k,find)

# Walk in from the eastern shore and stop outside the giant's personal
# space. An observer should see it catch food before it crosses the lagoon.
func lagoon():
    var w=World.new()
    var a=w.ranges.rares.leviathan
    var tr=w.ranges.tracks
    var contact=false
    var shore=a.pos+Wild.dir(.77)*41.8
    check(tr.dry(shore),"route begins on exposed sand")
    w.settle(shore)
    w.approach(a.pos,a)
    for i in 600:
        if not w.route.is_empty() and w.player.pos.distance_to(a.pos)<15.8:w.cancel_route()
        w.update(DT)
        w.events.clear()
        if "leviathan" in tr.finds:break
        if contact or "leviathan" not in tr.falling:continue
        contact=true
        var population=Population.new()
        add_child(population)
        var row=population.animal(a,a.id)
        population.set_pose(w,row,a,1,14.,DT,true)
        var b=row.beast
        var spot=tr.falling.leviathan.site
        var paw=5 if spot.side>0. else 4
        var toe=b.transform*(b.pose[18+paw]*b.r.legs[paw].foot)
        check(a.swim and not b.swimming,"wading giant braces for the rake")
        check(toe.distance_to(spot.from)<.42 and Wild.soil(Wild.pos(toe))<0.,"forepaw breaks the surface at the splash")
        population.free()
    check(contact and "leviathan" in tr.finds,"scallop on the first crossing from the eastern shore")
    if "leviathan" not in tr.finds:return
    var shell=tr.finds.leviathan
    var before=w.player.dna
    w.interact(shell)
    for i in 180:
        w.update(DT)
        if not w.live(shell):break
    check(not w.live(shell) and w.player.dna>=before+4 and not w.down,"ordinary approach and pickup from dry sand")

func hunt():
    var w=visit("redwind")
    var a=w.ranges.rares.redwind
    var pop=Population.new()
    var row={}
    add_child(pop)
    var heights=[]
    for hour in [.31,.5,.715]:
        w.day=hour
        var site=w.ranges.tracks.ridge(w,a)
        check(not site.is_empty() and site.hour==hour,"ridge records the hour")
        if not site:
            pop.free()
            return
        var m=w.ranges.tracks.Motion.new(a.kind,site)
        row=pop.animal(a,a.id)
        w.ranges.tracks.active[a.kind]=m
        a.mode=m.mode
        var stable=true
        var peak=.0
        for i in 46:
            m.time=i*.1
            pop.set_pose(w,row,a,1,11.,DT,true)
            var b=row.beast
            stable=stable and b.transform.is_finite() and b.pose[27].is_finite() and b.pose[39].is_finite()
            peak=maxf(peak,b.position.y-a.y)
        check(stable and peak>.66 and row.beast.position.y-a.y<.02,"grounded landing and finite fan")
        heights.append(peak)
    check(heights[0]<heights[1]-.116 and heights[2]<heights[1]-.116,"lower hunting pass at dawn and dusk")
    pop.free()

func interruptions():
    var w=visit("sentinel")
    w.p.level=6
    w.refresh_stats()
    var a=w.ranges.rares.sentinel
    w.update(.43)
    check(a.mode=="browse","ready to offer")
    w.settle(a.pos+Vector2(2.93,0))
    w.player.fruits=2
    w.select(a)
    w.act("offer")
    check(a.mode=="bond" and w.player.fruits==0 and not w.duet.is_empty(),"giant still takes two fruit")
    w.leave_song()
    w.update(.21)
    check(not w.ranges.tracks.active and not w.ranges.tracks.falling,"offer supersedes browse")
    w=visit("drifter")
    a=w.ranges.rares.drifter
    w.update(.77)
    check(a.mode=="cache","scent interrupted")
    w.settle(a.pos+Vector2(2.,.31))
    var hp=a.hp
    w.attack(a)
    w.update(.1)
    check(a.hp<hp and a.aggro>0. and a.mode!="cache","combat takes priority")
    check(not w.ranges.tracks.active and not w.ranges.tracks.ready,"no drop before the strike")
    w=visit("leviathan")
    w.update(.65)
    w.ranges.rares.leviathan.pos+=Vector2(1.23,.0)
    w.update(DT)
    check(not w.ranges.tracks.active and not w.ranges.tracks.ready,"a displaced paw cannot unearth a scallop")

func patrol():
    var w=World.new()
    for a in w.ranges.rares.values():
        var info=Wild.book.bestiary[a.kind]
        a.stuck=.51
        w.ranges.steer(w,a,80.,info,DT)
        var index=a.route_index
        w.ranges.steer(w,a,80.,info,DT)
        check(a.stuck==0. and a.route_index==index,a.kind+" blocked leg advances once")
        check(a.kind not in w.ranges.tracks.active,a.kind+" no event in the distance")
    var a=w.ranges.rares.sentinel
    w.ranges.job={"type":"bloom"}
    check(not w.ranges.tracks.free_to_stop(w,a),"nest job has priority")
    w.ranges.job={}
    w.trial={"site":"tide"}
    check(not w.ranges.tracks.free_to_stop(w,a),"trial has priority")
    w.trial={}
    a.ally=true
    check(not w.ranges.tracks.free_to_stop(w,a),"companion continues following")

func storage():
    var raw=Archive.pack(World.new())
    raw.erase("finds")
    var w=Archive.unpack(raw)
    check(w!=null and not w.ranges.tracks.ready,"older archive")
    raw.finds={"sentinel":[88.,0.,0.,.2,1.],"drifter":[2.,[],false],"redwind":[1.,INF,0.,0.,45.],"leviathan":[1.,0.,0.,0.,900.]}
    w=Archive.unpack(raw)
    check(w!=null and not w.ranges.tracks.finds,"invalid data cannot spawn a find")

func _ready():
    get_window().min_size=Vector2i(1440,900)
    for k in OBSERVE:observe(k)
    lagoon()
    hunt()
    interruptions()
    patrol()
    storage()
    print("Rares ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)
