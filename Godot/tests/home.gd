extends Node
const World=preload("res://simulation/simulation.gd")
const Archive=preload("res://simulation/archive.gd")
const Population=preload("res://world/population.gd")
const DT=1./30.
var checks=0
var failures=0

func check(value:bool,label:String):
    checks+=1
    if not value:
        failures+=1
        push_error("Home check failed "+label)

func home(level:int)->World:
    var w=World.new()
    w.p.level=level
    w.p.stage=level-1
    w.refresh_stats()
    w.refresh_goals()
    w.player.fruits=5
    w.settle(w.nest.pos)
    return w

func packed(w:World)->Dictionary:
    return JSON.parse_string(JSON.stringify(Archive.pack(w)))

func use(w:World)->bool:
    if w.b.rest>0.:w.update(w.b.rest+.01)
    w.events.clear()
    w.act("use")
    return w.events.any(func(e):return e.event=="home")

func tending():
    var w=home(1)
    w.player.health=14.
    w.player.stamina=8.
    w.player.food=32.
    check(not use(w) and w.family_count==0 and not w.gift_ready,"level one rests without a panel")
    check(w.player.health==w.health_max and w.player.stamina==100. and w.player.food==84.,"ordinary recovery")
    check(not w.upgrade_home(1) and w.player.fruits==5,"no early spend")
    w=home(2)
    w.player.fruits=0
    w.player.health=1.
    check(use(w) and w.player.health==w.health_max,"rest before showing the nursery")
    var option=w.next_upgrade()
    check(option.tier==1 and option.level==2 and option.price==1,"first offer")
    check(not option.ready and not option.reason.is_empty() and not w.upgrade_home(1),"empty pouch")
    w.player.fruits=4
    check(use(w) and w.player.fruits==4 and not w.family_count,"closing the panel spends nothing")
    check(not w.upgrade_home(2),"no skipping the first egg")
    w.settle(w.nest.pos+Vector2.RIGHT*5.)
    check(not w.upgrade_home(1),"must remain at home")
    w.settle(w.nest.pos)
    w.battle=5.
    check(not use(w) and not w.upgrade_home(1),"no tending during combat")
    w.battle=0.
    w.ranges.job={"id":"den1"}
    check(not w.upgrade_home(1),"no tending during an encounter")
    w.ranges.job={}
    w.trial={"site":"star"}
    check(not w.upgrade_home(1),"no tending during trials")
    w.trial={}
    w.down=true
    check(not w.upgrade_home(1),"no tending when down")
    w.down=false
    w.save_pending=false
    var adults=w.animals.size()
    check(w.next_upgrade().ready and w.upgrade_home(1),"hatch")
    check(w.p.nursery==1 and w.family_count==1 and w.player.fruits==3 and w.player.food==100.,"first yearling cost and meal")
    check(w.animals.size()==adults and not w.party and not w.p.kin,"family stays outside packs and wild broods")
    check(w.save_pending and w.p.records[0].icon=="egg","hatching is recorded")
    check(not w.upgrade_home(1) and w.player.fruits==3,"stale button cannot pay twice")
    w=Archive.unpack(packed(w))
    check(w.family_count==1 and not w.gift_ready,"single hatch survives a save")
    w.player.food=38.
    check(use(w) and w.player.food==100. and w.player.fruits==3,"family meal on return")
    option=w.next_upgrade()
    check(option.tier==2 and option.price==2 and option.level==3 and not option.ready,"second offer")
    w.p.stage=2
    w.p.level=3
    check(w.next_upgrade().needs_visit and not w.upgrade_home(2),"visit a neighboring nest")
    var den=w.ranges.dens.den1
    w.settle(den.pos)
    w.interact(den)
    w.settle(w.nest.pos)
    check("den1" in w.p.visits and not w.next_upgrade().needs_visit,"visiting is enough")
    check(w.upgrade_home(2) and w.player.fruits==1 and w.family_count==2,"raise a second yearling")
    check(w.next_upgrade().is_empty() and not w.upgrade_home(2) and w.player.fruits==1,"no third purchase")
    return w

func foraging(w:World):
    check(w.gift_ready and not use(w),"no panel after both upgrades")
    check(w.player.fruits==2 and not w.gift_ready and w.p.gatherDay==w.days,"collect a sunfruit")
    use(w)
    check(w.player.fruits==2,"one gift per day")
    w=Archive.unpack(packed(w))
    check(w.family_count==2 and not w.gift_ready and not use(w) and w.player.fruits==2,"saving cannot renew the gift")
    w.day=.99999
    w.update(.1)
    check(w.days==2 and w.gift_ready,"new day")
    w.player.fruits=9
    use(w)
    check(w.gift_ready and w.player.fruits==9,"the full pouch leaves a gift waiting")
    w=Archive.unpack(packed(w))
    check(w.gift_ready,"waiting fruit survives a save")
    w.player.fruits=8
    use(w)
    check(w.player.fruits==9 and not w.gift_ready,"take the waiting fruit")
    w.p.stage=5
    w.p.level=6
    check(not use(w) and w.p.finished and w.family_count==3,"one interaction gathers all three")
    w.player.fruits=5
    use(w)
    check(w.player.fruits==5,"the finale keeps today's collection")

func legacy():
    var w=home(6)
    check(w.next_upgrade().is_empty() and not use(w) and w.p.finished,"skip all optional spending")
    check(w.player.fruits==5 and w.family_count==3 and w.gift_ready,"free finale grants both upgrades")
    var save=packed(w)
    save.progress.erase("nursery")
    save.progress.erase("gatherDay")
    var old=Archive.unpack(save)
    check(old.family_count==3 and old.p.nursery==2 and old.gift_ready,"completed legacy lineages keep three youngsters")
    save.progress.stage=2
    old=Archive.unpack(save)
    check(not old.family_count and old.next_upgrade().tier==1,"unfinished legacy lineages can hatch")
    save.progress.nursery="2"
    save.progress.gatherDay={}
    check(Archive.unpack(save).family_count==0,"ignore malformed nursery data")
    save.progress.nursery=9
    check(Archive.unpack(save).family_count==1,"second yearling needs a visit")
    save.progress.visits=["den1"]
    old=Archive.unpack(save)
    check(old.family_count==2 and old.gift_ready,"cap nursery and ignore malformed day")

func animate_family(group:Population,w:World,frames:int):
    for j in frames:
        w.clock+=DT
        group.player(w,DT)

func population():
    var w=home(3)
    var group=Population.new()
    add_child(group)
    group.setup(w)
    group.player(w,DT)
    check(group.family.is_empty(),"empty nest")
    w.p.visits=["den1"]
    w.upgrade_home(1)
    group.player(w,DT)
    check(group.family.size()==1 and not group.family[0].visible,"wait for the shell to open")
    var first=group.family[0]
    animate_family(group,w,20)
    check(first.visible and first.air>.9 and first.position.y>first.surface_y+.8,"first yearling clears the rim")
    animate_family(group,w,16)
    check(first.air==0. and group.hatching.is_empty(),"first yearling lands")
    check(first.body.mesh==group.hero.body.mesh and first.scale.x<.5,"young inherit a smaller version of the player")
    var model=w.player.model.duplicate(true)
    model.form.mouth="fangs"
    w.player.dna=100
    check(w.evolve(model,"Reed"),"evolve the parent")
    group.grow(w)
    check(first.g.form.mouth=="fangs" and first.body.mesh==group.hero.body.mesh,"mirror a new trait")
    w.upgrade_home(2)
    group.player(w,DT)
    check(group.family.size()==2 and first==group.family[0],"second yearling joins the first")
    animate_family(group,w,36)
    w.act("use")
    w.update(.58)
    group.player(w,DT)
    check(group.family.all(func(cub):return cub.call_amt>.4),"answer a rest")
    w.update(1.)
    w.free_song()
    w.update(.47)
    group.player(w,DT)
    check(group.family.all(func(cub):return cub.call_amt>.6),"echo a song")
    w.day=.9
    w.settle(w.nest.pos+Vector2.RIGHT*6.5)
    animate_family(group,w,62)
    check(group.family.all(func(cub):return cub.asleep and cub.walking==0.),"settle for the night")
    w.day=.44
    w.settle(w.nest.pos+Wild.dir(Population.NURSERY_ANGLES[0])*6.3)
    animate_family(group,w,7)
    check(first.walking>.5 and not first.asleep,"trot out to greet a parent")
    animate_family(group,w,52)
    check(Wild.pos(first.position).distance_to(w.nest.pos)>4.,"greet outside the nest")
    w.settle(w.nest.pos)
    w.p.stage=5
    w.complete()
    animate_family(group,w,58)
    check(group.family.size()==3,"third yearling at the finale")
    for cub in group.family:
        check(cub.pose.all(func(j):return j.is_finite()) and is_equal_approx(cub.position.y,Wild.floor_at(Wild.pos(cub.position))),"grounded family pose")
    w.settle(w.nest.pos+Vector2.RIGHT*32.)
    group.player(w,DT)
    check(group.family.all(func(cub):return not cub.visible),"hide family from distant views")
    group.queue_free()

func entrances():
    var w=home(2)
    var group=Population.new()
    add_child(group)
    group.setup(w)
    group.player(w,DT)
    Wild.settings.reduce_motion=true
    w.upgrade_home(1)
    group.player(w,DT)
    check(group.family[0].visible and group.hatching.is_empty(),"reduced motion shows the yearling directly")
    Wild.settings.reduce_motion=false
    group.queue_free()
    w=Archive.unpack(packed(w))
    group=Population.new()
    add_child(group)
    group.setup(w)
    group.player(w,DT)
    check(group.family.size()==1 and group.family[0].visible and group.hatching.is_empty(),"loading skips the entrance")
    group.queue_free()

func _ready():
    var w=tending()
    foraging(w)
    legacy()
    population()
    entrances()
    print("Home ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)
