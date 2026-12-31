extends "res://tests/pilot.gd"
# Lose to an animal, read the fall screen, track it down and check the feats
# page, the quick grid and the pause on a clean hit.
func shot(tag:String):
    if DisplayServer.get_name()=="headless":return
    RenderingServer.render_loop_enabled=true
    for i in 5:await get_tree().process_frame
    await snap(tag)
    RenderingServer.render_loop_enabled=false

func flight():
    await entered_world
    manual_mode=true
    get_window().size=Vector2i(1100,680)
    await get_tree().process_frame
    if DisplayServer.get_name()!="headless":RenderingServer.render_loop_enabled=false
    w.started=true
    w.p.lesson=-1
    w.p.stage=1
    w.p.level=2
    w.player.dna=120
    w.refresh_stats()
    w.refresh_goals()
    w.settle(w.nest.pos+Vector2(60.,20.))
    var foe={}
    for a in w.animals:
        if a.kind=="brist" and a.role=="wild":foe=a;break
    foe.pos=w.player.pos+Vector2(1.6,0.)
    w.b.safe=0.
    w.b.immunity=0.
    w.player.health=1.
    w.damage(30.,"brist",foe.pos)
    handle_events()
    await get_tree().process_frame
    check("fall screen",page=="faint" and w.rescue_note.has("toll") and w.player.dna==90)
    await shot("fell")
    panels.activate("rescue")
    await get_tree().process_frame
    check("awake",not w.down and not page)
    key(KEY_7)
    await get_tree().process_frame
    check("feats page",page=="feats")
    await shot("feats")
    panels.activate("track_rival")
    await get_tree().process_frame
    check("tracking",not page and w.waypoint.get("actor_id")==foe.id)
    open_page("map")
    await get_tree().process_frame
    await shot("map")
    recover_view()
    open_page("help")
    panels.guide_page=2
    panels.queue_redraw()
    await get_tree().process_frame
    await shot("help")
    recover_view()
    open_page("quick")
    await get_tree().process_frame
    await shot("quick")
    panels.activate("quick:feats")
    await get_tree().process_frame
    check("feats from quick access",page=="feats")
    recover_view()
    w.settle(w.nest.pos+Vector2(60.,20.))
    foe.pos=w.player.pos+Wild.dir(view.cam.heading)*-5.+Vector2(1.2,0.)
    foe.mode="idle"
    w.b.safe=9.
    for i in 16:tick(.05)
    check("it remembers",foe.has("greeted"))
    await shot("rival")
    # A clean bite holds the world for a few frames, once.
    hit_pauses=true
    playclock=100.
    impact_ready=0.
    w.strike(foe,3.)
    handle_events()
    check("hit pause",impact>0.)
    var before=w.clock
    tick(.016)
    check("the world holds",w.clock==before)
    for i in 6:tick(.016)
    check("and goes on",w.clock>before and impact<=0.)
    var left=impact_ready
    w.strike(foe,3.)
    handle_events()
    check("pauses never stack",playclock>=left or impact<=0.)
    hit_pauses=false
    enter_editor("Details")
    await get_tree().process_frame
    await shutdown_test()
