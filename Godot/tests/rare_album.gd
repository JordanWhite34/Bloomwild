extends "res://tests/studies.gd"
# Photograph all four rare sightings from the running world. Each has a
# frame a moment too early, one frozen pose, and one payment. The album of
# eight field studies has to stay independent throughout.
const Coat=preload("res://simulation/designs.gd")
const Summit=4

func still()->Dictionary:
    return {"clock":w.clock,"elapsed":w.p.elapsed,"dna":w.player.dna,"stage":w.epic.stage,"age":w.tidebells.breach.age,"y":w.b.y}

# Walk the lens around a subject, as a photographer would.
func compose(id:String,at:Vector3,distances:Array,pitches=[.04,.21,.43,.71,-.12],fov=41.)->bool:
    for pitch in pitches:
        for distance in distances:
            for i in 16:
                point_lens(at,i*TAU/16.,pitch,distance,fov)
                if id in finder.best:return true
    return false

func missed(id:String,at:Vector3,distances:Array,why:String):
    check("no credit, "+why,not compose(id,at,distances))
    check("nothing filed, "+why,not id in w.p.moments)

func shoot(id:String,at:Vector3,distances:Array):
    var before=still()
    check("composed "+id,compose(id,at,distances))
    if not id in finder.best:
        for q in finder.subjects:print("  subject ",q)
        return
    finder.requested=id
    update_photo()
    var shot=panels.journal.entry()
    check("requested subject leads "+id,shot.get("id")==id)
    for light in [.02,.5,.96]:
        for sky in ["Clear","Rain"]:
            panels.photo_mods.photo_time=light
            panels.sky_cycle=sky
            update_photo()
            check("camera light keeps %s  %s %s"%[id,light,sky],id in finder.best)
    for i in 8:tick(.05)
    check("time stands still "+id,still()==before)
    check("same frame after a pause "+id,id in finder.best)
    # F always turns to the requested moment.
    key(KEY_F)
    check("focus "+id,view.cam.frame_point.distance_to(finder.best.get(id,shot).at)<.6)
    check("still recognized after focus "+id,id in finder.best)
    if visual:
        await snap("rare-"+id)
        panels.photo_mods.photo_time=w.day
        panels.sky_cycle="Auto"
        update_photo()
    shot=finder.best.get(id,shot)
    var dna=w.player.dna
    var field=w.p.studies.size()
    var pay=Research.MOMENTS[id].pay
    if visual:
        panels.journal.reviewing=id
        update_photo()
        key(KEY_ENTER)
        for i in 16:
            await get_tree().process_frame
            if not capturing:break
    else:check("reward amount "+id,Research.file(w,shot,image0)==pay)
    check("paid once "+id,id in w.p.moments and w.player.dna==dna+pay)
    check("print "+id,not w.p.moments.get(id,{}).get("print","").is_empty() and w.p.moments[id].subject==id)
    check("double shutter "+id,Research.file(w,shot,image0)==0 and w.player.dna==dna+pay)
    check("replacement is free "+id,Research.file(w,shot,image0,true)==0 and w.player.dna==dna+pay)
    check("field studies untouched "+id,w.p.studies.size()==field)

func fresh()->Dictionary:
    if page=="photo":go_back()
    if page:recover_view()
    var next=World.new()
    next.p.moments=w.p.moments
    next.p.studies=w.p.studies
    next.player.dna=w.player.dna
    load_world(next)
    w.started=true
    w.b.safe=600.
    w.player.food=100.
    return w.p

func lens():
    w.events.clear()
    begin_photo()
    panels.sky_cycle="Clear"

func moth():
    fresh()
    w.player.model.form.tail="lantern"
    w.player.model.fanSize=.864
    w.player.model=Coat.clean(w.player.model)
    view.actors.grow(w)
    var swarm=view.signs.pollinators
    var visiting=func():return swarm.guest and swarm.guest.age>swarm.curiosity+.2
    # The night-blooming patches near home each hold a few comets.
    for spot in [Vector2.ZERO,Vector2(3.,-2.),Vector2(-4.,3.),Vector2(6.,5.),Vector2(-7.,-5.)]:
        w.settle(spot)
        w.day=.89
        for i in 760:
            if visiting.call():break
            w.b.safe=60.
            w.battle=.0
            w.day=.89
            tick(.05)
        if visiting.call():break
    check("comet at the lantern",bool(visiting.call()))
    if not visiting.call():return
    lens()
    var guest=swarm.guest
    var light=swarm.beacon.focus
    await shoot("moth",guest.pos.lerp(light,.42),[2.2,3.,1.75])
    check("guest waits for the shutter",swarm.guest==guest)
    point_lens(guest.pos,.3,.2,31.)
    check("no credit from far away",not "moth" in finder.best)
    go_back()
    # The same light with no visitor.
    w.b.moving=1.
    swarm.beacon.invitation=false
    swarm.step(.05,view.actors.hero)
    lens()
    point_lens(light,.3,.2,2.4)
    check("an empty light is not a study",not "moth" in finder.best)
    go_back()

func roar():
    fresh()
    w.p.level=2
    w.p.stage=1
    w.refresh_stats()
    w.settle(w.epic.BANK)
    w.act("sense")
    w.act("use")
    for i in 124:
        if w.epic.active:break
        tick(1./30.)
    check("Colossus awake",w.epic.active)
    for i in 20:tick(1./30.)
    var giant=view.crossing.beast
    if not giant:
        check("Colossus in view",false)
        return
    var middle=func():return (giant.transform*(giant.pose[0]*giant.r.core)).lerp(giant.transform*(giant.pose[1]*giant.r.head),.377)
    var far=[17.,23.,12.]
    lens()
    missed("roar",middle.call(),far,"before the bellow")
    finder.requested="roar"
    update_photo()
    key(KEY_F)
    check("focus finds the giant early",view.cam.frame_point.distance_to(middle.call())<.6)
    go_back()
    for i in 240:
        if w.epic.stage=="bellow" and giant.call_amt>.6:break
        w.battle=.0
        tick(1./30.)
    check("bellowing",w.epic.stage=="bellow" and giant.call_amt>.6)
    lens()
    var back=true
    for pitch in [.05,.25,.5]:
        for distance in far:
            for turn in [-.6,.0,.6]:
                point_lens(middle.call(),w.epic.yaw+PI+turn,pitch,distance,41.)
                back=back and not "roar" in finder.best
    check("its back is not a portrait",back)
    await shoot("roar",middle.call(),far)
    go_back()
    for i in 150:
        if w.epic.stage!="bellow":break
        tick(1./30.)
    if w.epic.active:
        lens()
        check("no credit after the bellow",not compose("roar",middle.call(),far))
        go_back()

func wingmates():
    fresh()
    w.p.stage=5
    w.p.level=6
    w.p.blooms=["tide","grove","ember","star"]
    if "wings" not in w.player.owned:w.player.owned.append("wings")
    w.player.model.form.back="wings"
    w.p.seen=Wild.book.species.duplicate()
    w.p.zones=Wild.regions.duplicate()
    w.refresh_stats()
    w.settle(w.thermals[Summit].pos)
    w.player.yaw=.0
    w.camera_yaw=PI
    w.day=.428
    w.context()
    view.actors.grow(w)
    view.move(.04,true)
    for i in 17:tick(.061)
    key(KEY_E)
    for i in 21:tick(.061,Vector2.ZERO,false,true)
    for i in 80:
        tick(.061,Vector2.ZERO,false,true)
        w.player.food=94.
        if w.b.jump>9. and not w.sky.reachable(w).is_empty():break
    check("flock in range",not w.sky.reachable(w).is_empty())
    var mid=func():
        var sum=Vector3.ZERO
        for a in w.sky.company:sum+=Vector3(a.pos.x,a.y+.6,a.pos.y)/w.sky.company.size()
        return sum
    lens()
    missed("wingmates",Vector3(w.player.pos.x,w.b.y+2.,w.player.pos.y),[12.,24.],"an uncalled flock")
    go_back()
    key(KEY_Y)
    check("called two birds",w.sky.company.size()==2 and w.sky.answering)
    if w.sky.company.size()!=2:return
    lens()
    missed("wingmates",mid.call(),[9.,17.],"before they answer")
    go_back()
    var ready=false
    for j in 173:
        tick(.061,Vector2.UP if j>9 else Vector2.ZERO,true,true)
        if w.sky.company.size()!=2:break
        if w.sky.answering or j%6:continue
        var two=w.sky.company
        var apart=Vector3(two[0].pos.x,two[0].y,two[0].pos.y).distance_to(Vector3(two[1].pos.x,two[1].y,two[1].pos.y))
        if apart>13.:continue
        lens()
        ready=compose("wingmates",mid.call(),[apart*1.1+2.,apart*1.6+4.])
        if ready:break
        go_back()
    check("both companions in one frame",ready)
    if not ready:return
    # Turn until just one of them is left in the picture.
    var one=w.sky.company[0]
    point_lens(Vector3(one.pos.x,one.y+.6,one.pos.y),view.cam.photo_yaw,view.cam.photo_pitch,4.,16.)
    check("one bird is not company",not "wingmates" in finder.best)
    await shoot("wingmates",mid.call(),[6.,9.,13.,18.])
    go_back()

func breach():
    fresh()
    var family=w.tidebells
    w.p.bells=["sound","reach","strait"]
    family.start(w,"sound")
    family.arc=1.2
    family.clock=8.
    family.position(w,.0,true)
    var yaw=family.rot[0]+1.61
    w.settle(Wild.pos(family.adult)+Wild.dir(yaw)*18.5)
    w.camera_yaw=yaw
    w.player.yaw=yaw+PI
    family.step(w,.017)
    w.contact_call.ready=w.clock
    var leap=family.breach
    for i in 5:tick(1./60.)
    lens()
    missed("breach",family.adult,[14.,22.],"under water")
    go_back()
    key(KEY_Y)
    if leap.ask<=.0 and not leap.active:w.act("hail")
    check("mother answers",leap.ask>.0 or leap.active)
    for i in 1200:
        if leap.active and leap.age>leap.OUT+.05:break
        tick(1./60.)
    # Her back has broken the surface but most of the body is submerged.
    if family.adult.y<finder.CLEAR_OF_SEA:
        lens()
        missed("breach",family.adult,[14.,22.],"barely surfaced")
        go_back()
    for i in 200:
        if leap.age>leap.TOP-.05:break
        tick(1./60.)
    check("clear of the water",family.adult.y>3.)
    lens()
    await shoot("breach",family.adult,[13.,17.,22.,28.])
    go_back()
    for i in 200:
        if leap.age>leap.ENTRY+.05:break
        tick(1./60.)
    lens()
    check("no credit after the splash",not compose("breach",family.adult,[14.,22.]))
    go_back()

func records():
    check("four sightings",w.p.moments.size()==4)
    check("no field study credited",w.p.studies.is_empty())
    var text=JSON.stringify(Archive.pack(w))
    var copy=Archive.unpack(JSON.parse_string(text))
    check("reload album",copy and copy.p.moments.size()==4 and copy.p.studies.is_empty())
    for id in Research.MOMENTS:
        check("portable print "+id,copy.p.moments.get(id,{}).get("print","")==w.p.moments[id].print and panels.journal.photo_print(copy.p.moments[id])!=null)
        check("no second payment after reload "+id,Research.file(copy,{"id":id,"subject":id,"at":Vector3.ZERO},image0)==0)
    # A lineage saved before the album existed.
    var old=JSON.parse_string(text)
    var data=old.progress if old.has("progress") else old.p
    data.erase("moments")
    var prior=Archive.unpack(old)
    check("older save",prior and prior.p.moments=={} and prior.player.dna==w.player.dna)
    check("bad entries",Research.sanitize({"moth":{"day":1,"subject":"roar"},"roar":3,"x":{},"breach":{"day":2.,"subject":"breach","print":5}},{},true).keys()==["breach"])
    check("albums cannot mix",Research.sanitize(w.p.moments)=={} and Research.sanitize({"portrait":{"day":1,"subject":"puffle"}},{},true)=={})
    # Completing the original eight pays its bonus with or without this album.
    for album in [w.p.moments.duplicate(true),{}]:
        var s=World.new()
        s.p.moments=album
        var total=0
        var last=0
        for id in Research.GUIDE:
            var subject="veilray" if id=="shoal" else "yearling" if id=="home" else "puffle"
            last=Research.file(s,{"id":id,"subject":subject,"at":Vector3.ZERO},image0)
            total+=last
        check("eight studies pay the set reward",last==Research.GUIDE.values().back().pay+Research.COMPLETE and total==100)
        check("sightings unchanged",s.p.moments.size()==album.size())

# Before the first sighting the page shows hints, colors and no print.
func empty_album():
    for size in [Vector2i(1440,900),Vector2i(1024,640)]:
        get_window().size=size
        await get_tree().process_frame
        resize()
        key(KEY_J)
        await get_tree().process_frame
        if panels.listing!="Studies":hit_key(panels,"list:Studies")
        await get_tree().process_frame
        hit_key(panels,"album:field")
        await get_tree().process_frame
        for id in Research.MOMENTS:
            hit_key(panels,"album:rare")
            await get_tree().process_frame
            hit_key(panels,"study:"+id)
            await get_tree().process_frame
            check("no print yet "+id,panels.journal.chosen==id and not panels.journal.picture and not panels.hits.any(func(row):return row[0]=="enlarge"))
            await snap("album-empty-%s-%d"%[id,size.x])
        hit_key(panels,"album:field")
        await get_tree().process_frame
        check("D-pad reaches the rare tab",await steer_to("album:rare",[JOY_BUTTON_DPAD_DOWN]))
        await pad_press(JOY_BUTTON_A)
        check("A opens the rare tab",panels.journal.section()=="rare" and panels.nav.key=="album:rare")
        for id in Research.MOMENTS:check("D-pad reaches "+id,await steer_to("study:"+id,[JOY_BUTTON_DPAD_DOWN]))
        await pad_press(JOY_BUTTON_A)
        check("A selects a sighting",panels.journal.chosen=="breach")
        check("D-pad reaches the camera",await steer_to("study-camera",[JOY_BUTTON_DPAD_RIGHT]))
        hit_key(panels,"study-camera")
        await get_tree().process_frame
        check("guided to a sighting",view.cam.photo and finder.requested=="breach" and panels.journal.sought=="breach")
        await snap("album-banner-%d"%size.x)
        go_back()
        recover_view()
    get_window().size=Vector2i(1440,900)
    await get_tree().process_frame
    resize()

func pad_press(id:int):
    for active in [true,false]:
        var e=InputEventJoypadButton.new()
        e.device=8
        e.button_index=id
        e.pressed=active
        e.pressure=float(active)
        post(e)
    controller.tick(self,.04)
    await get_tree().process_frame

func steer_to(id:String,moves:Array)->bool:
    var path=[]
    for step_button in moves:
        for i in 14:
            if panels.nav.key==id:return true
            await pad_press(step_button)
            path.append(panels.nav.key)
    if panels.nav.key==id:return true
    print("  focus for ",id," went ",path)
    return false

func interface():
    if page=="photo":go_back()
    if page:recover_view()
    w.settle(w.nest.pos)
    for size in [Vector2i(1440,900),Vector2i(1024,640)]:
        get_window().size=size
        await get_tree().process_frame
        resize()
        key(KEY_J)
        await get_tree().process_frame
        if panels.listing!="Studies":hit_key(panels,"list:Studies")
        await get_tree().process_frame
        hit_key(panels,"album:field")
        await get_tree().process_frame
        check("field tab",panels.journal.section()=="field")
        await snap("album-field-%d"%size.x)
        hit_key(panels,"album:rare")
        await get_tree().process_frame
        check("rare tab",panels.journal.section()=="rare")
        for id in Research.MOMENTS:
            hit_key(panels,"study:"+id)
            await get_tree().process_frame
            check("open "+id,panels.journal.chosen==id)
            check("print on file "+id,panels.journal.picture!=null)
            var place=Research.target(w,id)
            check("on map "+id,place.pos.is_finite() and place.title!="")
            await snap("album-%s-%d"%[id,size.x])
        var room=panels.dims
        var inside=true
        for row in panels.hits:
            if (row[0].begins_with("study") or row[0].begins_with("album:") or row[0]=="locate-study") and not Rect2(Vector2.ZERO,room).encloses(row[1]):inside=false
        check("buttons on screen %d"%size.x,inside)
        hit_key(panels,"enlarge")
        await snap("album-loupe-%d"%size.x)
        check("enlarge",panels.journal.inspecting)
        key(KEY_ESCAPE)
        check("close loupe",not panels.journal.inspecting and page=="journal")
        await get_tree().process_frame
        hit_key(panels,"album:field")
        await get_tree().process_frame
        hit_key(panels,"study:shoal")
        await get_tree().process_frame
        hit_key(panels,"album:rare")
        await get_tree().process_frame
        check("tabs remember their page",panels.journal.chosen=="breach")
        hit_key(panels,"locate-study")
        await get_tree().process_frame
        check("map target",panels.page=="map" and panels.selected_point.pos.is_equal_approx(Research.target(w,"breach").pos))
        recover_view()
    get_window().size=Vector2i(1440,900)
    await get_tree().process_frame
    resize()

func coats():
    w.settle(w.nest.pos)
    w.battle=.0
    recover_view()
    key(KEY_V)
    await get_tree().process_frame
    check("builder",is_instance_valid(edit))
    if not edit:return
    check("unlocked paints",edit.rare_colors.size()==4)
    var before=edit.w.draft.duplicate(true)
    edit.act("page:Paint")
    await get_tree().process_frame
    await snap("coat-before")
    for id in Research.MOMENTS:
        var recipe=Research.MOMENTS[id]
        edit.act("sighting:"+id)
        edit.s.resolve_surface()
        var g=edit.w.draft
        check("paint "+id,g.form.coat==recipe.swatch[0] and g.form.accent==recipe.swatch[2] and is_equal_approx(g.markings.sheen,recipe.sheen))
        await snap("coat-"+id)
        check("shown on the animal "+id,is_equal_approx(edit.s.actor.material.get_shader_parameter("iridescence"),recipe.sheen))
        edit.act("undo")
        check("undo "+id,edit.w.draft.recursive_equal(before,32))
        # The studio repaints a moment after the design changes.
        edit.s.resolve_surface()
        check("undo on the animal "+id,is_equal_approx(edit.s.actor.material.get_shader_parameter("iridescence"),before.get("markings",{}).get("sheen",.0)))
    edit.act("redo")
    check("redo",is_equal_approx(edit.w.draft.markings.sheen,.66))
    check("coats are free",edit.w.price==0)
    edit.act("apply")
    for i in 6:await get_tree().process_frame
    var copy=Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(w))))
    check("coat saved",is_equal_approx(w.player.model.markings.sheen,.66) and is_equal_approx(copy.player.model.markings.sheen,.66))

func flight():
    await entered_world
    manual_mode=true
    image0=Image.create(838,554,false,Image.FORMAT_RGBA8)
    image0.fill(Color("5e836d"))
    tick(.024)
    await empty_album()
    await moth()
    await roar()
    await wingmates()
    await breach()
    records()
    if w.p.moments.size()==4:
        await interface()
        await coats()
    await shutdown_test()
