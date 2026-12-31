extends Node
# The platform client owns the native windows, input, audio and pause stack.
# Simulation is ticked only while the player is in the world.
const Viewfinder=preload("res://world/viewfinder.gd")
const Research=preload("res://simulation/studies.gd")
var finder=Viewfinder.new()
var keepsake=preload("res://world/portrait.gd").new()
const World=preload("res://simulation/simulation.gd")
const Habitat=preload("res://world/habitat.gd")
const Archive=preload("res://simulation/archive.gd")
const Design=preload("res://simulation/designs.gd")
const Editor=preload("res://ui/editor.gd")
const Kit=preload("res://ui/kit.gd")
const Hud=preload("res://ui/hud.gd")
const Panels=preload("res://ui/panels.gd")
const Files=preload("res://ui/files.gd")
const Mixer=preload("res://sound/mixer.gd")
const Opening=preload("res://ui/opening.gd")
const Hatching=preload("res://ui/hatching.gd")
var choosing:Hatching
var earlier_world:World
var earlier_slot=1
const KEYS={
    KEY_Y:"hail",KEY_E:"use",KEY_F:"food",KEY_1:"bite",KEY_2:"sing",KEY_3:"dash",KEY_4:"sense",KEY_5:"call",KEY_K:"instincts",KEY_6:"skills",KEY_7:"feats",
    KEY_X:"technique",KEY_Z:"cycle",KEY_R:"offer",KEY_G:"pack",KEY_Q:"sense",KEY_SPACE:"jump",KEY_V:"evolve",KEY_M:"map",
    KEY_J:"journal",KEY_L:"goals",KEY_H:"help",KEY_T:"quick",KEY_U:"sound",KEY_ESCAPE:"pause",
    KEY_C:"center",KEY_N:"rest_time",KEY_O:"outing",KEY_P:"photo",KEY_TAB:"hide",KEY_B:"pouch",KEY_I:"pouch"}
const PAGES={KEY_K:"instincts",KEY_6:"skills",KEY_7:"feats",KEY_M:"map",KEY_J:"journal",KEY_L:"goals",KEY_H:"help"}
const EDGE=preload("res://shaders/edge.gdshader")
var w:World
var view:Habitat
var edit:Editor
var proving
var audio_mix=Mixer.new()
var controller=preload("res://ui/controller.gd").new()
var hud=Hud.new()
var panels=Panels.new()
var frame=ColorRect.new()
var fx=ShaderMaterial.new()
var intro:Opening
var step=0.
var in_game=false
var save_slot=1
var pointer=Vector2.ZERO
var last_hover=-.03
var left_key=""
var is_drag=false
var mouse_down=0
var origin=Vector2.ZERO
var accumulated=Vector2.ZERO
var history=[]
var last_pressed=0.
var autosave=preload("res://simulation/autosave.gd").new()
var retry_save=.0
var flush=.0
var overlay_lock=.0
var finish=.0
var exiting=false
var inside_window=true
var hide_ui=false
var freeze=false
var quit_requested=false
var capturing=false
var file_dialog:FileDialog
var imported={}
var pending_input=""
var visual=false
var qa=false
var hit_pauses=true
var impact=0.
var impact_ready=0.
var first_saved=false
var manual_mode=false
var playclock=0.
var changing=false
var pending_fullscreen=false
var page:String:
    get:return panels.page
var query:Dictionary={}
var last_photo_path=""
var last_photo_error=""
var attributes:CameraAttributesPractical
var modal:bool:
    get:return is_instance_valid(choosing) or is_instance_valid(edit) or not panels.page.is_empty() or capturing or is_instance_valid(file_dialog)
var unsafe_save:bool:
    get:return not w or w.down or w.epic.active or not w.duet.is_empty() or not w.trial.is_empty() or not w.ranges.job.is_empty()
signal entered_world
signal photo_saved(path:String)

# Godot uses display pixels for a HiDPI window. Fit the first window in
# the usable area after accounting for the menu bar, title bar and Dock.
static func initial_window(usable:Rect2i,dpi:float)->Rect2i:
    var max_px=usable.size-Vector2i(48,82)*maxi(1,roundi(dpi))
    var amount=minf(dpi,minf(max_px.x/1280.,max_px.y/800.))
    var extent=Vector2i(16,10)*maxi(60,floori(80.*amount))
    return Rect2i(usable.get_center()-extent/2,extent)

func _ready():
    qa=Wild.test_run
    # Tests count simulation steps, so they turn this on themselves.
    hit_pauses=not qa
    visual=DisplayServer.get_name()!="headless"
    get_tree().auto_accept_quit=false
    get_window().min_size=Vector2i(960,600)
    if not qa and visual and OS.get_name()=="macOS":
        var screen=get_window().current_screen
        var bounds=initial_window(DisplayServer.screen_get_usable_rect(screen),DisplayServer.screen_get_scale(screen))
        get_window().size=bounds.size
        get_window().position=bounds.position
    if not qa and visual and Wild.settings.fullscreen:fullscreen(true)
    var cmd=OS.get_cmdline_user_args()
    manual_mode=qa and "--manual" in cmd
    if qa and "--lite" in cmd:Wild.settings.quality="Performance"
    if qa and "--high" in cmd:Wild.settings.quality="High"
    if (visual and not manual_mode) or Wild.staged_load():
        intro=Opening.new()
        add_child(intro)
        Kit.fill(intro)
        # Nothing behind the title needs to render through the first
        # frames. Keep the 2D compositor smooth until a camera is ready.
        if visual:get_viewport().disable_3d=true
        await get_tree().process_frame
        if exiting:return
        while Wild.preparation<Wild.STAGES:
            var step_id=Wild.preparation
            intro.advance([.06,.119,.208,.257,.31][step_id],"Opening Starfall" if step_id<2 else "Following the water")
            await get_tree().process_frame
            if exiting:return
            Wild.prepare_more()
        intro.advance(.407,"Following the water")
        await get_tree().process_frame
        if exiting:return
    save_slot=Archive.active() if not qa else 1
    var world=Archive.resume(save_slot) if not qa or "--restore" in cmd else null
    if not world:world=World.new()
    else:first_saved=true
    add_child(audio_mix)
    add_child(keepsake)
    add_child(frame)
    frame.mouse_filter=Control.MOUSE_FILTER_IGNORE
    Kit.fill(frame)
    fx.shader=EDGE
    frame.material=fx
    add_child(hud)
    Kit.fill(hud)
    add_child(panels)
    Kit.fill(panels)
    panels.request.connect(dispatch)
    panels.cue.connect(cue)
    controller.setup(self)
    get_window().size_changed.connect(resize)
    if intro:
        intro.move_to_front()
        intro.advance(.466,"Following the water")
        await get_tree().process_frame
        if exiting:return
        seat_world(world)
        for i in Habitat.STEPS:
            view.build(w,i)
            intro.advance([.51,.611,.723,.827,.913][i],"Listening for herds" if i>=1 else "Following the water")
            await get_tree().process_frame
            if exiting:return
        bind_world()
        if visual:get_viewport().disable_3d=false
    else:load_world(world)
    if not first_saved and (not qa or "--hatch" in cmd):offer_founders(save_slot,true)
    if intro:
        intro.advance(1.,Wild.book.regions[world.region].name)
        intro.move_to_front()
        await get_tree().process_frame
        if exiting:return
        await get_tree().process_frame
        if exiting:return
        intro.done=true
    in_game=true
    if qa:print("Bloomwild ready   ",DisplayServer.get_name(),"   ",get_window().size,"   ",Wild.settings.quality,"   ",w.animals.size()," animals")
    entered_world.emit()
    if qa and manual_mode and "--verify" in cmd:
        var evaluator=load("res://simulation/verification.gd")
        if evaluator:
            var verification=evaluator.new()
            await verification.run(self)

func load_world(world:World):
    seat_world(world)
    view.setup(w)
    bind_world()

func seat_world(world:World):
    controller.pulse.stop()
    finish_autosave(true)
    keepsake.clear()
    if view:
        remove_child(view)
        view.queue_free()
    w=world
    view=Habitat.new()
    add_child(view)
    move_child(view,0)
    resize()

func bind_world():
    hud.setup(w,view,fx)
    panels.setup(w,save_slot)
    if visual:
        panels.ranch.observe(panels,view.actors.hero)
        panels.viewer.bind(panels,view.actors.scheduler)
    panels.soundscape=audio_mix
    audio_mix.attach(w)
    history.clear()
    finish=0.
    recover_view()
    cursor_clear()
    if not qa and not earlier_world:Archive.select(save_slot)
    for event in w.events:
        if event.event=="toast":hud.event(event)
    w.events.clear()
    playclock=0.
    retry_save=0.
    flush=.0

func resize():
    if not visual or exiting:return
    var window=get_window()
    var size_px=window.size
    var high=Wild.settings.quality=="High"
    var medium=Wild.settings.quality=="Balanced"
    var target=1578. if high else 1080. if medium else 802.
    var factor=clampf(target/maxf(1,size_px.y),.434,1.)
    window.scaling_3d_scale=factor
    # The water shader and lens both read single-sample depth. Multisample
    # resolves can make a 3-D shoal vanish when depth of field is disabled.
    window.msaa_3d=Viewport.MSAA_DISABLED
    var sharp=medium or high or (view!=null and view.cam.photo)
    window.screen_space_aa=Viewport.SCREEN_SPACE_AA_SMAA if sharp else Viewport.SCREEN_SPACE_AA_FXAA

func fullscreen(value:bool):
    if not visual:return
    var win=get_window()
    if value:win.mode=Window.MODE_FULLSCREEN
    else:win.mode=Window.MODE_WINDOWED

func settings_changed(k:String):
    if k in ["sound","music","ambience","effects"]:audio_mix.apply_settings()
    elif k=="quality":
        view.quality()
        resize()
    elif k in ["vibration","reduce_motion"]:
        controller.pulse.stop()
        if k=="vibration" and controller.live and controller.focused and page=="options":
            controller.pulse.accept({"event":"note","key":1},Vector2.ZERO,w.clock,controller.device,Wild.settings.vibration,Wild.settings.reduce_motion)
    elif k=="depth":resize()
    elif k=="fullscreen":fullscreen(Wild.settings.fullscreen)
    if visible_panels():panels.queue_redraw()
    hud.queue_redraw()

func visible_panels():
    return panels.visible and page!=""

func cue(id:String):
    audio_mix.effect(id)

func _notification(what:int):
    if what==NOTIFICATION_WM_CLOSE_REQUEST:
        if proving:return_from_test()
        if in_game and is_instance_valid(edit) and edit.w.is_dirty and not exiting:
            quit_requested=true
            edit.act("back")
            return
        quit_safely()
    elif what==NOTIFICATION_WM_MOUSE_EXIT:
        inside_window=false
        cursor_clear()
    elif what==NOTIFICATION_WM_MOUSE_ENTER:inside_window=true
    elif what==NOTIFICATION_APPLICATION_FOCUS_OUT:
        controller.focused=false
        if controller.live:controller.reset(self)
        cursor_clear()
        if w:w.clear_input()
        if not qa and in_game and not exiting and Wild.settings.autopause and not modal and finish<=0:open_page("pause")
    elif what==NOTIFICATION_APPLICATION_FOCUS_IN:
        controller.focused=true
        inside_window=true

func cursor_clear():
    mouse_down=0
    is_drag=false
    left_key=""
    accumulated=Vector2.ZERO
    if is_instance_valid(hud):
        hud.held=""
        hud.hover=""
    if is_instance_valid(panels):
        panels.down=""
        panels.drag_map=false
        panels.hover=""
    if in_game and visual:Input.set_default_cursor_shape(Input.CURSOR_ARROW)

func render_controls():
    var vp=get_viewport()
    if vp:
        var fully_covered=is_instance_valid(edit) or page in Panels.PAGES
        vp.disable_3d=fully_covered and not proving
    hud.visible=not modal and not hide_ui and finish<=0.
    frame.visible=is_instance_valid(proving) or (not is_instance_valid(edit) and page not in Panels.PAGES and page!="photo")
    fx.set_shader_parameter("dim",.118 if page else .0)
    fx.set_shader_parameter("vignette",.0 if hide_ui or finish>0 else 1.)

func recover_view():
    history.clear()
    if audio_mix.player_mode:audio_mix.leave_album()
    panels.dismiss()
    audio_mix.stop_preview()
    cursor_clear()
    if view:
        view.hovered={}
        view.cam.finish_clock=-1.
    render_controls()
    hud.tick(0.)
    last_hover=-1.
    overlay_lock=.089

func open_page(id:String,data:Variant="",replace=false):
    if not w or exiting or is_instance_valid(edit) or choosing:return
    w.clear_input()
    if page==id and not replace:
        go_back()
        return
    controller.pulse.stop()
    audio_mix.hold_field()
    cursor_clear()
    if page and not replace and page!=id:
        var payload=panels.selected_trial if page=="trial" else panels.selected_den if page=="den" else ""
        history.append([page,payload])
    if page=="album" and id!="album":audio_mix.leave_album()
    if id=="album" and page!="album":audio_mix.enter_album()
    if id=="licenses" and page!="licenses":panels.top=0
    if id=="saves":finish_autosave(true)
    if is_instance_valid(hud):hud.coach.lesson.visited[id]=true
    panels.show_page(id,data)
    if id=="saves" and not first_saved:
        if commit_save(false):panels.show_page("saves")
    render_controls()

func go_back():
    controller.pulse.stop()
    if page=="map" and panels.ranch.pending:
        panels.ranch.back(panels)
        return
    if page=="faint":
        dispatch("rescue")
        return
    if page=="photo":end_photo()
    if not history.is_empty():
        var previous=history.pop_back()
        open_page(previous[0],previous[1],true)
    else:recover_view()

func enter_editor(initial="Anatomy",kind:String="",site=Vector2.INF,archived:int=-1,starter:String=""):
    var subject={}
    if kind in w.colony.SLOTS:
        if not site.is_finite() and kind not in w.colony.places:return
        if archived>=0:
            subject=w.colony.transplant(w,kind,site,archived)
            if not subject:return
            subject.archive=archived
        else:
            subject=w.colony.draft(w,kind,site)
            if starter in panels.ranch.Founder.KIN and kind not in w.colony.places:
                subject.model=panels.ranch.Founder.design(starter)
                subject.name=panels.ranch.Founder.KIN[starter][0]
        if not subject or not w.colony.clear_site(w,subject.position,w.colony.den_id(kind)):return
    else:subject=w.stock.document(w,kind) if kind else w.player
    if not subject or (kind and choosing):return
    if not w.can_edit:
        var reason="Finish the encounter before evolving." if w.ranges.job or w.trial else "Move clear of danger to evolve."
        if page:panels.toast(reason)
        else:w.toast(reason,"alert",World.GOLD)
        return
    if is_instance_valid(edit):return
    controller.pulse.stop()
    audio_mix.hold_field()
    recover_view()
    edit=Editor.new()
    add_child(edit)
    edit.lineups.discovered=w.p.seen.duplicate()+w.stock.introduced.keys()
    if w.p.bells:edit.lineups.discovered.append("deepbell")
    if w.epic.known:edit.lineups.discovered.append(w.epic.ID)
    edit.lineups.stock=w.stock
    for resident in w.animals:
        if resident.kind in edit.lineups.discovered:
            if resident.kind not in edit.lineups.samples:edit.lineups.samples[resident.kind]=[]
            edit.lineups.samples[resident.kind].append(w.stock.Lineage.sample(resident.seed))
    edit.testable=true
    edit.field_test.connect(begin_test)
    edit.canopy_colors=w.p.canopies.duplicate()
    edit.shell_colors=w.p.shells.duplicate()
    edit.wild_calls=w.p.voices.duplicate(true)
    for species in edit.wild_calls.keys():
        if species in w.fauna:edit.wild_calls[species].name=w.fauna[species].name
        else:edit.wild_calls.erase(species)
    for n in w.colony.reserves.size():
        var herd=w.colony.reserves[n]
        if herd.has("recording"):
            var rec=herd.recording.duplicate()
            rec.name=herd.name
            edit.wild_calls["reserve"+str(n)]=rec
    edit.coldlight=w.p.coldlight
    edit.rare_colors=w.p.moments.keys()
    edit.water_bonuses=w.dive.bonuses(w)
    if not kind and not choosing:edit.milestones=w.memories.frames()
    edit.practiced=w.p.practiced.duplicate() if not kind else []
    edit.setup(subject,6 if kind else w.rank,initial)
    if not kind and not choosing:hud.field.bloom_site=""
    edit.cue.connect(cue)
    edit.hear.connect(audio_mix.preview_call)
    edit.leave.connect(exit_editor)
    render_controls()
    cue("attach")

func begin_test():
    if proving or not edit or exiting:return
    cursor_clear()
    proving=preload("res://ui/proving.gd").new()
    add_child(proving)
    edit.hide()
    edit.process_mode=Node.PROCESS_MODE_DISABLED
    proving.setup(self,edit.s.actor.sculpt)
    render_controls()

func return_from_test():
    if not proving:return
    var test=proving
    proving=null
    test.restore()
    test.hide()
    test.queue_free()
    edit.process_mode=Node.PROCESS_MODE_INHERIT
    edit.show()
    edit.s.dirty=true
    cursor_clear()
    render_controls()

func exit_editor(apply:bool,model:Dictionary,unique_name:String):
    if not is_instance_valid(edit):return
    if proving:return_from_test()
    audio_mix.stop_preview()
    var done=edit
    edit=null
    done.hide()
    done.queue_free()
    if done.wild_kind:
        var type=done.wild_kind
        if done.habitat.on:
            var saved=false
            var placed=false
            if apply:
                placed=w.colony.commit(w,type,model,unique_name,done.habitat.at,done.w.state.habits,done.w.family,done.portraits)
                if placed:
                    if done.habitat.archive>=0:w.colony.resettle(w,type,done.habitat.archive)
                    view.actors.prune(w)
                    view.garden.install_den(w.ranges.dens[w.colony.den_id(type)])
                    view.move(.016,true)
                    saved=commit_save(false)
                    if saved:cue("saved")
            if quit_requested:
                quit_requested=false
                quit_safely()
            else:
                recover_view()
                panels.ranch.current=type
                panels.ranch.on_file=done.habitat.archive>=0 and not placed
                open_page("journal","Herds",true)
                if apply:
                    if not placed:panels.toast("Couldn’t settle this herd. Choose a new nesting site.")
                    elif not saved:panels.toast("Herd updated. Check free space before saving.")
                    else:panels.toast(("Founded " if done.habitat.starting else "Updated ")+w.fauna[type].name+"   ·   Find nest to visit")
            return
        if apply:
            var revert=done.revert_species
            var proof=done.portraits
            if w.stock.assign(w,type,{} if revert else model,proof,false,done.w.family):
                view.move(.016,true)
                commit_save(false)
                cue("saved")
        if quit_requested:
            quit_requested=false
            quit_safely()
        else:
            recover_view()
            open_page("journal",type,true)
            if apply:panels.toast(("Restored " if done.revert_species and not done.w.family else "Updated ")+w.stock.entry(type).name)
        return
    if choosing:
        if apply and not quit_requested:
            begin_lineage(model,unique_name,done.s.actor.sculpt)
        else:
            choosing.show()
            recover_view()
            if quit_requested:
                quit_requested=false
                quit_safely()
        return
    if apply:
        if w.evolve(model,unique_name):
            view.actors.prepare_player(done.s.actor.sculpt)
            handle_events()
            view.move(.016,true)
            commit_save(false)
        else:w.toast("This design needs more DNA or a higher level.","alert",World.RED)
    if quit_requested:
        quit_requested=false
        quit_safely()
    else:recover_view()

func save_error():
    w.save()
    retry_save=12.
    if page:panels.toast("Could not save. Check available space.")
    else:w.toast("Could not save progress. Check available space.","alert",World.RED)

func finish_autosave(wait=false,show_error=true):
    if not autosave.active() or not wait and autosave.in_progress():return
    if autosave.finish():
        first_saved=true
        hud.saving=.878
    elif show_error:save_error()

func _exit_tree():
    autosave.finish()
    if exiting and not in_game:
        # The close button remains live throughout startup.
        for item in [keepsake,frame,audio_mix,hud,panels]:
            if is_instance_valid(item) and not item.get_parent():item.free()

func commit_save(toast=true,closing=false)->bool:
    if not w or w.down or choosing:return false
    if unsafe_save and not closing:
        if toast:
            if page:panels.toast("Finish the encounter to save.")
            else:w.toast("Finish the encounter to save.","save",World.GOLD)
        return false
    finish_autosave(true,false)
    if not Archive.save(w,save_slot):
        save_error()
        return false
    first_saved=true
    flush=.0
    hud.saving=.878
    if toast:
        if page:panels.toast("Saved in lineage %d"%save_slot)
        else:w.toast("Saved in lineage %d"%save_slot,"save")
        cue("saved")
    return true

func ask(title:String,body:String,cmd:String):
    if page:history.append([page,panels.selected_den if page=="den" else panels.selected_trial if page=="trial" else ""])
    panels.ask(title,body,cmd)
    render_controls()

func quit_safely(force=false):
    if exiting:return
    if in_game and not w.down and not force and not choosing:
        if unsafe_save:
            ask("Leave encounter?","Your progress will be saved. The current encounter will end when you quit.","stop_quit")
            return
        elif not commit_save(false,true):
            ask("Quit without saving?","Your latest progress could not be saved. You can return and export a copy of the lineage.","discard_quit")
            return
    finish_autosave(true,false)
    exiting=true
    controller.pulse.stop()
    keepsake.disposed=true
    keepsake.clear()
    # Closing a guide can reactivate the entire field on the last frame.
    # Leave the render queue quiet during the audio and resource teardown.
    if is_inside_tree():get_viewport().disable_3d=true
    in_game=false
    if is_instance_valid(audio_mix) and audio_mix.set_up:audio_mix.shutdown()
    if is_inside_tree():
        await get_tree().create_timer(.168,true).timeout
        get_tree().quit()

func switch_world(world:World,target:int,write_now:bool):
    finish_autosave(true)
    if not world:panels.toast("There’s no readable save in that slot.");return
    if save_slot!=target and not commit_save(false):return
    if write_now and not Archive.save(world,target):
        panels.toast("Couldn’t write the new lineage. Your game remains open.")
        return
    save_slot=target
    first_saved=true
    load_world(world)
    w.toast("Lineage %d   ·   "%target+w.player.name,"leaf")
    cue("welcome")

func read_lineage(path:String,slot:int):
    var data=Design.read_json(path,Archive.MAX_BYTES)
    if not Archive.valid(data):
        panels.toast("Choose a Bloomwild lineage file.")
        return
    var world=Archive.unpack(data)
    if not world:
        panels.toast("This lineage couldn’t be read.")
        return
    imported=data
    ask("Import lineage?","Save "+world.player.name+" in slot %d? The previous file in this slot will become its backup."%slot,"import:"+str(slot))

func export_lineage(path:String,slot:int):
    var world=w if save_slot==slot else Archive.resume(slot)
    if world and Design.write_json(path,Archive.pack(world),Archive.MAX_BYTES):
        panels.toast("Exported "+path.get_file())
    else:panels.toast("Could not export this lineage.")

func end_encounter():
    if w.duet:w.leave_song()
    if w.trial:w.stop_trial()
    if w.ranges.job:w.ranges.finish(w,false)
    if w.epic.music:w.epic.withdraw(w)
    if not w.down:w.b.safe=3.
    recover_view()

func take_shelter_route(id:String):
    if not w.go_to_shelter(id):
        var offer=w.visit_offer(id)
        panels.toast(offer.reason if offer else "This shelter is unavailable.")
        cue("blocked")
        return
    panels.choose_point({})
    panels.stop_ids.clear()
    panels.chart_focus=w.player.pos
    panels.zoom=1.
    resume_after_time()

func open_rest():
    if page not in ["","home","den","map"] or panels.ranch.pending:return
    var site=w.Shelters.rest_site(w)
    if not site or page=="den" and panels.selected_den!=site:
        var note="Sleep at home or a shelter you’ve built"
        if page:panels.toast(note)
        else:
            w.toast(note,"nest")
            handle_events()
        return
    open_page("rest")
    cue("focus")

func resume_after_time():
    recover_view()
    handle_events()
    view.move(.0,true)
    commit_save(false)
    # Reveal the field once the light, terrain and herds have caught up.
    if visual and not Wild.settings.reduce_motion:
        var cover=ColorRect.new()
        cover.color=Kit.INK
        cover.mouse_filter=Control.MOUSE_FILTER_IGNORE
        add_child(cover)
        Kit.fill(cover)
        overlay_lock=.23
        var fade=cover.create_tween()
        fade.tween_property(cover,"modulate:a",0.,.52).from(1.).set_trans(Tween.TRANS_SINE)
        fade.tween_callback(cover.queue_free)

func dispatch(key:String,value:Variant=null):
    if exiting:return
    match key:
        "back":go_back()
        "play":recover_view()
        "tutorial_start":recover_view()
        "track_rival":
            if w.Nemesis.track(w):recover_view()
            else:panels.toast("Your rival is out of reach right now")
        "tutorial_skip":
            hud.coach.lesson.skip(w)
            recover_view()
        "tutorial_again":
            if not Wild.settings.hints:
                Wild.settings.hints=true
                Wild.save_settings()
            w.p.lesson=0
            hud.coach.reset(w)
            w.save()
            open_page("intro","",true)
        "build_shelter":
            var offer=w.shelter_offer(value)
            if offer and offer.ready and page=="den":
                ask("Shelter at "+offer.title+"?","Spend %d DNA to travel between here, home and other shelters. Each trip takes time. You travel with your pack."%offer.price,"build_shelter:"+str(value))
            elif offer:panels.toast(offer.reason)
        "rest_time":open_rest()
        "sleep":
            if page!="rest" or not value is String:return
            if w.Shelters.rest_until(w,value):resume_after_time()
            else:
                var reason=w.Shelters.rest_reason(w)
                panels.toast(reason if reason else "Choose a different wake time")
                cue("blocked")
        "shelter_map":
            open_page("map")
            panels.activate("show_shelters:1")
        "journey_to":
            if page=="map":take_shelter_route(value)
        "rescue","refuge","rematch":
            if page!="faint" or not w.down:return
            if key=="rematch":
                if not w.retry_guardian():return
            else:w.recall(true,key=="refuge")
            hud.headlines.clear()
            hud.messages.clear()
            hud.numbers.clear()
            hud.field.reset()
            recover_view()
            handle_events()
            view.move(.01,true)
            commit_save(false)
        "try_sails":
            if page=="race" and panels.can_try_sails():enter_editor(Wild.book.trials.tide.part)
        "retry_tide":
            if page not in ["race","pause"] or not w.restart_race():return
            hud.field.bloom_site=""
            hud.headlines.clear()
            hud.messages.clear()
            hud.numbers.clear()
            recover_view()
            handle_events()
            view.move(.01,true)
        "after_story":
            if page!="complete":return
            recover_view()
            open_page("goals")
            cue("focus")
        "studio":enter_editor(value)
        "quick_pick":
            if value=="help" and controller.live:panels.guide_page=Panels.GUIDES.size()-1
            recover_view()
            actuate(value)
        "guide_voice":
            if page=="journal" and value:audio_mix.preview_call(value,.87)
        "techniques":
            enter_editor("Details")
            if edit:edit.act("open_moves")
        "milestone":
            if page!="goals" or not w.memories.entries.has(value):return
            enter_editor()
            if edit:edit.lineage_view.open(edit,"",value)
        "sculpt_wild":enter_editor("Anatomy",value)
        "territory":enter_editor("Anatomy",value.kind,value.pos,value.get("archive",-1),value.get("seed",""))
        "retire":
            if w.can_edit and value in w.colony.places:
                if w.colony.reserves.size()>=w.colony.RESERVE:
                    panels.toast("Herd archive full. Remove an archived herd to free a slot.")
                else:
                    ask("Archive this herd?","Remove the "+w.fauna[value].name+" herd, its nest and any pack member. Keep its anatomy, relatives, behavior and field photos.","retire:"+value.trim_prefix("herd"))
        "forget_herd":
            if w.can_edit and value>=0 and value<w.colony.reserves.size():
                ask("Delete archived herd?","Permanently delete the "+w.colony.reserves[value].name+" family. Other saved designs and field photos will stay in place.","forget:"+str(value))
        "open_wings":
            if page=="tailwind" and w.tailwind.at_launch(w):
                enter_editor("Traits")
                if is_instance_valid(edit):
                    edit.act("slot:back")
                    if not w.has_wings():edit.act("part:wings")
                    else:edit.wing_view()
        "depart":
            if page=="tailwind" and w.tailwind.begin(w):
                recover_view()
                handle_events()
                view.move(.016,true)
                commit_save(false)
            else:cue("blocked")
        "snack":
            if page!="pouch" or not w.snack():
                cue("blocked")
                return
            recover_view()
            handle_events()
        "parts":enter_editor("Details")
        "resident":open_page("journal",w.ranges.dens[panels.selected_den].kind)
        "save":commit_save()
        "learned":
            handle_events()
            commit_save(false)
        "options","map","saves","help","licenses","album":open_page(key)
        "recall":
            if not w.can_edit:panels.toast("You can return home when danger has passed.")
            else:
                w.recall()
                recover_view()
                view.move(.01,true)
                commit_save(false)
        "end":ask("End encounter?","This will end the current encounter. You can try it again later.","end")
        "changed":settings_changed(value)
        "photo":begin_photo(value if value is String else "")
        "lens","weather":update_photo()
        "snap":capture_photo()
        "quit":quit_safely()
        "recover":ask("Restore backup?","The previous save for lineage %d will replace the current one."%value,"recover:"+str(value))
        "fresh":
            if Archive.overview(value).is_empty():offer_founders(value)
            else:ask("Start over?","Lineage %d will be replaced by a new hatchling. Export a copy first if you want to keep this save."%value,"fresh:"+str(value))
        "load":switch_world(Archive.resume(value),value,false)
        "import":file_dialog=Files.choose(self,"json",false,"Import lineage","",read_lineage.bind(int(value)))
        "export":
            var name=w.player.name if value==save_slot else Archive.overview(value).get("name","Wild")
            file_dialog=Files.choose(self,"json",true,"Export lineage","Bloomwild - "+name,export_lineage.bind(int(value)))
        "yes":
            var cmd=value.get_slice(":",0)
            var id=int(value.get_slice(":",1))
            match cmd:
                "build_shelter":
                    var den_id=value.get_slice(":",1)
                    var ok=w.shelter(den_id)
                    go_back()
                    if ok:
                        commit_save(false)
                        panels.toast("Shelter built   ·   Open the map to travel")
                    else:panels.toast("Return to this nest to build your shelter.")
                "retire","forget":change_herd(cmd,id)
                "end":end_encounter()
                "stop_quit":
                    end_encounter()
                    quit_safely()
                "discard_quit":quit_safely(true)
                "fresh":offer_founders(id)
                "recover":switch_world(Archive.resume(id,true),id,true)
                "import":
                    switch_world(Archive.unpack(imported),id,true)
                    imported={}
    render_controls()


func change_herd(cmd:String,index:int):
    if not w.can_edit or page!="confirm":return
    var ranch=panels.ranch
    var archived=cmd=="retire"
    if archived:
        var id="herd"+str(index)
        if not w.colony.retire(w,id):return
        var den=w.colony.den_id(id)
        view.garden.remove_den(den)
        view.actors.prune(w)
        view.hovered={}
        panels.species=""
        panels.selected_den=""
        panels.choose_point({})
        view.move(.016,true)
        ranch.current=w.colony.empty_slot()
        ranch.taken=0
    else:
        if not w.colony.release_archive(index):return
    ranch.on_file=not w.colony.reserves.is_empty()
    # A previous entry may point to an animal or nest which no longer exists.
    history.clear()
    open_page("journal","Herds",true)
    if commit_save(false):
        cue("saved")
        panels.toast("Herd archived" if archived else "Archived family deleted")
    else:panels.toast("Change not saved yet. Check available disk space.")

func begin_photo(requested=""):
    if page=="photo" or w.down or not w.duet.is_empty():return
    if view.cam.photo:return
    finder.requested=requested
    panels.journal.sought=requested
    panels.journal.reviewing=""
    panels.journal.retake=false
    view.cam.photo_start()
    resize()
    panels.photo_mods={"photo_fov":view.cam.fov,"photo_time":w.day,"roll":.0,"aperture":.0}
    panels.sky_cycle="Auto"
    panels.photo_row=-1
    panels.photo_controls=true
    attributes=CameraAttributesPractical.new()
    view.cam.attributes=attributes
    open_page("photo")
    update_photo()

func update_photo():
    if not view.cam.photo:return
    var opt=panels.photo_mods
    view.cam.photo_fov=opt.photo_fov
    view.cam.roll=opt.roll
    view.climate.photo_time=opt.photo_time
    view.climate.preset=panels.sky_cycle
    if attributes:
        attributes.dof_blur_amount=.362*opt.aperture
        attributes.dof_blur_far_enabled=opt.aperture>.008
        attributes.dof_blur_near_enabled=opt.aperture>.008
        attributes.dof_blur_far_distance=view.cam.photo_dist+1.344
        attributes.dof_blur_far_transition=4.216
        attributes.dof_blur_near_distance=maxf(.166,view.cam.photo_dist-1.358)
        attributes.dof_blur_near_transition=2.54
    view.move(.0,true)
    panels.journal.set_frame(finder.scan(view,w))
    panels.queue_redraw()

func end_photo():
    if not view.cam.photo:return
    view.cam.photo_end()
    finder.hidden_by.clear()
    finder.subjects.clear()
    finder.choices.clear()
    finder.best.clear()
    panels.journal.matches.clear()
    resize()
    attributes=null
    view.climate.photo_time=-1.
    view.climate.preset="Auto"
    view.move(.016,true)

func capture_photo():
    if capturing or not visual:return
    capturing=true
    last_photo_error=""
    panels.hide()
    var date=Time.get_datetime_string_from_system(false,false).replace(":","-")
    var dir=OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join("Bloomwild")
    if qa:dir=ProjectSettings.globalize_path(Wild.save_dir+"photos")
    if not dir.is_absolute_path() or DirAccess.make_dir_recursive_absolute(dir)!=OK:
        dir=ProjectSettings.globalize_path(Wild.save_dir+"photos")
        DirAccess.make_dir_recursive_absolute(dir)
    var path=dir.path_join(Design.label(w.player.name)+" - "+date+".png")
    if FileAccess.file_exists(path):path=path.get_basename()+"-"+str(Time.get_ticks_msec())+".png"
    for j in 2:
        await get_tree().process_frame
        await RenderingServer.frame_post_draw
    var image=get_viewport().get_texture().get_image()
    var status=image.save_png(path)
    # An existing Pictures folder can be visible but unwritable.
    var backup=ProjectSettings.globalize_path(Wild.save_dir+"photos")
    if status!=OK and dir!=backup and DirAccess.make_dir_recursive_absolute(backup)==OK:
        dir=backup
        path=dir.path_join(path.get_file())
        if FileAccess.file_exists(path):path=path.get_basename()+"-"+str(Time.get_ticks_msec())+".png"
        status=image.save_png(path)
    if status==OK:
        last_photo_path=path
        var subject=panels.journal.entry()
        if subject and (not subject.id in Research.ledger(w.p,subject.id) or panels.journal.retake):
            var dna=Research.file(w,subject,image,panels.journal.retake)
            if not unsafe_save:commit_save(false)
            panels.journal.retake=false
            panels.journal.reviewing=""
            panels.journal.choose(subject.id)
            panels.journal.set_frame(finder.scan(view,w))
            var msg=Research.card(subject.id).title
            if dna:msg+="    +%d DNA"%dna
            if dna and subject.id in Research.MOMENTS:msg+="    ·    Paint   "+Research.card(subject.id).paint
            elif dna and w.p.studies.size()==Research.GUIDE.size():msg+="    ·    All studies complete"
            panels.toast(msg+"    ·    Saved to "+ProjectSettings.localize_path(dir).replace(OS.get_system_dir(OS.SYSTEM_DIR_PICTURES),"Pictures"))
        else:panels.toast("Saved to "+ProjectSettings.localize_path(dir).replace(OS.get_system_dir(OS.SYSTEM_DIR_PICTURES),"Pictures"))
        photo_saved.emit(path)
        cue("shutter")
    else:
        last_photo_error=error_string(status)
        panels.toast("Couldn’t save image. "+last_photo_error)
    capturing=false
    panels.show()
    panels.queue_redraw()

func handle_events():
    if not w.duet.is_empty() and hide_ui:
        hide_ui=false
        render_controls()
    if w.events.is_empty():return
    var queue=w.events
    w.events=[]
    for e in queue:
        view.event(e)
        hud.event(e)
        audio_mix.event(e)
        if controller.live:controller.feedback(self,e)
        match e.event:
            "keepsake":
                if visual and e.chapter<5:keepsake.queue(e.chapter)
            "tailwind":open_page("tailwind")
            "den":
                panels.gift_host=e.id if e.get("nest_gift",false) else ""
                open_page("den",e.id)
            "home":open_page("home")
            "trial":open_page("trial",e.site)
            "faint":open_page("faint")
            "impact":
                # A few frames of weight on each clean hit. Never stack them.
                if hit_pauses and not Wild.settings.reduce_motion and playclock>impact_ready:
                    impact=e.time
                    impact_ready=playclock+e.time+.16
            "race_end":
                if not w.trial and not w.down and w.race_result:
                    if not qa_no_auto():commit_save(false)
                    open_page("race")
            "finish":
                finish=7.42
                w.b.immunity=9.
                w.cancel_route()
                view.cam.finish_clock=.0
                render_controls()
                commit_save(false)

func remember_family():
    if not visual or not is_inside_tree() or get_viewport().disable_3d:return
    var tex=get_viewport().get_texture()
    if not tex or tex.get_width()<32 or tex.get_height()<32:return
    var photo=tex.get_image()
    if not photo or photo.is_empty():return
    var factor=minf(1.,1160./maxf(photo.get_width(),photo.get_height()))
    if factor<1.:photo.resize(maxi(1,roundi(photo.get_width()*factor)),maxi(1,roundi(photo.get_height()*factor)),Image.INTERPOLATE_BILINEAR)
    panels.legacy_photo=ImageTexture.create_from_image(photo)
    var card=Research.print_photo(photo)
    if card:
        w.memories.family=card
        if 5 in w.memories.entries:w.memories.entries[5].photo=card
        w.save()
        if qa_no_auto():commit_save(false)

func move_held():
    if controller.live:return controller.motion()
    if Input.is_key_pressed(KEY_META) or Input.is_key_pressed(KEY_CTRL):return Vector2.ZERO
    var arrows=page!="photo" or not panels.photo_controls
    var x=float(Input.is_physical_key_pressed(KEY_D) or (arrows and Input.is_key_pressed(KEY_RIGHT)))-float(Input.is_physical_key_pressed(KEY_A) or (arrows and Input.is_key_pressed(KEY_LEFT)))
    var y=float(Input.is_physical_key_pressed(KEY_S) or (arrows and Input.is_key_pressed(KEY_DOWN)))-float(Input.is_physical_key_pressed(KEY_W) or (arrows and Input.is_key_pressed(KEY_UP)))
    return Vector2(x,y).limit_length(1.)

func listening()->bool:
    if controller.live:return controller.sense and controller.focused
    if Input.is_key_pressed(KEY_META) or Input.is_key_pressed(KEY_CTRL):return false
    return Input.is_key_pressed(KEY_Q) or Input.is_key_pressed(KEY_4)

func tick(dt:float,direction=Vector2.ZERO,run=false,jumping=false):
    if not in_game or exiting:return
    finish_autosave()
    playclock+=dt
    step+=dt
    overlay_lock=maxf(.0,overlay_lock-dt)
    last_hover-=dt
    retry_save-=dt
    var studio=is_instance_valid(edit)
    if not w.events.is_empty():handle_events()
    if studio:
        if proving:proving.tick(dt,direction,run,jumping)
        else:audio_mix.craft(edit,dt)
        audio_mix.tick(dt,view.climate,true,false)
        if quit_requested and edit.modal.is_empty():quit_requested=false
        return
    if choosing:
        choosing.update(dt)
        audio_mix.tick(dt,view.climate,false,false)
        return
    if page:
        panels.tick(dt)
        audio_mix.sync_preview(panels.viewer.sound)
        if page=="photo" and not capturing:
            var axis=float(Input.is_physical_key_pressed(KEY_E))-float(Input.is_physical_key_pressed(KEY_Q))
            if direction!=Vector2.ZERO or axis!=0:
                view.cam.photo_pan(Vector3(direction.x,axis,direction.y)*(6.19 if run else 2.41)*dt)
                update_photo()
        audio_mix.tick(dt,view.climate,false,true)
        return
    if finish>0.:
        # Read just one rendered frame in the middle of the camera sweep.
        # Early skips use the chapter plate instead of a half-cut transition.
        if finish>3.42 and finish-dt<=3.42:remember_family()
        finish=maxf(.0,finish-dt)
        view.cam.finish_clock+=dt
        w.clock+=dt
        w.b.moving=.0
        w.b.happy=.613
        if finish<=0.:
            view.cam.finish_clock=-1.
            open_page("complete")
    elif impact>0. and not page:impact-=dt
    else:
        w.update(dt,Vector2(-direction.x,-direction.y) if w.tailwind.active else direction.rotated(-view.cam.heading),run,jumping,listening())
        handle_events()
    if w.save_pending and not unsafe_save and not qa_no_auto():
        flush+=dt
        if retry_save<=0. and (flush>.524 or w.save_clock<.087) and not autosave.active():
            if autosave.begin(w,save_slot):flush=.0
            else:commit_save(false)
    view.move(dt*.06 if impact>0. else dt)
    if visual:keepsake.consider(self,dt)
    if not page:
        update_hover()
        hud.tick(dt)
    audio_mix.tick(dt,view.climate,false,false)

func qa_no_auto()->bool:
    return qa and "--allow-save" not in OS.get_cmdline_user_args()

func update_hover():
    if last_hover>0:return
    last_hover=.078
    if not inside_window or is_drag or not w.duet.is_empty():
        view.hovered={}
        if is_drag:Input.set_default_cursor_shape(Input.CURSOR_DRAG)
        return
    if hud.hover or hide_ui:view.hovered={}
    elif visual:view.hovered=view.find(pointer)
    if visual:Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if hud.hover or view.hovered else Input.CURSOR_ARROW)

func _process(dt:float):
    if not in_game or manual_mode or freeze or exiting:return
    if controller.live:controller.tick(self,minf(dt,.079))
    tick(minf(dt,.114),move_held(),controller.sprint() or Input.is_key_pressed(KEY_SHIFT),controller.jump or Input.is_physical_key_pressed(KEY_SPACE))

func actuate(key:String):
    if not w or page or is_instance_valid(edit) or not key:return
    if finish>0:
        finish=.001
        return
    if key=="pause":
        open_page("pause")
        return
    if key=="sound":
        Wild.settings.sound=not Wild.settings.sound
        settings_changed("sound")
        Wild.save_settings()
        if Wild.settings.sound:cue("toggle_on")
        return
    if w.dive.active and key not in ["map","goals","journal","help","quick","photo","hide","center","save"]:
        if key=="dash":w.press_movement(key,move_held().rotated(-view.cam.heading))
        elif key=="evolve":w.toast("Surface to change your body","waves",World.ICE)
        else:w.act(key)
        handle_events()
        return
    if key=="dive":
        w.act("dive")
        handle_events()
        return
    if key=="outing":
        if not w.outing.launch(w):
            if not w.family_count:w.toast("Hatch a yearling at home first","nest",World.SAGE)
            elif w.outing.going_home:w.toast("Wait for your yearling to come home","nest",World.SAGE)
            elif w.p.lessons.size()>=3:w.toast("Your three young have learned your call","hatch",World.SAGE)
            elif w.p.stage==5:w.toast("Gather your kin at home first","nest",World.SAGE)
            elif w.p.lessons.size()==2 and not w.p.finished:w.toast("Your third egg hatches at the journey’s end","hatch",World.SAGE)
            elif w.p.lessons.size()>=w.family_count:w.toast("Hatch another egg at home first","nest",World.SAGE)
            elif not w.at_nest():w.toast("Start from your home nest","nest",World.GOLD)
            else:w.toast("Let your yearling settle first","hatch",World.SAGE)
        handle_events()
        return
    if key=="rest_time":
        open_rest()
        return
    if w.nacre.active and not w.duet:
        if key in ["sing","hail","use"]:w.act("use");handle_events();return
        if key=="cancel":w.nacre.cancel();w.cancel_route();return
        if key not in ["pause","goals","map","sound","quick","photo","center","hide","save","help","journal"]:w.nacre.cancel()
    if w.tailwind.active and key not in ["sound","pause","map","goals","help","journal","hide","center","save","quick","photo"]:
        if key in ["jump","technique","use"]:w.act(key)
        elif key=="cancel":w.tailwind.end(w)
        return
    if not w.duet.is_empty():
        if key.begins_with("note-"):w.answer(int(key.get_slice("-",1)))
        elif key=="leave-song":w.leave_song()
        elif key=="replay":w.replay()
        handle_events()
        return
    match key:
        "skip_tutorial":
            hud.coach.lesson.skip(w)
            cue("tap")
        "map","goals","journal","help","pouch","instincts","skills","feats","quick":
            open_page(key)
            cue("focus")
        "evolve","studio":
            var gift=hud.field.preview_part(w) if key=="evolve" and hud.visible else ""
            if gift:
                enter_editor(gift)
                return
            var step=w.guide.get("kind")
            var needs_move=step=="practice" and w.guiding and not w.marker() and not w.waypoint
            enter_editor("Details" if step in ["adapt","traits"] or needs_move else "Anatomy")
            if edit and needs_move:edit.act("open_moves")
        "photo":begin_photo()
        "hide":
            hide_ui=not hide_ui
            hud.hover=""
            render_controls()
        "center":view.cam.recenter(w)
        "save":commit_save()
        "cancel":
            w.cancel_route()
            w.selected={}
        "food":
            var food=w.find_meal()
            if food:w.interact(food)
            elif w.player.food<70. and w.can_snack():
                open_page("pouch")
                panels.nav.key="snack"
            elif w.orders.option(w)=="fetch":
                w.toast("Let your pack find a sunfruit   ·   "+("RS" if controller.live else "G"),"fruit")
            else:w.toast("Use Sense to find fruit or meat.","fruit")
        "invitation":
            var offer=w.ranges.offer
            if offer:
                w.mark_location(offer.pos,offer.title,offer.icon,World.GOLD)
                w.toast("Following "+offer.title,"flag")
        "jump","dash":w.press_movement(key,move_held().rotated(-view.cam.heading))
        "use","bite","sing","offer","sense","call","pack","technique","cycle","hail":
            w.act(key)
        _:
            if key.begins_with("pack-"):open_page("journal",key.trim_prefix("pack-"))
            elif key.begins_with("vital"):open_page("pouch")
    handle_events()

func keyboard(event:InputEventKey):
    if not event.pressed or event.echo:return
    var k=event.keycode
    if k==KEY_F11:
        Wild.settings.fullscreen=not Wild.settings.fullscreen
        settings_changed("fullscreen")
        Wild.save_settings()
        return
    if event.is_command_or_control_pressed():
        if k==KEY_S and page=="":actuate("save")
        elif k==KEY_Q:quit_safely()
        return
    if finish>0.:
        if k in [KEY_ESCAPE,KEY_ENTER,KEY_SPACE]:finish=.001
        return
    if page:
        if page=="quick" and k in KEYS and k!=KEY_ESCAPE:
            if k==KEY_T:go_back();return
            for pick in Panels.QUICK:
                if pick[0]==KEYS[k]:panels.activate("quick:"+pick[0]);return
        if page=="journal" and panels.journal.inspecting:
            if k in [KEY_ESCAPE,KEY_J,KEY_ENTER,KEY_SPACE]:panels.activate("enlarge")
            return
        if k==KEY_ESCAPE:
            go_back()
            return
        if k==KEY_N and page in ["home","den","map"]:
            open_rest()
            return
        if panels.nav.handle(panels,event):return
        if page=="photo":
            if k==KEY_P:go_back()
            elif k in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:panels.photo_nudge(k)
            elif k==KEY_TAB:
                panels.photo_controls=not panels.photo_controls
                panels.queue_redraw()
            elif k in [KEY_ENTER,KEY_KP_ENTER]:capture_photo()
            elif k==KEY_F:
                finder.focus(view,panels.journal.entry())
                update_photo()
            elif k==KEY_G:panels.activate("cycle-study")
            elif k==KEY_J:
                end_photo()
                open_page("journal","Studies",true)
            elif k==KEY_C:
                var v=view.cam
                v.frame_point=v.shot_center
                v.photo_dist=v.distance
                update_photo()
        elif page=="album":
            if k in [KEY_SPACE,KEY_ENTER]:panels.activate("transport:play")
            if k in [KEY_LEFT,KEY_RIGHT]:panels.activate("transport:"+("-1" if k==KEY_LEFT else "1"))
        elif page=="licenses":
            if k in [KEY_UP,KEY_DOWN,KEY_PAGEUP,KEY_PAGEDOWN]:
                var step_size=17 if k in [KEY_PAGEUP,KEY_PAGEDOWN] else 1
                panels.activate("paper:"+str(-step_size if k in [KEY_UP,KEY_PAGEUP] else step_size))
            if k in [KEY_LEFT,KEY_RIGHT]:panels.activate("credit:"+str(posmod(panels.license_page+(-1 if k==KEY_LEFT else 1),Panels.CREDITS.size())))
        elif page=="confirm" and k in [KEY_ENTER,KEY_KP_ENTER]:
            # A held Return from the previous screen must not approve a file
            # replacement. Use the same initial selection as the controller.
            var initial=InputEventKey.new()
            initial.keycode=KEY_TAB
            initial.pressed=true
            panels.nav.handle(panels,initial)
        elif page=="tailwind" and k in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:dispatch("depart" if w.has_wings() else "open_wings")
        elif page=="faint" and k in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:dispatch("rematch" if w.can_retry_guardian() else "rescue")
        elif page in ["complete","race","intro"] and k in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:recover_view()
        elif page=="pause" and k in [KEY_ENTER,KEY_SPACE]:recover_view()
        elif page in Panels.PAGES or page in ["pause","help"]:
            if k in PAGES:
                var id=PAGES[k]
                if id==page:go_back()
                elif page in Panels.PAGES and id in Panels.PAGES:open_page(id,"",true)
                else:open_page(id)
            elif page=="map":
                if k in [KEY_EQUAL,KEY_PLUS,KEY_KP_ADD]:panels.activate("plus")
                elif k in [KEY_MINUS,KEY_KP_SUBTRACT]:panels.activate("minus")
                elif k==KEY_C:panels.activate("home")
                elif k==KEY_0:panels.activate("reset")
        return
    if not w.duet.is_empty():
        if k in [KEY_1,KEY_2,KEY_3]:
            actuate("note-"+str(k-KEY_1))
        elif k==KEY_R:actuate("replay")
        elif k==KEY_ESCAPE:actuate("leave-song")
        elif k==KEY_U:actuate("sound")
        return
    if k==KEY_ESCAPE and w.nacre.active and not w.duet:
        actuate("cancel")
        return
    if k==KEY_ESCAPE and w.route:
        actuate("cancel")
        return
    if KEYS.has(k):actuate(KEYS[k])

func point_hit(p:Vector2):
    if page:return panels.key_at(p)
    if hide_ui:return ""
    return hud.key_at(p)

func wheel_zoom(p:Vector2,n:float):
    if page and page!="photo":panels.scroll_at(p,n)
    else:
        view.cam.magnify(w,.119*n)
        if page=="photo":update_photo()

func mouse_press(event:InputEventMouseButton):
    pointer=event.position
    var k=event.button_index
    if k==MOUSE_BUTTON_WHEEL_UP or k==MOUSE_BUTTON_WHEEL_DOWN:
        if event.pressed:wheel_zoom(pointer,(-1. if k==MOUSE_BUTTON_WHEEL_UP else 1.)*maxf(.084,event.factor))
        return
    if k not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE]:return
    if event.pressed:
        if finish>0.:finish=.001;return
        if k==MOUSE_BUTTON_RIGHT and page and page!="photo":
            go_back()
            return
        origin=pointer
        mouse_down=k
        accumulated=Vector2.ZERO
        is_drag=false
        left_key=point_hit(pointer)
        if page and (page!="photo" or left_key):
            panels.press_at(pointer)
        elif k==MOUSE_BUTTON_LEFT and left_key:
            hud.held=left_key
            hud.queue_redraw()
    elif mouse_down==k:
        mouse_down=0
        var saved=left_key
        left_key=""
        if page and (page!="photo" or saved):
            panels.release_at(pointer)
        elif not page and not is_drag:
            if k==MOUSE_BUTTON_LEFT and saved:
                if saved==point_hit(pointer):actuate(saved)
            elif k in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT] and w.duet.is_empty() and not point_hit(pointer):
                view.click(pointer,k==MOUSE_BUTTON_RIGHT)
                handle_events()
        hud.held=""
        is_drag=false
        last_hover=.0

func mouse_motion(event:InputEventMouseMotion):
    pointer=event.position
    if page and (page!="photo" or left_key or not mouse_down):
        panels.pointer_motion(pointer)
        if visual:Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if panels.hover and panels.hover!="chart" else Input.CURSOR_ARROW)
        return
    if not page and not hide_ui:hud.pick(pointer)
    if mouse_down and not left_key and finish<=0:
        accumulated+=event.relative
        if not is_drag and (pointer.distance_to(origin)>=4. or accumulated.length()>=5.):is_drag=true
        if is_drag:
            view.cam.orbit(w,accumulated)
            accumulated=Vector2.ZERO
            if page=="photo":update_photo()

func _input(event:InputEvent):
    if not in_game or exiting or is_instance_valid(file_dialog) or capturing:return
    if controller.input(self,event):
        get_viewport().set_input_as_handled()
        return
    if is_instance_valid(edit):return
    if choosing:
        if event is InputEventKey and (event.keycode==KEY_F11 or (event.is_command_or_control_pressed() and event.keycode==KEY_Q)):
            keyboard(event)
            get_viewport().set_input_as_handled()
        elif choosing.control(event):
            get_viewport().set_input_as_handled()
        return
    if event is InputEventKey:keyboard(event)
    elif event is InputEventMouseButton:mouse_press(event)
    elif event is InputEventMouseMotion:mouse_motion(event)
    elif event is InputEventMagnifyGesture:
        var k=log(clampf(event.factor,.611,1.622))
        if page=="map":panels.zoom_by(exp(k),event.position/panels.unit)
        elif not page or page=="photo":
            view.cam.magnify(w,-k)
            if page=="photo":update_photo()
    elif event is InputEventPanGesture:
        if page and page!="photo":
            if page=="map":
                panels.chart_focus+=event.delta*18.*panels.meters
                panels.confine()
                panels.queue_redraw()
            else:panels.scroll_at(event.position,event.delta.y)
        else:
            view.cam.orbit(w,event.delta*10.14)
            if page=="photo":update_photo()
    else:return
    get_viewport().set_input_as_handled()


func offer_founders(slot:int,initial=false):
    if choosing or slot<1 or slot>Archive.SLOTS:return
    if not initial:
        if not commit_save(false):return
        earlier_world=w
        earlier_slot=save_slot
        save_slot=slot
        load_world(World.new())
        first_saved=false
    hide_ui=false
    choosing=Hatching.new()
    add_child(choosing)
    choosing.setup(self,slot,not initial)
    choosing.action.connect(founder_action)
    cursor_clear()
    render_controls()

func remove_founders():
    choosing.leave_preview()
    choosing.hide()
    choosing.queue_free()
    choosing=null
    earlier_world=null

func founder_action(id:String):
    if not choosing:return
    match id:
        "edit":
            choosing.hide()
            w.player.name=choosing.names[choosing.current]
            enter_editor()
        "enter":
            begin_lineage(w.player.model,choosing.names[choosing.current])
        "return":
            var previous=earlier_world
            if not previous:return
            remove_founders()
            first_saved=true
            save_slot=earlier_slot
            load_world(previous)
            open_page("pause")
            open_page("saves")

func begin_lineage(model:Dictionary,species:String,complete:Dictionary={}):
    if not choosing:return
    var snapshot=Design.clean(model)
    if not snapshot or not Hatching.Catalog.hatch(w,choosing.current,snapshot,species):
        choosing.show()
        recover_view()
        return
    w.record("Hatched as "+w.player.name,"egg")
    w.refresh_goals()
    view.actors.prepare_player(complete)
    view.actors.grow(w)
    choosing.restore_camera()
    remove_founders()
    w.b.happy=1.03
    w.player.health=w.health_max
    w.events.clear()
    w.memories.mark(w,-1)
    hud.setup(w,view,fx)
    view.move(.018,true)
    recover_view()
    if commit_save(false):
        if not qa:Archive.select(save_slot)
    else:
        w.save_pending=true
        retry_save=3.
    cue("welcome")
    overlay_lock=.247
    if Wild.settings.hints:
        w.p.lesson=0
        open_page("intro")

