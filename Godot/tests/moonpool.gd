extends "res://tests/rest_stops.gd"
const DT=1./30.

func ticks(n:int,v=Vector2.ZERO):
    for i in n:tick(DT,v)

func seat(at:Vector2,yaw:float,pitch:float,zoom:float):
    w.settle(at)
    w.player.yaw=yaw+PI
    w.camera_yaw=yaw
    w.camera_pitch=pitch
    w.camera_zoom=zoom
    w.started=true
    w.context()
    view.move(.02,true)
    ticks(7)

func flight():
    await entered_world
    manual_mode=true
    var s=view.shoals.sites[0]
    check("Journey pin at the first school",w.coldlight.NURSERY==s.home)
    w.p.level=2
    w.p.stage=1
    w.p.zones=Wild.regions.duplicate()
    w.player.food=100.
    w.refresh_stats()
    w.refresh_goals()
    w.day=.811
    w.p.seen.append("puffle")
    w.player.dna=317
    view.actors.grow(w)
    view.actors.streaming=false
    seat(s.home+Vector2(1.47,2.31),.507,.773,.842)
    ticks(41)
    check("Wet",w.b.swim)
    check("A call is offered",w.coldlight.prompt)
    await photo("pool")
    var original_hud=Wild.settings.hud
    for style in ["Full","Field"]:
        Wild.settings.hud=style
        hud.tick(.018)
        await get_tree().process_frame
        await get_tree().process_frame
        check(style+" offers one call",hud.tips.has("hail") and not hud.tips.has("offer") and not hud.tips.has("use"))
    hit_key(hud,"hail")
    check("Call",w.coldlight.guest==s)
    var start=w.player.dna
    ticks(44)
    await photo("ray")
    check("Approach replaces the call",not hud.tips.has("hail") and not hud.tips.has("offer") and hud.field.next_tip(hud)=="")
    Wild.settings.hud=original_hud
    var safety=0
    while safety<390 and not w.p.coldlight:
        tick(DT)
        safety+=1
    check("Earned Coldlight",w.p.coldlight and w.player.dna==start+w.coldlight.PRIZE)
    ticks(17)
    check("Light on water",view.shoals.last_count>0 and view.ground.waves.get_shader_parameter("plankton_count")==view.shoals.last_count)
    await photo("gift")
    ticks(20)
    enter_editor("Paint")
    for i in 5:await get_tree().process_frame
    check("Unlocked editor",edit and edit.coldlight)
    if edit:
        edit.act("paintmode:Markings")
        for i in 3:await get_tree().process_frame
        var slider=find_ui("marking:glow")
        check("Control",slider is HSlider)
        if slider:
            slider.value=.881
            for i in 3:await get_tree().process_frame
            check("Coat updated",is_equal_approx(edit.s.actor.material.get_shader_parameter("coldlight"),slider.value))
            slider.grab_focus()
            await photo("glow")
            edit.act("undo")
            await get_tree().process_frame
            check("Undo light",not edit.w.draft.get("markings",{}).has("glow"))
            edit.act("redo")
            await get_tree().process_frame
            edit.act("apply")
            for i in 3:await get_tree().process_frame
            check("Returned to field",not edit)
        if is_instance_valid(edit):exit_editor(false,{},"")
    check("Wearing the new markings",w.player.model.get("markings",{}).get("glow",.0)>.85)
    var saved=Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(w))))
    check("Saved glow",saved and saved.player.model.get("markings",{}).get("glow",.0)>.85 and saved.p.coldlight)
    hide_ui=true
    seat(s.home+Vector2(-1.14,1.62),-.42,.381,.68)
    w.player.yaw=1.63
    ticks(72)
    await photo("luminous")
    seat(s.home+Vector2(-.45,2.71),.22,.408,.719)
    ticks(36,Vector2.UP)
    await photo("wake")
    seat(Wild.Continent.ENTRY,-1.913,.096,.687)
    w.player.yaw=-.12
    ticks(21)
    await photo("midnight")
    w.day=.467
    view.move(.04,true)
    ticks(12)
    check("Gone at dawn",view.shoals.last_count==0 and view.ground.waves.get_shader_parameter("plankton_count")==0)
    await photo("noon")
    await shutdown_test()

