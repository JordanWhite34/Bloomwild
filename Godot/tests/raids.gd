extends "res://tests/pilot.gd"
const DT=1./30.

func round_trip(g):
    return Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(g))))

# A fully peaceful 1.5 lineage, with the other seven photographs on file.
func completed():
    var g=World.new()
    g.p.stage=6
    g.p.seen=Wild.book.species.duplicate()
    g.p.friendships=g.p.seen.duplicate()
    g.p.friends=g.p.friendships.size()
    g.p.kin=g.ranges.ids.duplicate()
    g.p.visits=g.ranges.ids.duplicate()
    g.p.zones=Wild.regions.duplicate()
    g.p.blooms=g.sites.keys()
    g.p.trophies=g.ranges.rares.keys()
    g.p.nursery=2
    g.player.fruits=4
    for id in g.ranges.passage.TRAILS:g.p.stories.append(id+"_passage")
    g.p.events=g.p.stories.size()
    for id in Research.GUIDE:
        if id=="defense":continue
        var subject=Research.GUIDE[id].plate
        if not subject:subject="yearling" if id=="home" else "veilray"
        g.p.studies[id]={"day":1,"region":"meadow","subject":subject}
    return round_trip(g)

func advance(n:int):
    for i in n:tick(DT)

func photograph(j:Dictionary,guard:Dictionary,threat:Dictionary):
    var frozen=j.time
    key(KEY_P)
    tick(.13)
    check("camera pauses the raid",page=="photo" and j.time==frozen)
    if page!="photo":return
    var lens=view.cam
    var focus_point=guard.pos.lerp(threat.pos,.32)
    lens.frame_point=Wild.point(focus_point,.91)
    lens.photo_pitch=.224
    lens.photo_dist=8.81
    panels.photo_mods.photo_fov=43.
    panels.photo_mods.aperture=.084
    finder.requested="defense"
    for offset in [1.46,-1.42,.86,-.72,2.14,-2.18]:
        lens.photo_yaw=guard.yaw+offset
        update_photo()
        if "defense" in finder.best:break
    check("guard and raider on scene",guard in view.actors.visible_animals and threat in view.actors.visible_animals)
    var entry=panels.journal.entry()
    check("eligible photograph",entry.get("id")=="defense" and entry.subject==guard.kind)
    if entry.get("id")=="defense":
        var before=w.player.dna
        await snap("raided-nest-study")
        key(KEY_TAB)
        await snap("raided-nest-guard")
        if visual:
            key(KEY_ENTER)
            for i in 20:
                await get_tree().process_frame
                if not capturing:break
            check("saved photograph",FileAccess.file_exists(last_photo_path))
        else:
            var still=Image.create(144,90,false,Image.FORMAT_RGB8)
            still.fill(Color("98dbc0"))
            Research.file(w,entry,still)
        check("finish the album",w.p.studies.size()==8 and w.player.dna==before+Research.GUIDE.defense.pay+Research.COMPLETE)
        check("no repeat reward",Research.file(w,entry,null)==0)
    key(KEY_ESCAPE)
    check("back to the same raid",not page and w.ranges.job==j and j.time==frozen)

func report():
    load_world(completed())
    var r=w.ranges
    check("allied with every species",w.p.friendships.size()==Wild.book.species.size() and w.p.kin.size()==r.ids.size())
    check("settled every family",r.passage.settlers.size()==6 and w.p.studies.size()==7)
    tick(.04)
    key(KEY_J)
    await get_tree().process_frame
    hit_key(panels,"list:Studies")
    await get_tree().process_frame
    hit_key(panels,"study:defense")
    await snap("raided-nest-guide")
    hit_key(panels,"locate-study")
    await snap("raided-nest-map")
    var point=panels.selected_point
    var den=r.dens.den2
    check("nearest repeatable raid",page=="map" and point.get("pos")==den.pos and r.available_jobs.get(den.id)=="defend")
    hit_key(panels,"travel")
    for i in 320:
        if not w.route:break
        tick(DT)
    w.context()
    check("arrive at a real nest",w.player.pos.distance_to(den.pos)<.4 and w.near.get("id")==den.id)
    key(KEY_E)
    tick(.06)
    await snap("raided-nest-invitation")
    check("inspect on foot",page=="den" and panels.selected_den==den.id)
    if page!="den":return
    hit_key(panels,"job")
    advance(100)
    var j=r.job
    check("daily encounter",j.get("type")=="defend" and not w.broods.patrol and not w.broods.groups)
    if j.get("type")!="defend":return
    var group=w.broods.defense
    var guard=group.parents.filter(func(a):return a.mode=="guard")
    var cover=group.parents.filter(func(a):return a.mode=="cover")
    check("two approaches guarded",guard.size()==2 and cover)
    check("young in shelter",group.young.all(func(a):return a.mode=="shelter" and (a.pos-den.pos).dot(group.flank)>1.4))
    check("active raid stays marked",Research.target(w,"defense").pos==den.pos)
    if not guard:return
    var a=guard.front()
    var hunter=w.actors[group.posts[a.id].hunter]
    var hp=a.hp
    w.strike(a,999.)
    check("adults protected",a.hp==hp and not w.legal(a))
    for i in 270:
        if hunter.pos.distance_to(a.pos)<3.15:break
        tick(DT)
    check("warn on approach",hunter.id in group.warned and j.shells==4)
    check("closer to hunter than young",group.young.all(func(y):return y.pos.distance_to(hunter.pos)>a.pos.distance_to(hunter.pos)+1.))
    await snap("raided-nest-approach")
    await photograph(j,a,hunter)
    var fruit=w.player.fruits
    var jobs=w.p.events
    for i in 2:
        key(KEY_R)
        for k in 270:
            if not r.job or j.count>i:break
            tick(DT)
        if not i:
            advance(12)
            check("cover follows remaining hunter",j.count==1 and group.parents.filter(func(parent):return parent.mode=="guard").size()==1)
    check("peaceful relief",not r.job and w.p.events==jobs+1 and w.player.fruits==fruit-1)
    check("parents stand down",not w.broods.defense and not w.animals.any(func(b):return b.mode in ["cover","guard","shelter"]))
    var saved=round_trip(w)
    check("completed study reopens",saved.p.studies.size()==8 and saved.p.studies.get("defense",{}).get("subject")==den.kind)
    check("next visit leads elsewhere",Research.target(saved,"defense").pos!=den.pos and den.id not in saved.ranges.available_jobs)

func alternatives():
    var g=completed()
    g.started=true
    var r=g.ranges
    var den=r.dens.den2
    g.settle(den.pos)
    var count=g.p.events
    var adults=den.adults.map(func(id):return g.actors[id])
    check("fight on the same route",r.begin(g,den.id))
    g.update(.57)
    g.focus=adults.front()
    g.act("bite")
    check("bite prioritizes raider",g.destination.get("role")=="raider")
    for i in 700:
        if not r.job or g.down:break
        if not g.route and g.cooldown.bite<=.0:g.act("bite")
        g.update(.05)
        g.events.clear()
    check("defeat both raiders",not r.job and not g.down and g.p.events==count+1)
    check("no friendly fire",adults.all(func(a):return a.hp==Wild.book.bestiary[a.kind].health and a.aggro<=0.))
    var spot=r.dens.den0
    g.settle(spot.pos+Vector2(4.,2.))
    check("try a second raid",r.begin(g,spot.id,"defend"))
    var attempt=r.job
    for i in 600:
        if not r.job:break
        g.update(.05)
        g.events.clear()
    check("still need the player",not r.job and attempt.shells<=0 and g.p.events==count+1)
    check("no stale pose",not g.animals.any(func(a):return a.mode in ["guard","cover","shelter"]))
    for cycle in 5:
        g.days=1+cycle
        r.season=cycle
        r.init_offers(g)
        var today=Research.defense_target(g)
        check("current daily offer "+str(cycle),r.available_jobs.get(today.den.id)=="defend")
        r.available_jobs.clear()
        var upcoming=Research.defense_target(g)
        check("honest forecast "+str(cycle),upcoming.task.contains("tomorrow") and r.scheduled(upcoming.den.id,g.days)=="defend")

func flight():
    await entered_world
    manual_mode=true
    await report()
    if not visual:alternatives()
    print("Raids ",checks," checks, ",errors," failures")
    quit_safely(true)
