extends "res://tests/gamepad.gd"
# godot --headless --path Godot res://tests/first_choices.tscn -- --qa --manual
# Exercise the real hit regions, page navigation, opening draft and Apply.

func draw_ui():
    hud.tick(.04)
    panels.queue_redraw()
    for i in 3:await get_tree().process_frame

func available(id:String)->bool:
    for hit in hud.hits:
        if hit[0]!=id:continue
        var box:Rect2=hit[1]
        if not Rect2(Vector2.ZERO,hud.dims).encloses(box) or hud.key_at(box.get_center()*hud.unit)!=id:return false
        for other in hud.hits:
            if other[0]==id or other[0] not in ["instincts","goals","invitation","evolve","help","technique","cycle"]:continue
            if box.intersects(other[1]):return false
        return true
    return false

func chord(k:int):
    btn_axis(JOY_AXIS_TRIGGER_LEFT,.89)
    await press_btn(k)
    btn_axis(JOY_AXIS_TRIGGER_LEFT,.0)
    await draw_ui()

func paths():
    w.p.stage=2
    w.p.level=3
    w.p.seen=["puffle","mippit"]
    w.p.instincts=["","","","",""]
    w.refresh_stats()
    w.refresh_goals()
    w.started=true
    w.guiding=true
    var field=hud.field
    check("wait for three discoveries",not field.early_path(w))
    w.p.seen.append("grazer")
    w.refresh_goals()
    var pin=w.marker()
    check("invitation keeps discovery target",field.early_path(w) and w.guide.kind=="discover" and pin.has("actor_id"))
    Wild.settings.hints=false
    check("quiet directions",not field.early_path(w))
    Wild.settings.hints=true
    w.mark_location(Vector2(51.,3.),"Cove")
    check("personal pin",not field.early_path(w) and w.marker().title=="Cove")
    w.waypoint={}
    for mode in ["Field","Full"]:
        Wild.settings.hud=mode
        for scale in [.8,1.25]:
            Wild.settings.ui_scale=scale
            await draw_ui()
            check("separate controls "+mode+" "+str(scale),available("goals") and available("instincts") and available("evolve"))
            if mode=="Field":hit_key(hud,"goals")
            else:key(KEY_L)
            await draw_ui()
            check("all three paths on screen",page=="goals" and live("track:0") and live("track:1") and live("track:2") and live("track:3"))
            key(KEY_ESCAPE)
            await draw_ui()
            check("no auto tracking",not page and w.p.tracked_goal==-1 and w.marker().actor_id==pin.actor_id)
    # Tracking is always reversible. Try each goal through a different input.
    key(KEY_L)
    await draw_ui()
    await button("track:2")
    await draw_ui()
    check("nest map",page=="map" and w.guide.kind=="events" and w.marker().get("id") in w.ranges.dens)
    recover_view()
    w.track_goal(-1)
    key(KEY_L)
    await draw_ui()
    key(KEY_TAB)
    for i in 3:key(KEY_DOWN)
    check("keyboard moves",panels.nav.key=="track:3")
    key(KEY_ENTER)
    await draw_ui()
    check("first move opens fitting",w.guide.kind=="practice" and edit and edit.modal=="moves")
    if edit:
        key(KEY_ESCAPE)
        key(KEY_ESCAPE)
    if page:recover_view()
    w.track_goal(-1)
    await chord(JOY_BUTTON_DPAD_RIGHT)
    check("controller journey",page=="goals")
    await press_btn(JOY_BUTTON_DPAD_DOWN)
    check("controller fossil",panels.nav.key=="track:1")
    await press_btn(JOY_BUTTON_A)
    await draw_ui()
    check("fossil map",page=="map" and w.guide.kind=="fossil" and not field.early_path(w))
    recover_view()
    w.track_goal(-1)
    w.p.practiced=["dance","pounce"]
    w.checkpoint()
    check("path first",w.rank==3 and w.p.first_route=="practice" and not field.early_path(w) and w.guide.kind=="discover")
    w.p.seen.append_array(["brist","nautil"])
    w.checkpoint()
    handle_events()
    check("discovery last",w.rank==4 and w.guide.kind=="bloom")

func award(id:String):
    w.settle(w.sites[id].pos)
    w.player.fruits=6
    w.b.safe=100.
    w.events.clear()
    check("begin "+id,w.begin_trial(id,id=="ember"))
    var fresh=id not in w.p.blooms
    var before=w.player.dna
    if id=="tide":w.trial.time=25.
    w.trial_success()
    handle_events()
    await draw_ui()
    check("owned "+id,Wild.book.trials[id].part in w.player.owned and id in w.p.blooms and w.player.dna>=before+(25 if fresh else 5))

func draft(part:String):
    if not edit:
        check("builder open for "+part,false)
        return false
    for i in 3:await get_tree().process_frame
    var slot=Wild.book.parts[part].slot
    check("trial label "+part,edit.gift_part==part and edit.gift_draft.recursive_equal(edit.w.state,32))
    check("camera focus "+part,edit.s.focus==("Head" if slot=="crown" else "Whole"))
    check("free fitting "+part,edit.page=="Traits" and edit.w.draft.form[slot]==part and edit.w.price==0 and edit.w.is_dirty)
    check("species unchanged "+part,w.form[slot]!=part and edit.w.original.model.form[slot]==w.form[slot])
    var tile=find_ui("part:"+part)
    check("preview visible "+part,tile and edit.bar.get_global_rect().encloses(tile.get_global_rect()))
    check("one step undo "+part,edit.w.prior.size()==1)
    var offer=edit.body.get_child(0)
    check("unclipped "+part,offer is Label and offer.text==edit.BLOOM_GIFTS[part] and offer.get_line_count()==offer.get_visible_line_count())
    return true

func previews():
    Wild.settings.hud="Field"
    var crown=w.form.crown
    await award("grove")
    var stock=w.player.dna
    check("short fitting window",is_equal_approx(hud.field.bloom_until,w.clock+18.))
    check("grove free roam",not page and not edit and w.pack_limit>=2 and hud.field.preview_part(w)=="antlers")
    check("controller fitting",hud.pad and available("evolve"))
    motion(Vector2(53.,223.))
    await draw_ui()
    check("mouse fitting",not hud.pad and available("evolve") and available("help"))
    Wild.settings.hints=false
    check("disable preview",not hud.field.preview_part(w))
    var until=hud.field.bloom_until
    hud.field.bloom_until=w.clock
    Wild.settings.hints=true
    check("expiry",not hud.field.preview_part(w))
    hud.field.bloom_until=until
    w.battle=3.
    check("wait until safe",not hud.field.preview_part(w))
    w.battle=.0
    w.mark_location(Vector2(140.,85.),"River")
    check("keep pin",not hud.field.preview_part(w) and w.marker().title=="River")
    w.waypoint={}
    key(KEY_V)
    if not await draft("antlers"):return
    check("keyboard in field",edit.trait_moves and edit.trait_moves.keys().all(func(tag):return tag.text.ends_with("   X")))
    edit.set_controller(true,true)
    check("pad in field",edit.trait_moves.keys().all(func(tag):return tag.text.ends_with("   Y")))
    edit.set_controller(false,true)
    edit.act("undo")
    check("undo",edit.w.draft.form.crown==crown)
    edit.act("redo")
    key(KEY_ESCAPE)
    check("simple cancel",not edit and w.player.dna==stock and w.form.crown==crown and not hud.field.preview_part(w))
    if edit:edit.act("discard")
    # Returning from a canceled fitting restores ordinary Evolve.
    key(KEY_V)
    check("ordinary evolve after cancel",edit and not edit.gift_part and not edit.w.is_dirty)
    if edit:key(KEY_ESCAPE)
    await award("tide")
    check("offer with race result",page=="race" and live("try_sails") and live("continue") and live("retry_tide"))
    await press_btn(JOY_BUTTON_DPAD_UP)
    if panels.nav.key=="best_path":await press_btn(JOY_BUTTON_DPAD_UP)
    check("controller sail fitting",panels.nav.key=="try_sails")
    await button("try_sails")
    if not await draft("fins"):return
    check("swim preview",edit.s.action=="Swim")
    edit.act("slot:crown")
    edit.act("part:antlers")
    edit.act("back")
    check("protect other edits",edit and edit.modal)
    if edit:
        edit.act("cancel_modal")
        edit.act("discard")
    var new_stock=w.player.dna
    await award("tide")
    check("replays do not suggest again",page=="race" and not live("try_sails") and w.player.dna==new_stock+5)
    key(KEY_ESCAPE)
    Wild.settings.hud="Full"
    await award("ember")
    check("armor offered",not page and not edit and hud.field.preview_part(w)=="plates" and available("evolve"))
    var hp=w.health_max
    check("permanent health granted",hp==w.stats.life+15)
    stock=w.player.dna
    await chord(JOY_BUTTON_BACK)
    if not await draft("plates"):return
    await press_btn(JOY_BUTTON_START)
    check("apply awarded scales",not edit and w.form.back=="plates" and w.health_max>hp and w.player.dna==stock)
    check("no lingering offer",not hud.field.preview_part(w))
    if edit:edit.act("discard")

func restrictions():
    var preview=World.new()
    preview.p.stage=4
    preview.p.level=5
    preview.started=true
    preview.refresh_stats()
    preview.refresh_goals()
    preview.settle(preview.sites.star.pos)
    preview.player.fruits=6
    check("star starts",preview.begin_trial("star",true))
    preview.trial_success()
    check("Starfall keeps its own wing fitting","wings" in preview.player.owned and not preview.events.any(func(e):return e.get("event")=="bloom_part"))
    var source=preview.player
    source.owned.append("fins")
    var stock=source.model.form.back
    var desk=Editor.new()
    Wild.settings.reduce_motion=true
    add_child(desk)
    desk.setup(source,5,"fins")
    check("still preview",desk.gift_part=="fins" and desk.s.action!="Swim" and source.model.form.back==stock)
    desk.queue_free()
    Wild.settings.reduce_motion=false

func duplicates():
    var side=World.new()
    side.started=true
    side.p.stage=3
    side.p.level=4
    side.refresh_stats()
    side.refresh_goals()
    side.settle(side.sites.grove.pos)
    side.player.owned.append("antlers")
    var dna=side.player.dna
    check("repeat owner starts",side.begin_trial("grove"))
    side.trial_success()
    check("refund without fitting",side.player.owned.count("antlers")==1 and side.player.dna==dna+25+int(Wild.book.parts.antlers.price) and not side.events.any(func(e):return e.get("event")=="bloom_part"))

func sonar():
    var side=World.new()
    side.started=true
    side.b.safe=120.
    var bells=side.tidebells
    bells.start(side,"sound")
    side.settle(Wild.pos(bells.adult)+Vector2(6.,1.))
    side.act("dive")
    for frame in 25:side.update(.04)
    check("mother greets first",bells.playing and side.events.any(func(e):return e.get("id")=="deepbell") and not side.events.any(func(e):return e.get("id")=="ping"))
    side=World.new()
    side.started=true
    side.settle(side.dive.SITES.amber[1])
    side.act("dive")
    for frame in 25:side.update(.04)
    check("normal reef auto sonar",side.events.any(func(e):return e.get("id")=="ping"))

func flight():
    await entered_world
    manual_mode=true
    var settings=Wild.settings.duplicate(true)
    Wild.settings.hints=true
    Wild.settings.reduce_motion=false
    print("First choices   ",hud.size,"   ",get_window().size)
    await paths()
    if not errors:await previews()
    restrictions()
    duplicates()
    sonar()
    Wild.settings=settings
    await shutdown_test()
