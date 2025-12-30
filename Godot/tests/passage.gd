extends "res://tests/pilot.gd"
const DT=1./30.

func replay(game):
    return Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(game))))

func advance(n:int):
    for i in n:tick(DT)

func passage_frame(tag:String):
    handle_events()
    view.move(DT,true)
    hud.tick(DT)
    await snap("passage-"+tag)

func portrait(j:Dictionary):
    var frozen=j.time
    key(KEY_P)
    tick(.13)
    check("photo pauses the chase",page=="photo" and j.time==frozen)
    if page!="photo":return
    key(KEY_TAB)
    var lens=view.cam
    var center=j.family[0].pos.lerp(j.hunter.pos,.46).lerp(j.family[1].pos,.19)
    lens.frame_point=Wild.point(center,1.43)
    lens.photo_yaw=Wild.aim(-j.axis)+.55
    lens.photo_pitch=.231
    lens.photo_dist=10.14
    panels.photo_mods.photo_fov=43.
    panels.photo_mods.aperture=.113
    update_photo()
    await snap("passage-guard")
    check("family visible in photo",j.family.all(func(a):return a in view.actors.visible_animals))
    check("hunter visible in photo",j.hunter in view.actors.visible_animals)
    check("defense study available",finder.scan(view,w).any(func(row):return row.id=="defense"))
    key(KEY_ESCAPE)
    check("back on the same trail",not page and j.time==frozen and w.ranges.job==j)

func drive():
    var r=w.ranges
    var from=r.dens.den1
    var to=r.dens.den0
    var heading=(to.pos-from.pos).normalized()
    w.p.stage=1
    w.p.level=2
    w.p.elapsed=121.
    w.day+=w.p.elapsed/780.
    r.migrate_time=w.p.elapsed
    r.position_flocks(w,.0,true)
    r.revealed.sentinel=true
    w.p.instincts=["trail","","","",""]
    w.refresh_stats()
    w.refresh_goals()
    w.player.health=w.health_max
    w.started=true
    w.settle(from.pos-heading*6.12)
    w.camera_yaw=Wild.aim(-heading)
    w.player.yaw=Wild.aim(heading)
    advance(14)
    await passage_frame("nearby")
    check("a local invitation",r.offer.get("id")==from.id and r.available_jobs.get(from.id)=="passage")
    hit_key(hud,"invitation")
    check("mark the calling nest",w.waypoint.get("pos")==from.pos)
    w.approach(from.pos)
    for i in 100:
        if not w.route:break
        tick(DT)
    w.context()
    key(KEY_E)
    tick(.061)
    await snap("passage-nest")
    check("E inspects the right nest",page=="den" and panels.selected_den==from.id)
    if page!="den":return
    hit_key(panels,"job")
    advance(16)
    await passage_frame("call")
    var j=r.job
    check("mouse accepts the crossing",not page and j.get("type")=="passage")
    if j.get("type")!="passage":return
    var original=w.p.events
    var residents=w.animals.size()-1
    var first=j.family[0]
    var young=j.family[1]
    var host=j.family[2]
    var before=from.young.size()
    key(KEY_2)
    check("call gathers the family",j.phase=="walk" and not w.duet)
    advance(38)
    await passage_frame("family")
    for i in 75:
        if w.cooldown.sing<=0.:break
        tick(DT)
    hit_key(hud,"sing")
    check("a second song follows on foot",not w.route.is_empty())
    for i in ceili((j.length*.46/3.5+5.)/DT):
        if j.phase=="guard":break
        tick(DT)
    check("meet the hunter",j.phase=="guard" and not w.route)
    if j.phase!="guard":return
    for i in 55:
        if j.hunter.bite>0. and j.hunter.bite<.227:break
        tick(DT)
    check("parents between the yearling and danger",first.mode=="guard" and host.mode=="cover" and young.mode=="shelter")
    check("family stays out of combat",not w.legal(first) and not w.legal(young) and not w.legal(host))
    await passage_frame("ambush")
    advance(25)
    for i in 115:
        if j.hunter.bite>0. and j.hunter.bite<.224:break
        tick(DT)
    await portrait(j)
    key(KEY_2)
    check("draw it away with a call",j.phase=="lead" and j.hunter.prey=="player")
    if j.phase!="lead":return
    var hp=w.player.health
    var seen=false
    for i in 345:
        if j.phase!="lead":break
        var direction=(j.target.pos-w.player.pos).normalized()
        tick(DT,direction.rotated(view.cam.heading),true)
        if i==19:await passage_frame("lure")
        if j.hunter.mode=="windup" and not seen:
            seen=true
            key(KEY_3)
    check("hunter chases and breaks off",j.phase=="home" and j.hunter.retreat>0. and not w.live(j.hunter))
    if j.phase!="home":return
    check("a viable peaceful path",j.hunter.hp==Wild.book.bestiary[j.hunter.kind].health and hp==w.player.health)
    for i in 60:
        if w.cooldown.sing<=0.:break
        tick(DT)
    hit_key(hud,"sing")
    advance(24)
    await passage_frame("arrival")
    for i in ceili((j.length*.54/3.5+8.)/DT):
        if not r.job:break
        tick(DT)
    check("settle at the second nest",not r.job and first.den==to.id and young.den==to.id and host.den==to.id)
    if r.job:return
    advance(18)
    await passage_frame("safe")
    check("residents conserved",w.animals.size()==residents and from.young.size()==before-1 and from.young.size()>0)
    check("ordinary actors restored",not first.has("crossing") and not w.actors.has(j.hunter.id))
    check("one event credit",w.p.events==original+1 and from.id+"_passage" in w.p.stories)
    check("memories at both nests",to.title in r.passage.memory(w,from.id) and from.title in r.passage.memory(w,to.id))
    w.interact(to)
    for i in 90:
        if page:break
        tick(DT)
    tick(.067)
    check("visit the shelter",page=="den" and panels.selected_den==to.id)
    check("the new residents vouch for their escort",w.Shelters.trusted(w.p,to.id) and not to.id in w.p.kin)
    if page:
        await snap("passage-shelter")
        key(KEY_ESCAPE)
    var berry=w.foods.back()
    check("real starberry",berry.type=="berry" and berry.id=="refuge_"+from.id and w.live(berry))
    check("patch in the garden",berry in view.garden.active_food)
    if berry.type!="berry":return
    w.interact(berry)
    for i in 125:
        if not w.live(berry):break
        tick(DT)
    check("harvest at the shelter",berry.timer>64. and w.player.stamina>=99.)
    var saved=replay(w)
    check("stored population",saved.actors[first.id].den==to.id and saved.actors[young.id].den==to.id and first.id not in saved.ranges.dens[from.id].adults)
    check("remember the harvest",saved.foods.back().id==berry.id and saved.foods.back().timer>=64.)
    saved.settle(from.pos)
    check("no second transfer",not saved.ranges.begin(saved,from.id,"passage"))
    var again=replay(saved)
    check("no duplicate arrivals",again.foods.size()==w.foods.size() and again.ranges.dens[to.id].young.size()==to.young.size())
    var ripe=again.foods.back()
    ripe.timer=.086
    again.started=true
    again.update(.14)
    check("normal berry regrowth",again.live(ripe) and ripe in again.broods.family(again,again.ranges.dens[to.id]).plants)

# Start with a normal day, the real terrain and a friend of the same species
# as the moving household. No actor positions are changed on the crossing.
func crossing(id:String,tactic:String):
    var g=World.new()
    var r=g.ranges
    var from=r.dens[id]
    var to=r.dens[r.passage.TRAILS[id][0]]
    g.p.stage=2
    g.p.level=3
    g.p.elapsed=32.
    g.p.friendships=[from.kind]
    if tactic=="pounce":
        g.player.model.form.feet="claws"
        g.p.friendships.append(r.passage.TRAILS[id][1])
    g.player.fruits=3
    g.refresh_stats()
    g.refresh_goals()
    g.settle(from.pos-(to.pos-from.pos).normalized()*2.42)
    g.started=true
    g.call_ally(from.kind)
    for i in 12:g.update(DT)
    var initial=g.animals.size()
    var old=from.young.size()
    var guests=to.young.size()
    check(id+" offered",r.offer.get("id")==id and r.available_jobs.get(id)=="passage")
    check(id+" accepted",r.begin(g,id) and r.job.type=="passage")
    if r.job.get("type")!="passage":return
    var j=r.job
    var crew=j.family
    var hunter=j.hunter
    check(id+" active companions stay separate",g.party.size()==1 and g.party[0] not in crew and not g.orders.option(g))
    var previous=crew.map(func(a):return a.pos)
    var gap=.0
    var step=.0
    var dry=true
    var phases={}
    var whistle=false
    var leapt=false
    var progress=.0
    if tactic=="pounce":
        check(id+" protect the family",g.special.active=="pounce" and g.special.barred(g,"pounce") and g.special.should_ignore(g,crew[1],false))
    g.act("sing")
    for frame_idx in ceili((j.total+1.)/DT):
        if not r.job or g.down:break
        var first=not phases.has(j.phase)
        phases[j.phase]=true
        match j.phase:
            "walk","home":
                if not g.route and g.cooldown.sing<=0.:g.act("sing")
            "guard":
                if not g.route:
                    if tactic=="pounce" and not leapt:
                        if first:check(id+" single intruder",not g.special.barred(g,"pounce") and not g.special.should_ignore(g,hunter,false) and g.special.should_ignore(g,crew[0],false))
                        if g.player.pos.distance_to(hunter.pos)>6.85:
                            var to_prey=g.player.pos-hunter.pos
                            g.approach(hunter.pos+to_prey.normalized()*4.87)
                        elif g.b.jump<=.06:
                            g.act("technique")
                            leapt=g.special.action=="pounce" and g.special.goal.get("id")==hunter.id
                    elif tactic in ["bite","pounce"]:g.act("bite")
                    elif tactic=="fruit":g.act("offer")
                    else:g.act("sing")
            "lead":
                if first:g.approach(j.target.pos)
                if not whistle and g.orders.option(g)=="cover":
                    g.act("pack")
                    whistle=g.orders.shelter
                progress=maxf(progress,hunter.pos.distance_to(j.stop))
        g.update(DT,Vector2.ZERO,true)
        g.events.clear()
        for k in crew.size():
            var a=crew[k]
            step=maxf(step,previous[k].distance_to(a.pos))
            previous[k]=a.pos
            if a.swim or Wild.soil(a.pos)<-.24:dry=false
        gap=maxf(gap,crew[0].pos.distance_to(crew[1].pos))
    check(id+" reached shelter by "+tactic,not r.job and not g.down and id in r.passage.settlers)
    if id not in r.passage.settlers:
        print("Stopped at ",j.phase," on ",id," with ",g.player.pos," and ",previous," ",j.reason," at ",j.time," s / ",j.total," with ",g.route.size()," route points left")
        return
    check(id+" dry land without warps",dry and step<.81 and gap<9.)
    check(id+" full journey",phases.has("walk") and phases.has("guard") and phases.has("home"))
    check(id+" surviving hunter",hunter.hp>0 and not g.p.defeated and not g.actors.has(hunter.id))
    if tactic=="call":check(id+" runs with pack in cover",whistle and progress>8.62 and phases.has("lead"))
    if tactic=="pounce":check(id+" leapt at ambusher",leapt and g.cooldown.technique<5.)
    if tactic in ["bite","pounce"]:check(id+" hunter driven off",hunter.hp<=Wild.book.bestiary[hunter.kind].health*.54)
    check(id+" fair exchange",g.player.fruits==(3 if tactic=="fruit" else 4) and g.p.events==1)
    check(id+" no duplicate residents",g.animals.size()==initial and from.young.size()==old-1 and to.young.size()==guests+1)
    var f=g.foods.back()
    check(id+" accessible fruit",f.id=="refuge_"+id and Wild.soil(f.pos)>.1 and g.broods.clear_path(to.pos,f.pos,.61))
    var restored=replay(g)
    check(id+" remembers these residents",restored.actors[crew[0].id].den==to.id and restored.actors[crew[1].id].den==to.id)
    check(id+" same daily cycle",id not in restored.ranges.available_jobs and restored.ranges.available_jobs.has(to.id))

func interruptions():
    var g=World.new()
    var r=g.ranges
    var origin=r.dens.den1.pos
    g.p.elapsed=32.
    g.settle(origin)
    g.started=true
    g.update(.41)
    check("early campaign undisturbed",r.available_jobs.den1!="passage")
    g.p.stage=3
    g.p.level=4
    g.refresh_stats()
    r.begin(g,"den1","bloom")
    g.update(.31)
    check("cannot replace a live encounter",r.job.type=="bloom" and not r.begin(g,"den1","passage"))
    r.finish(g,false)
    g.settle(r.dens.den0.pos)
    check("only compatible dens",not r.begin(g,"den0","passage"))
    g.settle(origin)
    g.update(.41)
    var saved=replay(g)
    check("invitation survives reload",saved.ranges.available_jobs.den1=="passage" and saved.ranges.passage.next_offer>saved.p.elapsed+120.)
    check("no extra actor before acceptance",saved.animals.size()==g.animals.size() and not saved.ranges.job)
    check("begin after the ordinary job",r.begin(g,"den1") and r.job.type=="passage")
    if r.job.get("type")!="passage":return
    var j=r.job
    var first=j.family[0]
    var hp=first.hp
    g.p.friendships.append(first.kind)
    g.strike(first,999.)
    g.join(first)
    check("protected parent",not first.ally and first.hp==hp and not g.legal(first))
    g.recall()
    check("no recall shortcut",g.player.pos.distance_to(origin)<.01 and r.job)
    g.act("sing")
    var far=g.sites.tide.pos
    g.settle(far)
    check("cannot overlap a trial",not g.begin_trial("tide") and not g.trial)
    g.update(1.12)
    check("countdown on separation",j.lost>1. and "Return" in j.info.task and "6 s" in j.info.task)
    g.settle(origin)
    g.update(.064)
    check("regain the trail",not j.lost and j.info.task==j.prompt)
    g.settle(far)
    g.update(6.67)
    check("full grace period",r.job and j.lost>6. and "1 s" in j.info.task)
    var at=first.pos
    g.events.clear()
    g.update(.376)
    check("specific failure",not r.job and g.events.any(func(e):return e.event=="toast" and "lost your scent" in e.label))
    check("release without snapping",first.pos.distance_to(at)<3.1 and not first.has("crossing") and not g.actors.has(j.hunter.id))
    check("no payment on failure",not g.p.events and r.available_jobs.den1=="passage" and not r.passage.settlers)
    g.settle(origin)
    if not r.begin(g,"den1"):check("retry after separation",false);return
    r.job.time=.02
    g.events.clear()
    g.update(.042)
    check("time failure and retry",not r.job and g.events.any(func(e):return e.event=="toast" and "Time ran out" in e.label))
    if not r.begin(g,"den1"):check("retry after timeout",false);return
    g.b.immunity=.0
    g.damage(9999.,"hunger")
    check("rescue releases the family",g.down and not r.job and not g.animals.any(func(a):return a.has("crossing") or a.has("ambush")))

func test_lineage():
    var g=World.new()
    var raw=Archive.pack(g)
    raw.version=1
    var old=Archive.unpack(raw)
    check("version one unaffected",not old.ranges.passage.settlers and old.foods.size()==g.foods.size())
    raw.progress.stage=2
    raw.progress.stories=["den0_passage","den1_passage","den1_passage"]
    raw.settlers={"den1":"den5p0","den0":null}
    raw.crossings={"nests":[null,1,"den0","den1","den9"],"wait":"bad"}
    var clean=Archive.unpack(raw)
    check("no foreign parent",clean.ranges.passage.settlers.den1 in g.ranges.dens.den1.adults and clean.actors.den5p0.den=="den5")
    check("one legitimate change",clean.foods.size()==g.foods.size()+1 and clean.p.stories==["den1_passage"])
    check("no impossible jobs",clean.ranges.available_jobs.den0!="passage" and clean.ranges.available_jobs.den1!="passage" and clean.ranges.available_jobs.den9=="passage")
    # Completed passage is a relationship for both families, independently
    # of visits to unrelated nests, hunger, the runner's pack or donations.
    check("arrival before a visit",not clean.Shelters.trusted(clean.p,"den0"))
    clean.p.visits=["den0","den1","den3","den4"]
    check("both families remember",clean.Shelters.trusted(clean.p,"den1") and clean.Shelters.trusted(clean.p,"den0"))
    check("no unrelated trust",not clean.Shelters.trusted(clean.p,"den3") and not clean.Shelters.trusted(clean.p,"den4"))
    clean.player.dna=80
    clean.refresh_goals()
    clean.settle(clean.ranges.dens.den0.pos)
    check("real purchase needs no feeding",clean.shelter("den0") and clean.player.dna==45 and not clean.p.kin)
    var after=replay(clean)
    check("crossing and shelter saved together",after.p.shelters==["den0"] and after.player.dna==45 and after.Shelters.trusted(after.p,"den1"))
    raw.settlers=null
    raw.crossings=["bad"]
    for id in g.ranges.passage.TRAILS:raw.progress.stories.append(id+"_passage")
    var all=replay(Archive.unpack(raw))
    check("all routes persist together",all.ranges.passage.settlers.size()==6 and all.foods.size()==g.foods.size()+6 and all.animals.size()==g.animals.size())

func flight():
    await entered_world
    manual_mode=true
    tick(.016)
    await drive()
    if not visual:
        var difficulty=Wild.settings.difficulty
        Wild.settings.difficulty="Wild"
        interruptions()
        test_lineage()
        var trails=w.ranges.passage.TRAILS.keys()
        for i in trails.size():crossing(trails[i],["bite","fruit","call"][i%3])
        crossing(trails[0],"pounce")
        Wild.settings.difficulty=difficulty
    print("Passage ",checks," checks, ",errors," failures")
    quit_safely(true)
