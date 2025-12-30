extends Node
const Sim=preload("res://simulation/simulation.gd")
const Arch=preload("res://simulation/archive.gd")
var checked=0
var faults=0

func check(ok:bool,name:String):
    checked+=1
    if not ok:
        faults+=1
        push_error("Shelters   "+name)

func ready_at(w,id:String):
    var at=w.ranges.dens[id]
    w.settle(at.pos)
    if id not in w.p.visits:w.p.visits.append(id)
    if id not in w.p.kin:w.p.kin.append(id)

func clock_stamp(w)->String:
    var time=floori(w.day*1440.)
    return "Day %d  ·  %02d:%02d"%[w.days,int(time/60),time%60]

func _ready():
    var w=Sim.new()
    var h="nest"
    var s=w.Shelters
    var home=w.nest.pos
    var id="den0"
    var den=w.ranges.dens[id]
    var other="den1"
    var price=s.COST
    var dna=price*w.ranges.dens.size()
    w.player.dna=dna
    check(w.shelter_offer(h).is_empty() and w.shelter_offer("settlement0").is_empty(),"only permanent families")
    check(not w.shelter("unknown") and w.visit_offer("den3").is_empty(),"invalid destinations hidden")
    check(not w.shelter(id) and w.shelter_offer(id).reason=="Reach level 2","rank")
    w.p.stage=1
    w.p.level=2
    w.refresh_stats()
    w.refresh_goals()
    w.settle(den.pos)
    check(not w.shelter(id) and w.shelter_offer(id).reason=="Visit this nest","must visit")
    w.ranges.visit(w,den)
    check(not w.shelter(id) and w.shelter_offer(id).reason.begins_with("Feed"),"trust")
    w.player.fruits=1
    check(w.ranges.nourish(w,id) and w.shelter_offer(id).ready,"nourish to establish trust")
    w.settle(home)
    check(not w.shelter(id),"no remote purchase")
    w.settle(den.pos)
    w.player.dna=price-1
    check(not w.shelter(id) and w.player.dna==price-1,"insufficient balance")
    w.player.dna=dna
    w.battle=1.
    check(not w.shelter(id) and w.player.dna==dna,"combat")
    w.battle=.0
    check(w.shelter(id) and w.p.shelters==[id],"feed path to unlock")
    check(not w.shelter(id) and w.shelter_offer(id).linked and w.player.dna==dna-price,"single charge")
    ready_at(w,other)
    w.p.kin.erase(other)
    w.p.stories=[other+"_fall"]
    check(w.shelter(other),"help path to unlock")
    check(not w.go_to_shelter(other) and w.visit_offer(other).reason=="Already here","cannot travel in place")
    check(w.visit_offer(id).ready and w.visit_offer(h).ready,"can return home or another shelter")
    w.settle(w.sites.ember.pos)
    check(not w.visit_offer(id).ready and not w.go_to_shelter(h),"no travel outside network")
    w.settle(home)
    check(w.visit_offer(id).start==h,"home as origin")
    var journey=w.visit_offer(id)
    var title=w.ranges.dens[id].title
    check(journey.title==title and journey.distance==roundi(home.distance_to(den.pos)),"destination summary")
    w.b.jump=.5
    check(not w.go_to_shelter(id),"airborne")
    w.b.jump=.0
    w.b.swim=true
    check(not w.go_to_shelter(id),"swimming")
    w.b.swim=false
    w.duet={"song":1}
    check(not w.go_to_shelter(id),"duet")
    w.duet={}
    w.ranges.job={"id":"den0"}
    check(not w.go_to_shelter(id),"nest defense")
    w.ranges.job={}
    w.battle=.3
    check(not w.go_to_shelter(id),"battle")
    w.battle=.0
    w.epic.active=true
    check(not w.go_to_shelter(id),"epic")
    w.epic.active=false
    var animal=w.closest_beast(85.,"wild")
    check(animal!=null and not animal.is_empty(),"test resident")
    w.approach(animal.pos,animal,"track")
    check(not w.go_to_shelter(id) and w.command=="track","track lock")
    w.approach(animal.pos,animal,"bite")
    check(not w.go_to_shelter(id) and w.command=="bite","attack lock")
    w.cancel_route()
    animal.aggro=1.
    animal.prey="player"
    check(not w.go_to_shelter(id),"incoming pursuit")
    w.calm(animal)
    w.orders.runner=animal
    check(not w.go_to_shelter(id),"forage lock")
    w.orders.cancel()
    w.special.projectile={"time":.1}
    check(not w.go_to_shelter(id),"spit in flight")
    w.special.projectile={}
    check(w.p.travelTime==.0 and w.player.pos==home,"blocked states leave travel alone")
    w.p.friendships=[animal.kind]
    w.join(animal)
    check(w.party.size()==1,"pack fixture")
    w.day=.998
    w.days=3
    w.ranges.season=2
    w.ranges.status_days[id]=3
    w.ranges.available_jobs.erase(id)
    w.ranges.offer={"id":id}
    w.ranges.history=[id]
    w.ranges.last_seen=id
    w.waypoint={"pos":den.pos}
    w.targeted="grove"
    w.approach(den.pos)
    var minute=w.visit_offer(id).arrival
    check(w.go_to_shelter(id),"depart")
    check(w.days==4 and w.ranges.season==3 and id in w.ranges.available_jobs and minute==clock_stamp(w),"day rollover")
    check(not w.ranges.history and not w.ranges.last_seen,"travel and walking share the same new day")
    check(w.ranges.offer.is_empty() and not w.waypoint and not w.route and not w.targeted and not w.command,"directions cleared")
    check(w.player.pos.distance_to(den.pos)<3.13 and w.party[0].pos.distance_to(den.pos)<8.,"arrive with pack")
    check(w.b.safe>3. and w.b.immunity>0 and w.b.ground==Wild.floor_at(w.player.pos),"safe grounded arrival")
    check(w.player.dna==dna-price*2 and w.p.elapsed==.0 and w.p.distance==.0 and w.p.travelTime>0.,"no free mileage or extra fee")
    var again=Arch.unpack(JSON.parse_string(JSON.stringify(Arch.pack(w))))
    check(again!=null and again.p.shelters==w.p.shelters and again.visit_offer(other).ready,"restore links")
    check(is_equal_approx(again.p.travelTime,w.p.travelTime) and again.days==4,"restore time")
    var save=Arch.pack(again).duplicate(true)
    save.progress.shelters=[id,id,other,"den7","settlement0","nest",123,{}]
    save.progress.travelTime=-14.
    var clean=Arch.unpack(JSON.parse_string(JSON.stringify(save)))
    check(clean.p.shelters==[id,other] and clean.p.travelTime==.0,"no forged links")
    save.progress.erase("shelters")
    save.progress.erase("travelTime")
    var prior=Arch.unpack(JSON.parse_string(JSON.stringify(save)))
    check(not prior.p.shelters and prior.p.travelTime==.0 and prior.shelter_offer(id).ready,"trusted families carry forward")
    var before=w.player.model.duplicate(true)
    for name in w.ranges.dens:
        if name in w.p.shelters:continue
        ready_at(w,name)
        check(w.shelter(name),name+" link")
        check(not w.shelter(name),name+" single purchase")
    check(not w.player.dna and w.p.shelters.size()==w.ranges.dens.size(),"price consistency")
    w.settle(home)
    var total=0
    for name in w.p.shelters+[h]:
        var option=w.visit_offer(name)
        check(option.ready,name+" available")
        check(w.go_to_shelter(name),name+" arrival")
        check(option.arrival==clock_stamp(w),name+" arrival matches quote")
        check(s.nearby(w)==name,name+" within travel radius")
        var d=s.point(w,name)
        var x=w.player.pos
        check(x.distance_to(d.pos)<=3.12 and evades_obstacle(x) and not w.b.swim,name+" no intersection")
        check(w.orders.ready<=w.p.elapsed and w.party[0].pos.distance_to(x)<9.,name+" pack kept")
        total+=option.distance
    check(w.player.model.recursive_equal(before,50),"travel preserves design")
    print("Shelters   ",checked," checks, ",faults," failures   ",w.p.shelters.size()," linked nests   ",total," m")
    get_tree().quit(1 if faults else 0)

func evades_obstacle(pos:Vector2)->bool:
    return Wild.resolve(pos,.48,Wild.floor_at(pos)+.13).distance_to(pos)<.02

