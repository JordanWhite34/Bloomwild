extends "res://tests/rest_stops.gd"

func layout(tag:String):
    await get_tree().process_frame
    if visual:await snap(tag)
    else:await get_tree().process_frame

func interval(seconds:float,dir=Vector2.ZERO):
    var n=ceili(seconds/.061)
    for i in n:
        w.update(seconds/n,dir)
        handle_events()
        hud.tick(seconds/n)

func blueprint():
    key(KEY_V)
    await get_tree().process_frame
    if not edit:
        check("enter anatomy",false)
        return
    for k in ["hold","action:Idle","action:Walk","action:Run","action:Swim","action:Feed","action:Bite","action:Call","test_field"]:
        var node=find_ui(k)
        check("button inside studio  "+k,node and get_viewport().get_visible_rect().encloses(node.get_global_rect()))
    await press_ui("action:Swim")
    edit.s.clock=.648
    edit.s.stopped=true
    await layout("paddle")
    check("stroke preview",edit.s.actor.swimming and not edit.s.actor.glide and edit.s.action=="Swim")
    await press_ui("action:Idle")
    await get_tree().process_frame
    check("dry at rest",not edit.s.actor.swimming and edit.s.actor.wetness<.45 and not edit.s.actor.glide)
    key(KEY_ESCAPE)
    await get_tree().process_frame
    check("close",not edit)

func postgame():
    w.p.stage=6
    w.p.level=6
    w.refresh_goals()
    key(KEY_L)
    await get_tree().process_frame
    await get_tree().process_frame
    var j=-1
    for i in w.journal.size():
        if w.journal[i].kind=="reefs":j=i
    check("late optional goal",j>=.0)
    var id="track:"+str(j)
    for step in w.journal.size():
        if live(id) or not live("down"):break
        await button("down")
    if not live(id):
        check("can select final rescue",false)
        return
    await button(id)
    await layout("shoal-goal")
    var target=w.dive.closest(w,INF,true)
    check("active nursery",page=="map" and w.guide.get("kind")=="reefs" and panels.selected_point.get("reef")==target and live("travel"))
    key(KEY_ESCAPE)

func flight():
    await entered_world
    manual_mode=true
    w.day=.4
    Wild.settings.hud="Field"
    Wild.settings.hints=true
    tick(.03)
    print("Starting near ",w.player.pos,", origin ",w.nest.pos)
    await blueprint()
    if edit:await shutdown_test();return
    key(KEY_M)
    await get_tree().process_frame
    await get_tree().process_frame
    var initially=Wild.settings.ui_scale
    for scale_ui in [.8,1.,1.25]:
        Wild.settings.ui_scale=scale_ui
        panels.queue_redraw()
        await get_tree().process_frame
        await get_tree().process_frame
        for layer in panels.LAYERS:check("reachable layer "+layer,live("layer:"+layer))
        for action in ["locate","mark","travel"]:check("map control "+action,live(action))
    Wild.settings.ui_scale=initially
    panels.queue_redraw()
    await get_tree().process_frame
    await button("layer:reefs")
    await layout("reefs")
    check("map shows reefs",panels.layers.reefs)
    if not live("poi:reef_amber"):await button("plus")
    if not live("poi:reef_amber"):await button("plus")
    if not live("poi:reef_amber"):
        check("find local reef",false)
        print("focus ",panels.chart_focus,"  zoom ",panels.zoom,"  place ",panels.map_coord(w.dive.SITES.amber[1]),"  ",panels.map_box)
        await shutdown_test()
        return
    await button("poi:reef_amber")
    await layout("reef-guide")
    check("focus on reef",panels.glance.get("reef")=="amber" and panels.route.size()>1)
    await button("travel")
    check("start route",not page and not w.route.is_empty())
    var elapsed=.0
    while w.route and elapsed<190. and not page and not w.down:
        interval(.111)
        elapsed+=.111
    interval(.812)
    tick(.03)
    await layout("reef-entry")
    var dist=w.player.pos.distance_to(w.dive.SITES.amber[1])
    print("swam to ",w.player.pos,", distance ",dist,", time ",elapsed,", in water ",w.b.swim,"  hit ",hud.hits.size()," route ",w.route.size())
    check("arrive in deep water",dist<5. and w.b.swim and w.dive.can_enter(w))
    hit_key(hud,"dive")
    interval(1.67)
    check("click to submerge",w.dive.active and w.dive.at=="amber")
    if not w.dive.active:await shutdown_test();return
    tick(.02)
    await get_tree().process_frame
    await get_tree().process_frame
    hit_key(hud,"sense")
    interval(.29)
    check("echo",w.dive.sonar<.61 and w.dive.ringing>.1)
    for i in 120:
        if w.dive.action==w.dive.ANSWER:break
        interval(.053,w.player.pos.direction_to(Wild.pos(w.dive.target)))
    tick(.03)
    await get_tree().process_frame
    await get_tree().process_frame
    hit_key(hud,"use")
    interval(.63)
    check("call school",w.dive.action==w.dive.RETURN)
    for i in 120:
        if w.dive.action==w.dive.CLEAR:break
        interval(.056,w.player.pos.direction_to(Wild.pos(w.dive.shelter)))
    check("reward",w.p.reefs==["amber"] and "part_gills" in w.player.owned)
    tick(.03)
    key(KEY_M)
    await layout("dive-chart")
    check("charted",page=="map" and live("surface") and not live("travel") and panels.glance.get("reef")=="amber")
    await button("surface")
    interval(2.4)
    tick(.02)
    check("back on top",w.b.swim and not w.dive.active and not page)
    await postgame()
    await shutdown_test()

