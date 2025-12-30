extends "res://tests/rest_stops.gd"

func ready_flight():
    w.p.stage=5
    w.p.level=6
    w.p.blooms=["tide","grove","ember","star"]
    w.player.owned.append("wings")
    w.p.instincts=["trail","pack","spring","",""]
    w.player.dna=250
    w.p.seen=Wild.book.species.duplicate()
    w.p.zones=Wild.regions.duplicate()
    w.started=true
    w.p.friendships=["kite","puffle"]
    w.refresh_stats()
    w.refresh_goals()
    w.settle(w.sites.star.pos+Vector2(.35,1.52))
    w.call_ally("kite")
    w.call_ally("puffle")
    w.context()
    view.move(.04,true)
    tick(.04)
    key(KEY_E)
    await get_tree().process_frame
    await get_tree().process_frame
    check("invitation",page=="tailwind" and live("open_wings") and live("close"))
    await photo("flight-invite")
    await button("open_wings")
    await get_tree().process_frame
    check("editor preview",is_instance_valid(edit) and edit.w.draft.form.back=="wings" and edit.page=="Traits")
    if not edit:return
    check("pending wings are free",not w.has_wings() and edit.w.draft.form.back=="wings")
    var n=0
    while not edit.s.actor.sculpt or edit.s.actor.sculpt.rig.g.form.back!="wings":
        await get_tree().process_frame
        n+=1
        if n>=6000:break
    print("Flight preview mesh ",n)
    check("wing mesh built",edit.s.actor.sculpt and edit.s.actor.sculpt.rig.g.form.back=="wings")
    edit.act("apply")
    for i in 440:
        if not is_instance_valid(edit):break
        await get_tree().process_frame
    check("wing edit adopted",not is_instance_valid(edit) and w.has_wings() and w.player.dna==250)
    if is_instance_valid(edit):return
    tick(.072)
    key(KEY_E)
    await get_tree().process_frame
    await get_tree().process_frame
    check("ready to fly",page=="tailwind" and live("depart"))
    await photo("flight-depart")
    await button("depart")
    check("takeoff",w.tailwind.active and not page and w.b.glide and not w.down)
    if not w.tailwind.active:return
    check("no midair edit",not w.can_edit)
    var w0=Archive.unpack(Archive.pack(w))
    check("launch autosave",w0 and w0.tailwind.active and w0.player.pos.distance_to(w.player.pos)<.05)
    var prior=.0
    var saved=false
    var flock=false
    var ghosts=0
    var scores=0
    var reach=0.
    var held=0.
    var height=.0
    var t=[2.17,5.18,14.22,22.16,38.72,46.21,62.19,68.]
    var seen=0
    for i in 2010:
        var path=w.tailwind
        if not path.active:break
        var p=path.marker(w).pos
        var axis=clampf((w.player.pos.x-p.x)*.183,-1.,1.)
        if i==36:
            key(KEY_SPACE)
            check("wing stroke",path.stroke>1.)
            var copy=Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(w))))
            var readiness=copy.tailwind.cool
            var energy=copy.player.stamina
            copy.act("jump")
            check("wingbeat lock survives save",readiness>1. and is_equal_approx(copy.tailwind.cool,path.cool) and is_equal_approx(copy.tailwind.stroke,path.stroke) and is_equal_approx(copy.player.stamina,energy))
        if i==128:
            var where=w.player.pos
            key(KEY_ESCAPE)
            tick(.08)
            check("pauses in air",page=="pause" and where==w.player.pos)
            key(KEY_ESCAPE)
            tick(.025)
            check("back in flight",not page and path.active)
        var dt=.05
        if (not visual or i%6==0):tick(dt,Vector2(axis,.0))
        else:w.update(dt,Vector2(-axis,.0))
        var y=w.b.y
        height=maxf(height,w.b.jump)
        if w.party[0].has("flight"):flock=true
        var spot=Wild.resolve(w.player.pos,.53,y)
        var overlap=spot.distance_to(w.player.pos)
        if overlap>.028:
            if ghosts<3:print("flight overlap ",w.player.pos," ",y," by ",overlap)
            ghosts+=1
        if path.index>prior:
            scores+=int(path.caught>scores)
            prior=path.index
        if path.index==4 and not saved:
            var f=JSON.parse_string(JSON.stringify(Archive.pack(w)))
            var resumed=Archive.unpack(f)
            check("midair resume",resumed and resumed.tailwind.active and resumed.tailwind.hits==path.hits and resumed.player.pos.distance_to(w.player.pos)<.1 and resumed.tailwind.caught==4)
            check("same pack member and momentum",resumed.party[0].id==w.party[0].id and resumed.party[1].id==w.party[1].id and is_equal_approx(resumed.tailwind.surge,path.surge) and is_equal_approx(resumed.tailwind.bank,path.bank) and is_equal_approx(resumed.tailwind.pitch,path.pitch))
            var pair=w.party[0]
            var wing=resumed.party[0]
            check("aerial formation",wing.has("flight") and pair.has("flight") and wing.pos.distance_to(pair.pos)<.001 and absf(wing.y-pair.y)<.001 and absf(wrapf(wing.flight.phase-pair.flight.phase,-PI,PI))<.001)
            if wing.has("flight"):
                f.homeward.kin[wing.id].pos[0]="beyond"
                var distant=Archive.unpack(f)
                check("invalid rider",distant.tailwind.active and not distant.party[0].has("flight"))
            f.homeward.hits=100
            var damaged=Archive.unpack(f)
            check("invalid lift mask",not damaged.tailwind.active and damaged.b.jump==0.)
            held=w.b.speed
            saved=true
        if visual and seen<t.size() and path.age>t[seen]:
            handle_events()
            view.move(.04,true)
            hud.tick(.04)
            await photo("flight-"+str(seen))
            seen+=1
        reach+=dt
    print("home record ",w.p.windBest," / 9   ",w.player.pos,"   ",reach," s  high ",height," m  collisions ",ghosts," wingman ",flock," pace ",held)
    check("wingman joined",flock)
    check("landed",not w.tailwind.active and w.at_nest() and w.b.jump==.0 and w.b.y==w.b.ground and not w.b.glide)
    check("home in one flight",w.p.glided>710. and w.p.longestGlide<.1 and height>32. and w.can_edit)
    check("all currents count",scores==9 and w.p.windBest==9 and w.player.dna==286)
    check("grounded reload",not Archive.unpack(Archive.pack(w)).tailwind.active)
    check("write landing",commit_save(false))
    check("no terrain collisions",ghosts==0)
    tick(.06)
    await photo("flight-landed")

func flight():
    await entered_world
    manual_mode=true
    var blocked=w.tailwind.begin(w)
    check("no early lift",not blocked and not w.tailwind.active and w.p.windBest==0)
    await ready_flight()
    await shutdown_test()

