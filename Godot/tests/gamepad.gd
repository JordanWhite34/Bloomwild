extends "res://tests/rest_stops.gd"
var pad_id=8

func btn_axis(id:int,value:float):
    var event=InputEventJoypadMotion.new()
    event.device=pad_id
    event.axis=id
    event.axis_value=value
    post(event)

func button_state(id:int,active:bool):
    var e=InputEventJoypadButton.new()
    e.device=pad_id
    e.button_index=id
    e.pressed=active
    e.pressure=1. if active else .0
    post(e)

func press_btn(id:int):
    button_state(id,true)
    button_state(id,false)
    await get_tree().process_frame

func clocks(dt=.04):
    controller.tick(self,dt)
    tick(dt,move_held(),controller.sprint(),controller.jump)

func flight():
    await entered_world
    manual_mode=true
    for i in range(-10,11):
        for j in range(-10,11):
            var d=Vector2(float(i)*.1,float(j)*.1)
            var v=controller.stick(d)
            check("dead zone" if d.length()<.185 else "stick "+str(d),
                v.is_finite() and v.length()<1.0001 and (v==Vector2.ZERO if d.length()<=.185 else v.normalized().dot(d.normalized())>.999))
    btn_axis(JOY_AXIS_RIGHT_X,.11)
    check("ignore stick drift",not controller.live)
    if not choosing:offer_founders(1,true)
    await get_tree().process_frame
    var first=choosing.current
    await press_btn(JOY_BUTTON_DPAD_RIGHT)
    check("appearance via pad",controller.live and choosing.current!=first)
    await press_btn(JOY_BUTTON_DPAD_LEFT)
    check("back to founder",choosing.current==first)
    await press_btn(JOY_BUTTON_Y)
    check("call via Y",choosing.voice_at>.0)
    var angle=choosing.turn
    btn_axis(JOY_AXIS_RIGHT_X,.95)
    clocks(.113)
    btn_axis(JOY_AXIS_RIGHT_X,.0)
    check("inspect preview",absf(choosing.turn-angle)>.16)
    await press_btn(JOY_BUTTON_X)
    clocks()
    check("edit before hatching",choosing and not choosing.visible and is_instance_valid(edit))
    if is_instance_valid(edit):
        var preview=choosing.turn
        var studio_yaw=edit.s.yaw
        await press_btn(JOY_BUTTON_DPAD_RIGHT)
        check("hidden preview keeps its ancestor",choosing and choosing.current==first and edit.page=="Details" and edit.part_page=="Shop")
        btn_axis(JOY_AXIS_RIGHT_X,.87)
        clocks(.084)
        btn_axis(JOY_AXIS_RIGHT_X,.0)
        check("turn the studio animal",absf(studio_yaw-edit.s.yaw)>.075 and choosing.turn==preview)
        var tab=find_ui("page:Paint")
        if tab:
            controller.point(self,tab.get_global_rect().get_center()-controller.position)
            await get_tree().process_frame
            await press_btn(JOY_BUTTON_A)
        check("click can never hatch from behind the studio",is_instance_valid(edit) and choosing and edit.page=="Paint" and not first_saved)
        if not choosing or not edit:
            await shutdown_test()
            return
        await press_btn(JOY_BUTTON_Y)
        clocks()
        for frame in 5:
            if not proving or proving.ready_to_play:break
            await get_tree().process_frame
        check("visit practice before hatching",proving and proving.ready_to_play)
        if proving:
            var old_yaw=proving.sim.camera_yaw
            btn_axis(JOY_AXIS_RIGHT_X,-.92)
            clocks(.106)
            btn_axis(JOY_AXIS_RIGHT_X,.0)
            check("turn in practice",absf(angle_difference(old_yaw,proving.sim.camera_yaw))>.03 and choosing.turn==preview)
            await press_btn(JOY_BUTTON_A)
            check("jump in practice",proving.sim.b.jumps>=1 and not first_saved)
            await press_btn(JOY_BUTTON_START)
            clocks()
            check("back in studio",not proving and edit.visible)
            if proving:return_from_test()
        await press_btn(JOY_BUTTON_B)
        clocks()
        check("cancel before hatching",not is_instance_valid(edit) and choosing and choosing.visible and choosing.current==first)
        if edit:edit.leave_editor(false)
    check("no preview save",not first_saved and Archive.overview(save_slot).is_empty())
    await press_btn(JOY_BUTTON_A)
    for i in 4:clocks()
    check("play",not choosing and hud.pad and page=="intro")
    await press_btn(JOY_BUTTON_A)
    check("start the tutorial with A",not page and w.p.lesson==0)
    hud.coach.lesson.skip(w)
    var hatchling=Archive.resume(save_slot)
    check("controller hatch persisted",first_saved and hatchling and hatchling.player.name==w.player.name and hatchling.player.dna==w.player.dna and hatchling.player.model==w.player.model)
    var pos0=w.player.pos
    btn_axis(JOY_AXIS_LEFT_Y,-1.)
    check("analog input",move_held()==Vector2.UP)
    btn_axis(JOY_AXIS_TRIGGER_LEFT,1.)
    for i in 12:clocks()
    check("sprint",w.player.pos.distance_to(pos0)>1. and w.player.stamina<99.)
    btn_axis(JOY_AXIS_LEFT_Y,.0)
    btn_axis(JOY_AXIS_TRIGGER_LEFT,.0)
    await press_btn(JOY_BUTTON_A)
    check("jump",w.b.jumps==1 and w.b.vy>.0)
    for i in 30:clocks()
    await press_btn(JOY_BUTTON_LEFT_SHOULDER)
    check("sense",w.scanned>.0 and not controller.sense and not w.prowl.active)
    button_state(JOY_BUTTON_LEFT_SHOULDER,true)
    for i in 13:clocks()
    check("hold to prowl on cooldown",controller.sense and w.prowl.active and w.prowl.weight>.801)
    button_state(JOY_BUTTON_LEFT_SHOULDER,false)
    clocks()
    check("let go to walk normally",not controller.sense and not w.prowl.active)
    w.battle=1.
    w.route=[w.player.pos+Vector2.UP*7.]
    await press_btn(JOY_BUTTON_B)
    check("neutral B still stops the route",not w.route and not w.b.dash)
    btn_axis(JOY_AXIS_LEFT_X,1.)
    w.battle=.0
    w.route=[w.player.pos+Vector2.UP*7.]
    await press_btn(JOY_BUTTON_B)
    check("B stops peaceful travel without dashing",not w.route and not w.b.dash)
    w.battle=1.
    w.cooldown.dash=.58
    w.route=[w.player.pos+Vector2.UP*7.]
    await press_btn(JOY_BUTTON_B)
    check("cooldown still lets you stop",not w.route and not w.b.dash)
    w.cooldown.dash=.0
    w.route=[w.player.pos+Vector2.UP*7.]
    await press_btn(JOY_BUTTON_B)
    check("a combat dash cancels approach on the same frame",not w.route)
    w.battle=.0
    check("dash",w.b.dash>.2 and Wild.dir(w.b.dash_yaw).dot(Vector2.RIGHT.rotated(-view.cam.heading))>.98)
    btn_axis(JOY_AXIS_LEFT_X,.0)
    for i in 11:clocks()
    await press_btn(JOY_BUTTON_BACK)
    await get_tree().process_frame
    check("quick access",page=="quick" and live("quick:help"))
    await press_btn(JOY_BUTTON_DPAD_LEFT)
    check("map focus",panels.nav.key=="quick:map")
    await press_btn(JOY_BUTTON_A)
    await get_tree().process_frame
    check("map",page=="map")
    var zoom=panels.zoom
    btn_axis(JOY_AXIS_TRIGGER_RIGHT,.75)
    clocks(.14)
    check("map trigger",panels.zoom>zoom)
    btn_axis(JOY_AXIS_TRIGGER_RIGHT,.0)
    btn_axis(JOY_AXIS_RIGHT_X,.7)
    clocks()
    btn_axis(JOY_AXIS_RIGHT_X,.0)
    check("cursor moves",controller.cursor.visible and controller.position.is_finite())
    await press_btn(JOY_BUTTON_RIGHT_SHOULDER)
    check("next page",page=="journal")
    await press_btn(JOY_BUTTON_B)
    check("back into field",not page)
    # Keep the opening trigger held and let the next view run for a
    # quarter of a second. Neither the chart nor the model should zoom.
    btn_axis(JOY_AXIS_TRIGGER_LEFT,.95)
    await press_btn(JOY_BUTTON_DPAD_UP)
    await get_tree().process_frame
    check("map shortcut",page=="map")
    panels.zoom_by(2.,panels.map_box.get_center())
    zoom=panels.zoom
    for i in 6:
        btn_axis(JOY_AXIS_TRIGGER_LEFT,.93)
        clocks()
    check("map ignores opening LT",is_equal_approx(panels.zoom,zoom))
    btn_axis(JOY_AXIS_TRIGGER_RIGHT,.76)
    clocks(.11)
    check("other trigger still zooms",panels.zoom>zoom)
    btn_axis(JOY_AXIS_TRIGGER_RIGHT,.0)
    btn_axis(JOY_AXIS_TRIGGER_LEFT,.0)
    btn_axis(JOY_AXIS_TRIGGER_LEFT,.86)
    clocks(.16)
    check("released LT zooms",panels.zoom<zoom)
    await press_btn(JOY_BUTTON_B)
    clocks()
    check("leaving map does not sprint",not page and not controller.sprint())
    btn_axis(JOY_AXIS_TRIGGER_LEFT,.0)
    await press_btn(JOY_BUTTON_START)
    await get_tree().process_frame
    check("pause",page=="pause")
    await press_btn(JOY_BUTTON_A)
    check("resume",not page)
    begin_photo()
    var fov_before=panels.photo_mods.photo_fov
    await press_btn(JOY_BUTTON_DPAD_DOWN)
    await press_btn(JOY_BUTTON_DPAD_LEFT)
    check("photo lens",page=="photo" and panels.photo_row==0 and panels.photo_mods.photo_fov<fov_before)
    await press_btn(JOY_BUTTON_DPAD_UP)
    await press_btn(JOY_BUTTON_DPAD_LEFT)
    check("photo weather",panels.sky_cycle=="Rain" and view.climate.preset=="Rain")
    await press_btn(JOY_BUTTON_X)
    await press_btn(JOY_BUTTON_DPAD_RIGHT)
    check("photo hide locks settings",not panels.photo_controls and panels.sky_cycle=="Rain")
    await press_btn(JOY_BUTTON_X)
    for i in 5:
        await press_btn(JOY_BUTTON_DPAD_DOWN)
        await press_btn(JOY_BUTTON_DPAD_RIGHT)
        check("photo dial "+str(i),panels.photo_row==i)
    check("photo exposure",panels.photo_mods.aperture>.0 and panels.sky_cycle=="Auto")
    var grid=panels.thirds
    await press_btn(JOY_BUTTON_RIGHT_STICK)
    check("tripod grid",panels.thirds!=grid)
    await press_btn(JOY_BUTTON_B)
    check("back from photo",not page and not view.cam.photo)
    btn_axis(JOY_AXIS_TRIGGER_LEFT,.83)
    await press_btn(JOY_BUTTON_DPAD_DOWN)
    check("instincts",page=="instincts")
    btn_axis(JOY_AXIS_TRIGGER_LEFT,.0)
    await press_btn(JOY_BUTTON_B)
    w.battle=.0
    w.b.rest=.0
    w.b.stun=.0
    await press_btn(JOY_BUTTON_BACK)
    await get_tree().process_frame
    for i in 2:await press_btn(JOY_BUTTON_DPAD_RIGHT)
    check("evolve focus",panels.nav.key=="quick:evolve")
    await press_btn(JOY_BUTTON_A)
    await get_tree().process_frame
    check("studio",is_instance_valid(edit))
    clocks()
    if is_instance_valid(edit):
        var s=edit.s
        var original=s.yaw
        controller.tick(self,.02)
        btn_axis(JOY_AXIS_RIGHT_X,-.89)
        clocks()
        btn_axis(JOY_AXIS_RIGHT_X,.0)
        check("studio turn",absf(original-s.yaw)>.04 and controller.in_editor)
        var current=controller.position
        btn_axis(JOY_AXIS_LEFT_Y,.64)
        clocks()
        btn_axis(JOY_AXIS_LEFT_Y,.0)
        check("studio cursor",controller.position.distance_to(current)>6.)
        await press_btn(JOY_BUTTON_DPAD_RIGHT)
        check("switch edit mode",edit.page=="Details")
        await press_btn(JOY_BUTTON_DPAD_LEFT)
        check("return to anatomy",edit.page=="Anatomy")
        motion(Vector2(48.,60.))
        check("studio mouse takeover",not controller.live and not edit.pad_mode)
        btn_axis(JOY_AXIS_LEFT_X,.7)
        clocks()
        btn_axis(JOY_AXIS_LEFT_X,.0)
        check("studio stick takes pointer back",controller.live and controller.moved and edit.pad_mode)
        var control=find_ui("page:Paint")
        if control:
            var dest=control.get_global_rect().get_center()
            controller.point(self,dest-controller.position)
            await get_tree().process_frame
            await press_btn(JOY_BUTTON_A)
        check("pointer click",edit.page=="Paint")
        await press_btn(JOY_BUTTON_B)
        await get_tree().process_frame
        check("exit builder",not is_instance_valid(edit))
        if is_instance_valid(edit):edit.leave_editor(false)
    clocks()
    btn_axis(JOY_AXIS_TRIGGER_LEFT,.88)
    await press_btn(JOY_BUTTON_BACK)
    await get_tree().process_frame
    check("open builder with shortcut",is_instance_valid(edit))
    if is_instance_valid(edit):
        controller.tick(self,.02)
        controller.position=get_viewport().get_visible_rect().size*.65
        zoom=edit.s.zoom
        for i in 5:
            btn_axis(JOY_AXIS_TRIGGER_LEFT,.85)
            clocks()
        check("studio ignores opening LT",is_equal_approx(edit.s.zoom,zoom))
        btn_axis(JOY_AXIS_TRIGGER_LEFT,.03)
        btn_axis(JOY_AXIS_TRIGGER_LEFT,.87)
        clocks(.128)
        check("released LT zooms the model",edit.s.zoom>zoom)
    btn_axis(JOY_AXIS_TRIGGER_LEFT,.0)
    if is_instance_valid(edit):
        await press_btn(JOY_BUTTON_B)
        await get_tree().process_frame
    check("cancel builder via pad",not is_instance_valid(edit) and not page)
    var translations=[
        ["Bite now [1]","Bite now [RT]"],
        ["Jump now [Space]","Jump now [A]"],
        ["Dash sideways [3]","Dash sideways [B]"],
        ["Answer [2]   ·   Fruit [R]   ·   Bite foot [1]  1.6 s","Answer [RB]   ·   Fruit [Down]   ·   Bite foot [RT]  1.6 s"],
        ["Press Y if it waits.","Press D-pad Up if it waits."],
        ["Press 5 to heal for 2 s.","Press LT + Y to heal for 2 s."],
        ["Use X, then E. Press Y.","Use Y, then X. Press D-pad Up."],
        ["Climb 50 m in 3 s. 5 DNA.","Climb 50 m in 3 s. 5 DNA."],
        ["Press P to stop time, F to focus, then Enter to save.","Open Photo mode from View to stop time, Y to focus, then A to save."],
        ["Choose an instinct [K]","Choose an instinct [LT + Down]"]]
    for pair in translations:
        check("pad prompt "+pair[0],hud.controls(pair[0])==pair[1] and panels.controls(pair[0])==pair[1])
    for chapter in preload("res://simulation/journey.gd").OBJECTIVES:
        for row in chapter:
            var caption=panels.controls(row[3])
            check("readable "+row[0],caption.length()>10 and "‹" not in caption and "›" not in caption)
    btn_axis(JOY_AXIS_LEFT_Y,-.98)
    controller.connection(pad_id,false,weakref(self))
    check("disconnect pauses",page=="pause" and not controller.live and not controller.motion())
    recover_view()
    await press_btn(JOY_BUTTON_BACK)
    check("pad returns",controller.live)
    key(KEY_ESCAPE)
    check("keyboard takeover",not controller.live and not hud.pad and not page)
    for pair in translations:check("keyboard prompt "+pair[0],hud.controls(pair[0])==pair[0] and panels.controls(pair[0])==pair[0])
    w.p.stage=3
    w.p.level=4
    w.refresh_stats()
    w.refresh_goals()
    w.settle(w.sites.grove.pos)
    w.interact(w.sites.grove)
    tick(.04)
    await get_tree().process_frame
    panels.activate("challenge:fight")
    for i in 64:w.update(.04)
    check("duet sample",w.duet.get("phase")=="echo")
    if w.duet:
        for note in w.duet.notes:await press_btn([JOY_BUTTON_X,JOY_BUTTON_A,JOY_BUTTON_Y][note])
        check("three voice reply",w.duet.get("phase")=="cheer")
        await press_btn(JOY_BUTTON_B)
        check("leave song",not w.duet)
    await shutdown_test()

