extends "res://tests/gamepad.gd"

func lesson(n:int,follow=false):
    for j in n:
        var v=Vector2.ZERO
        if follow:
            var cam=proving.lens
            var u=proving.sim
            v=u.player.pos.direction_to(Wild.pos(u.dive.target)).rotated(cam.heading)
        tick(.061,v)

func during(label:String):
    await get_tree().process_frame
    if visual:await snap(label)
    else:await get_tree().process_frame

func flight():
    await entered_world
    manual_mode=true
    tick(.033)
    var before=Archive.pack(w).duplicate(true)
    before.erase("date")
    key(KEY_V)
    await get_tree().process_frame
    var editor=edit
    var draft=edit.w
    draft.add("gills",true)
    draft.add("web",true)
    draft.add("lure",false)
    draft.add("flippers",true)
    edit.changed()
    edit.s.show_angle("Side")
    await get_tree().process_frame
    await press_ui("action:Swim")
    edit.s.stopped=true
    edit.s.clock=1.475
    await during("stroke")
    var plan=draft.draft.duplicate(true)
    var cost=draft.price
    var prediction=w.dive.performance(plan,w.rank,w.dive.bonuses(w))
    check("draft readout",edit.swim_text and edit.swim_text.text.contains("%.0f s air"%prediction.air))
    check("four adaptations",prediction.air>=67. and prediction.radius>9. and prediction.scale>1.5 and prediction.pace>=5.)
    print("Expected ",prediction," trial cost ",cost)
    key(KEY_T)
    await during("practice-reef")
    if not proving:
        check("testing",false)
        await shutdown_test()
        return
    var u=proving.sim
    var d=u.dive
    check("swim leads to reef",proving.place==4 and d.active and d.at=="amber" and u.b.swim and d.practice)
    check("on-screen controls",proving.tide and proving.tide.is_visible_in_tree() and proving.sea and proving.sea.hot)
    if not d.active:
        await shutdown_test()
        return
    var piloting=proving.actors.hero
    check("draft rendered",piloting.sculpt.mesh==editor.s.actor.sculpt.mesh and piloting.swimming and proving.sea.scope.w==u)
    check("instructions match",is_equal_approx(d.pace,prediction.pace) and is_equal_approx(d.supply,prediction.air) and is_equal_approx(d.call_radius,prediction.radius))
    var baseline=u.player.owned.duplicate()
    var credit=u.player.dna
    var start=u.player.pos
    lesson(8)
    button_state(JOY_BUTTON_LEFT_SHOULDER,true)
    lesson(14)
    check("LB echo and sound",d.held>.4 and d.sonar<1.13)
    button_state(JOY_BUTTON_LEFT_SHOULDER,false)
    for i in 48:
        if d.action==d.ANSWER:break
        lesson(1,true)
    check("swam",d.action==d.ANSWER and u.player.pos.distance_to(start)>1.)
    await press_btn(JOY_BUTTON_X)
    lesson(3)
    check("answer the shoal",d.bound+d.saved==1)
    for i in 64:
        if d.action==d.CLEAR:break
        lesson(1,true)
    check("practice rescue",d.action==d.CLEAR and d.notice=="Shoal reunited" and d.reward=="Field test complete")
    check("no loot or credit",u.player.owned==baseline and u.player.dna==credit and u.p.reefs==w.p.reefs and u.p.reef_young==w.p.reef_young)
    await during("practice-done")
    key(KEY_R)
    check("same lesson on reset",d.active and d.saved==0 and d.action==d.SEEK and d.at=="amber")
    key(KEY_SPACE)
    lesson(38)
    await during("practice-surface")
    check("dry practice menu",not d.active and not proving.on_dive and not proving.tide and not proving.sea.hot and view.ground.visible)
    for j in 5:
        await press_btn(JOY_BUTTON_RIGHT_STICK)
        check("next with RS "+str(j),proving.place==j)
    check("reenter dive",d.active and proving.on_dive and proving.tide)
    await press_btn(JOY_BUTTON_START)
    await get_tree().process_frame
    check("exit directly",not proving and edit==editor and edit.visible and view.cam.current and view.ground.visible and view.garden.visible)
    check("unapplied",draft.draft==plan and draft.price==cost and not w.dive.active and not w.dive.contact.is_valid())
    var after=Archive.pack(w)
    after.erase("date")
    for key_name in before:
        if before[key_name]!=after[key_name]:print("Changed primary field ",key_name)
    check("original preserved",before==after)
    await shutdown_test()

