extends "res://bloomwild.gd"
var pos=Vector2(0,0)
var errors=0
var checks=0
var short_mode=false

func check(phrase,criterion):
    checks+=1
    if not criterion:
        print("FAILED ",phrase," in ",page)
        errors+=1
    else:print("pass ",phrase)

func snap(tag:String):
    await get_tree().process_frame
    if visual:
        await RenderingServer.frame_post_draw
        var path=Wild.captures+"pilot-"+tag+".png"
        var e=get_viewport().get_texture().get_image().save_png(path)
        if e!=OK:push_error("Saving "+tag+" failed")
    print("Shot ",tag,"   ",w.player.pos," ",page," ",hud.hits.size()," buttons")

func post(e):
    get_viewport().push_input(e,true)

func key(id:int):
    for pressed in [true,false]:
        var e=InputEventKey.new()
        e.keycode=id
        e.physical_keycode=id
        e.pressed=pressed
        post(e)

func motion(point:Vector2,held=false):
    var e=InputEventMouseMotion.new()
    e.relative=point-pos
    e.position=point
    e.global_position=point
    e.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
    pos=point
    post(e)

func down(value:bool):
    var e=InputEventMouseButton.new()
    e.position=pos
    e.global_position=pos
    e.button_index=MOUSE_BUTTON_LEFT
    e.pressed=value
    e.button_mask=MOUSE_BUTTON_MASK_LEFT if value else 0
    post(e)

func mouse(point:Vector2):
    motion(point)
    down(true)
    down(false)

func hit_key(surface,id:String):
    for row in surface.hits:
        if row[0]==id:
            var p=row[1].get_center()*surface.unit
            mouse(p)
            return
    print("No hit ",id)
    errors+=1

func find_ui(id:String):
    for c in edit.find_children("*","Control",true,false):
        if c.is_visible_in_tree() and c.get_meta("action_id","")==id and not c.is_queued_for_deletion():
            return c
    return null

func press_ui(id:String):
    var node=find_ui(id)
    if node:
        mouse(node.get_global_rect().get_center())
        await get_tree().process_frame
        return
    errors+=1
    print("Could not find ",id)

func flight():
    await entered_world
    var args=OS.get_cmdline_user_args()
    short_mode="--short" in args
    manual_mode=true
    print("Controls ",hud.size," x ",get_window().size)
    tick(.04)
    await snap("wild")
    if "--first" in args:
        await shutdown_test()
        return
    check("wild controls",hud.hits.size()>11)
    if "--only-builder" not in args:
        var f=w.closest_food(17.,"sunfruit")
        var aim=view.cam.unproject_position(Wild.point(f.pos,.72))
        print("Target ",f.pos," ",aim)
        motion(aim);down(true);down(false)
        check("click path",not w.route.is_empty() or w.p.eaten>0)
        for j in 45:w.update(.033)
        tick(.03)
        check("first meal",w.p.eaten==1)
        key(KEY_F)
        for j in 90:w.update(.033)
        tick(.03)
        check("F food",w.p.eaten==2)
        var before=w.camera_yaw
        var center=hud.size*.5
        motion(center);down(true)
        motion(center+Vector2(74,-41),true)
        down(false)
        check("camera drag",absf(before-w.camera_yaw)>.2)
        key(KEY_M)
        tick(.03)
        await snap("map")
        check("keyboard map",page=="map")
        hit_key(panels,"plus")
        check("plus button",panels.zoom>1.2)
        key(KEY_J)
        await snap("guide")
        key(KEY_ESCAPE)
        key(KEY_Q)
        tick(.06)
        check("Sense",w.scanned>5.)
        w.battle=.0
    # Old enough to fit a third pair of legs.
    w.p.level=3
    w.p.stage=2
    w.player.dna=80
    w.refresh_stats()
    w.refresh_goals()
    key(KEY_V)
    await get_tree().process_frame
    check("editor",is_instance_valid(edit))
    if not edit:await shutdown_test();return
    edit.s.t=1.67
    edit.s.stopped=true
    await snap("studio")
    await press_ui("group:Head")
    await press_ui("cranium:flat")
    check("skull switch",edit.w.draft.cranium=="flat")
    await snap("head")
    await press_ui("group:Face")
    await press_ui("vision:four")
    check("four eyes",edit.w.draft.vision=="four")
    await snap("face")
    await press_ui("group:Jaws")
    await press_ui("mouths")
    check("mouths",edit.page=="Traits" and edit.slot=="mouth")
    if edit.page=="Traits":
        edit.bar.scroll_vertical=4*122
        await get_tree().process_frame
        await press_ui("part:shears")
    check("mandibles",edit.w.draft.form.mouth=="shears")
    edit.s.stopped=true;edit.s.clock=.267
    await snap("mouth")
    await press_ui("page:Parts")
    edit.s.show_angle("Side")
    edit.s.stopped=true
    for i in 2:await get_tree().process_frame
    await snap("parts")
    edit.act("category:All")
    await get_tree().process_frame
    var from=find_ui("detail:strider")
    var place=edit.s.global_position+edit.s.mapped(edit.s.actor.r.core)
    var target=from.get_global_rect().get_center()
    print("Drop test ",target," → ",place)
    motion(target);down(true)
    motion(target+Vector2(26.,3.),true)
    motion(place-Vector2(20.,3.),true)
    await get_tree().process_frame
    var grabbed=edit.s.drag_type=="strider"
    motion(place,true)
    print("held ",grabbed," drag_type ",edit.s.drag_type," ",edit.s.hit(place-edit.s.global_position))
    await snap("held")
    check("ghost preview",edit.s.fitting and edit.s.fitting.visible and edit.s.fitting.r.mounts[0].size()==2 and edit.w.ornaments.is_empty())
    down(false)
    await get_tree().process_frame
    print("after drop ",edit.w.ornaments.size()," ",edit.w.price," ",edit.w.draft.form.mouth)
    check("real drag",grabbed and edit.w.ornaments.size()==1 and edit.w.ornaments[0].type=="strider")
    await snap("drop")
    check("purchase price",edit.w.price==Wild.book.parts.shears.price+Wild.book.parts.part_strider.price)
    var current_dna=w.player.dna
    edit.act("apply")
    check("live evolution",not is_instance_valid(edit) and w.player.model.form.mouth=="shears" and w.player.dna==current_dna-Wild.book.parts.shears.price-Wild.book.parts.part_strider.price)
    tick(.06)
    await snap("changed")
    if short_mode:await shutdown_test();return
    key(KEY_ESCAPE)
    await snap("pause")
    hit_key(panels,"options")
    await snap("options")
    hit_key(panels,"option:Sound")
    await snap("music")
    var v=Wild.settings.music
    hit_key(panels,"slider:music")
    check("volume",not is_equal_approx(Wild.settings.music,v))
    key(KEY_ESCAPE)
    check("return to pause",page=="pause")
    key(KEY_ESCAPE)
    key(KEY_P)
    await snap("photo")
    check("photo mode",page=="photo" and view.cam.photo)
    if visual:
        key(KEY_ENTER)
        for i in 5:await get_tree().process_frame
        check("saved PNG",not capturing and FileAccess.file_exists(last_photo_path))
    key(KEY_P)
    check("resume after photo",not page and not view.cam.photo)
    key(KEY_C)
    var den=w.ranges.dens.den0
    w.settle(den.pos)
    w.interact(den)
    tick(.033)
    await snap("den")
    check("nest dialogue",page=="den")
    hit_key(panels,"job")
    check("job",not page and not w.ranges.job.is_empty())
    end_encounter()
    w.p.stage=3;w.p.level=4
    w.refresh_goals()
    w.refresh_stats()
    w.battle=0.
    w.b.rest=.0
    w.b.stun=.0
    key(KEY_K)
    await snap("instincts")
    check("instincts page",page=="instincts")
    hit_key(panels,"choice:gust")
    await snap("call-select")
    hit_key(panels,"learn")
    await snap("call-trained")
    check("active instinct learned",w.instinct_call=="gust")
    key(KEY_ESCAPE)
    tick(.02)
    await snap("calls")
    key(KEY_5)
    tick(.05)
    check("fifth action",w.b.gust>7.7)
    await snap("gust")
    w.settle(w.sites.grove.pos)
    w.interact(w.sites.grove)
    tick(.04)
    await snap("grove")
    hit_key(panels,"challenge:fight")
    check("trial",not w.duet.is_empty())
    for j in 64:w.update(.04)
    tick(.06)
    await snap("duet")
    check("echo",w.duet.get("phase")=="echo")
    if w.duet:
        var keys=w.duet.notes
        for note in keys:key(KEY_1+note)
        check("answer",w.duet.phase=="cheer")
    key(KEY_ESCAPE)
    check("leave trial",not w.duet and not w.trial)
    check("manual save",commit_save(false))
    var restored=Archive.resume(save_slot)
    check("load choice",restored and restored.instinct_call=="gust")
    check("load design",restored and restored.player.model.form.mouth=="shears" and restored.player.model.decorations.size()==1)
    await shutdown_test()

func shutdown_test():
    print("done  ",checks-errors,"/",checks,"  errors=",errors)
    quit_safely(true)

func _enter_tree():
    flight()

