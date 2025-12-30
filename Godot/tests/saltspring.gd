extends "res://tests/gamepad.gd"

func swim_for(seconds:float,dir:Vector2=Vector2.ZERO):
    var n=ceili(seconds/.072)
    for i in n:
        w.update(seconds/n,dir)
        handle_events()
        hud.tick(seconds/n)

func place(key:String,offset=.0):
    var site=w.dive.SITES[key]
    var dir=Wild.dir(deg_to_rad(site[2][0].x))
    w.settle(site[1]+dir*offset)
    w.b.safe=180.
    w.player.yaw=Wild.aim(dir)
    w.camera_yaw=w.player.yaw+PI
    w.camera_pitch=.064
    w.started=true
    w.p.reefs=[]
    w.refresh_goals()
    view.cam.manual=38.
    tick(.04)
    view.move(.04,true)

func study(tag:String):
    view.move(.057,true)
    hud.tick(.057)
    print("  water ",snappedf(w.dive.depth,.1)," m   cam ",view.cam.position," → ",view.cam.target," ",w.dive.action)
    await snap("diving-"+tag)
    if not w.dive.active:return
    var a=view.actors.hero
    var rib=a.transform*(a.pose[a.BODY]*a.r.core)
    check("breast floats "+tag,rib.distance_to(w.dive.body)<.317 and rib.y>Wild.soil(w.player.pos)+.64)
    check("visible player "+tag,view.cam.is_position_in_frustum(rib))
    check("underwater lens "+tag,view.water_column.hot and not view.ground.visible and view.cam.position.y<-.017)
    check("no rocks behind lens "+tag,view.cam.position.y>Wild.soil(Wild.pos(view.cam.position))+.096)

func flight():
    await entered_world
    manual_mode=true
    Wild.settings.hud="Field"
    Wild.settings.hints=true
    w.day=.44
    var args=OS.get_cmdline_user_args()
    var look="--light" in args
    place("amber")
    await study("lake")
    if look:w.act("dive")
    else:
        button_state(JOY_BUTTON_LEFT_SHOULDER,true)
        for i in 14:clocks(.044)
        button_state(JOY_BUTTON_LEFT_SHOULDER,false)
        check("controller dive",w.dive.active and not w.prowl.active and w.b.swim)
    if not w.dive.active:await shutdown_test();return
    swim_for(1.61)
    await study("amber")
    var d=w.dive
    for i in 54:
        if d.action==d.ANSWER:break
        swim_for(.097,w.player.pos.direction_to(Wild.pos(d.target)))
    check("find young",w.dive.action==d.ANSWER)
    if not look:await study("near")
    if look:w.act("use")
    else:await press_btn(JOY_BUTTON_X)
    check("call young",d.action==d.RETURN)
    swim_for(.79)
    w.camera_yaw=Wild.aim(w.player.pos-Wild.pos(d.shelter))+.41
    await study("lead")
    for i in 90:
        if d.action==d.CLEAR:break
        swim_for(.091,w.player.pos.direction_to(Wild.pos(d.shelter)))
    check("guide the shoal",d.action==d.CLEAR and "amber" in w.p.reefs)
    if not look:
        await study("reunite")
        key(KEY_M)
        await get_tree().process_frame
        check("map during dive",page=="map")
        key(KEY_ESCAPE)
        key(KEY_SPACE)
    else:w.act("jump")
    swim_for(1.7)
    view.move(.011,true)
    check("rise to surface",not d.active and view.ground.visible and not view.water_column.hot and not w.b.jump)
    place("wall",25.7)
    w.day=.524
    w.act("dive")
    swim_for(2.34)
    await study("wall")
    w.day=.89
    w.camera_yaw+=.41
    w.camera_pitch=-.294
    w.act("sense")
    swim_for(.754)
    await study("dark")
    if not look:
        begin_photo()
        await get_tree().process_frame
        check("photo mode underwater",page=="photo" and view.cam.position.y<.0)
        view.cam.photo_pan(Vector3(.23,.356,.086))
        update_photo()
        await snap("diving-swell")
        key(KEY_ESCAPE)
        await get_tree().process_frame
        check("return from photo",not page and w.dive.active and view.cam.submerged)
        w.press_movement("jump")
        swim_for(2.71)
        await study("back")
        check("free swimming",w.b.swim and not w.dive.active and not w.b.glide)
    await shutdown_test()
