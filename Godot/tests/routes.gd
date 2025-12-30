extends "res://tests/campaign.gd"
# Two additional overland campaigns. Use the movement and song controls
# from the original pilot, but keep these branch saves entirely in memory.
var branch=""

func round_trip():
    var state=JSON.parse_string(JSON.stringify(Arch.pack(w)))
    var next=Arch.unpack(state)
    if not next:check(false,"restore "+branch);return
    check(next.p.stage==w.p.stage and next.p.first_route==w.p.first_route and next.p.tracked_goal==w.p.tracked_goal,"chapter and branch")
    check(next.p.blooms==w.p.blooms and next.p.fossils==w.p.fossils and next.p.milestones.recursive_equal(w.p.milestones,16),"earned objectives")
    check(next.player.owned==w.player.owned and next.player.dna==w.player.dna,"parts and budget")
    check(next.player.pos.distance_to(w.player.pos)<.21 and next.party.size()==w.party.size(),"position and companions")
    check(next.p.shelters==w.p.shelters and next.p.stories==w.p.stories and next.p.practiced==w.p.practiced,"activities")
    check(next.p.suggested_trial==w.p.suggested_trial and next.replay_tide.available()==w.replay_tide.available(),"guidance and race")
    w=next

func brood():
    check(w.track_goal(2),"choose a family")
    var den=w.ranges.dens[w.marker().id]
    go(den.pos)
    w.interact(den)
    if not w.ranges.begin(w,den.id):check(false,"accept lost yearling");return
    var job=w.ranges.job
    check(job.type=="stray","first family")
    for i in 2300:
        if not w.ranges.job:break
        var gap=job.target.pos-w.player.pos
        if not job.started and gap.length()<4.:w.act("hail")
        tick(1,gap.normalized() if gap.length()>1. else Vector2.ZERO)
    check(w.p.first_route=="events" and w.p.events==1 and not w.ranges.job,"lead yearling home")
    if error:return
    go(den.pos)
    check(w.shelter(den.id),"link this shelter")
    tick(4)
    round_trip()
    check(w.go_to_shelter("nest"),"return from the shelter")
    tick(10)

func practice():
    check(w.track_goal(3),"choose body moves")
    for id in ["pounce","dance"]:
        for j in 6:
            if w.special.active==id:break
            w.act("cycle")
            tick(4)
        check(w.special.active==id,"cycle to "+id)
        if error:return
        for j in 4:
            var mark=w.marker()
            if not mark.has("actor_id"):check(false,"practice target");return
            var a=w.actors[mark.actor_id]
            var radius=5.48 if id=="pounce" else 4.64
            for i in 820:
                var gap=a.pos-w.player.pos
                if gap.length()<=radius and w.cooldown.technique<=0. and w.b.jump<=0.:break
                tick(1,gap.normalized() if gap.length()>radius else Vector2.ZERO,true)
            w.camera_yaw=Wild.aim(w.player.pos-a.pos)
            w.select(a)
            w.act("technique")
            tick(120)
            if id in w.p.practiced:break
        check(id in w.p.practiced,"proved "+id)
        if error:return
    check(w.p.first_route=="practice","move branch")
    round_trip()

func opening():
    for i in 2:to_mark()
    if not w.p.met:to_mark()
    check(w.p.stage==1,"survival")
    if not w.p.friends:to_mark()
    check(w.p.friends>=1,"first bond")
    if error:return
    var body=w.player.model.duplicate(true)
    body.decorations.append(Genome.ornament("strider",true,0))
    body.decorations.append(Genome.ornament("maw",false,1))
    body.form.tail="lantern"
    check(w.evolve(body,"Kael") and w.p.stage==2,"adapt")
    round_trip()
    if branch=="events":brood()
    else:practice()
    if error:return
    for i in 12:
        if w.p.stage>=3:break
        if w.guide.get("kind")!="discover":check(false,"only shared task remains");return
        to_mark()
    check(w.p.stage==3 and not w.p.fossils and w.p.first_route==branch,"no fossil detour")
    check(w.p.milestones["2"][branch]>0 and w.p.tracked_goal==-1,"chapter recorded")
    round_trip()

func gifts():
    for i in 9:
        if w.player.fruits>=7:return
        var food=w.closest_food(150,"sunfruit")
        if not food:check(false,"enough sunfruit");return
        var initial=w.player.fruits
        w.approach(food.pos,food)
        for j in 2410+ceili(w.player.pos.distance_to(food.pos)*26.):
            if w.player.fruits!=initial:break
            tick()
        check(w.player.fruits>initial,"stock a gift")

func battle():
    var side=Vector2.ZERO
    for i in 2200:
        if not w.trial or w.down:break
        var a=w.trial.target
        var g=w.guardian
        var gap=a.pos-w.player.pos
        var dir=gap.normalized() if gap.length()>w.use_range(a,"bite")*.86 else Vector2.ZERO
        if a.mode=="windup":
            if a.timer>.42:side=Vector2.ZERO
            else:
                if side==Vector2.ZERO:
                    side=Wild.dir(a.yaw).orthogonal()
                    if side.dot(w.player.pos-w.sites[w.trial.site].pos)>0.:side=-side
                dir=side
        if a.mode=="lunge":dir=side
        if g.jump_now(w,a) and not w.b.jumps:w.act("jump")
        if g.exposed and w.cooldown.bite<=0.:w.act("bite")
        tick(1,dir)
    check(not w.down and not w.trial,"guardian tactics")

func journey():
    check(w.guide.site=="tide","coastal suggestion")
    go(w.sites.tide.pos)
    if not w.begin_trial("tide"):check(false,"start race");return
    for i in 2100:
        if not w.trial:break
        tick(1,(w.course[w.trial.gate]-w.player.pos).normalized(),true)
    check(w.p.bestTime>0 and w.replay_tide.available() and "fins" in w.player.owned,"finish race")
    round_trip()
    check(w.guide.site=="grove","glade suggestion")
    go(w.sites.grove.pos)
    if not w.begin_trial("grove"):check(false,"grove");return
    answer()
    round_trip()
    check(w.guide.site=="ember" and "antlers" in w.player.owned,"ridge suggestion")
    w.recall()
    tick(12)
    var peaceful=branch=="events"
    if peaceful:gifts()
    for site in ["ember","star"]:
        if error:return
        check(w.guide.site==site,"next trial "+site)
        go(w.sites[site].pos)
        if not w.begin_trial(site,peaceful):check(false,"start "+site);return
        if peaceful:answer()
        else:battle()
        check(site in w.p.blooms and Wild.book.trials[site].part in w.player.owned,"guardian prize "+site)
        round_trip()
    check(w.p.stage==5,"return home")
    w.recall()
    tick(11)
    w.act("use")
    check(w.p.stage==6 and w.p.finished,"brood hatches")
    round_trip()
    check(not w.p.fossils and w.p.first_route==branch and w.p.milestones.size()==6,"complete campaign history")
    print(branch,"   ",roundi(w.p.distance)," m   ",w.p.seen.size()," species   ",w.player.dna," DNA")

func _ready():
    var prior=Wild.settings.difficulty
    for route in ["events","practice"]:
        branch=route
        Wild.settings.difficulty="Normal" if branch=="events" else "Wild"
        w=Sim.new()
        opening()
        if not error:journey()
        if error:break
    Wild.settings.difficulty=prior
    print("Routes ",checks," checks, ",int(error)," failures")
    get_tree().quit(int(error))
