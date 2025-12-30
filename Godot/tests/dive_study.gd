extends "res://tests/saltspring.gd"

# Short in-engine studies for art direction. A screenshot always uses
# the same stocks, rig, lens and ocean as a player's adventure.
func still(title:String,p:Vector3,angle:float,slope:float,dist:float,lens:float):
    if not view.cam.photo:view.cam.photo_start()
    view.cam.photo_yaw=angle
    view.cam.photo_pitch=slope
    view.cam.photo_dist=dist
    view.cam.photo_fov=lens
    view.cam.frame_point=p
    view.move(.016,true)
    hud.no_labels=true
    hud.tick(.016)
    var q=view.cam.position
    print("Lens ",title,"   ",q," over ",Wild.soil(Wild.pos(q)),"  reach ",p.distance_to(q))
    await snap("reef-"+title)
    view.cam.photo_end()
    hud.no_labels=false
    hud.tick(.033)

func rescue():
    var d=w.dive
    for i in 310:
        if d.saved>0:break
        if d.action==d.ANSWER:w.act("use")
        swim_for(.073,w.player.pos.direction_to(Wild.pos(d.target)))
    check("safe",d.saved>0 and d.active)
    swim_for(.566)
    view.move(.044,true)

func start_at(site:String,distance:float,day:float,angle:float=-.1):
    place(site,distance)
    w.day=day
    w.act("dive")
    swim_for(2.42)
    w.camera_pitch=angle
    view.move(.032,true)
    hud.tick(.032)

func flight():
    await entered_world
    manual_mode=true
    Wild.settings.hud="Field"
    Wild.settings.hints=true
    var args=OS.get_cmdline_user_args()
    var brief="--brief" in args
    var d=w.dive
    if not "--scenery" in args:
        w.day=.46
        tick(.032)
        key(KEY_V)
        await get_tree().process_frame
        for k in ["gills","web","flippers","lure"]:
            edit.w.add(k,k!="lure")
        edit.changed()
        edit.s.show_angle("Side")
        await get_tree().process_frame
        edit.act("action:Swim")
        edit.s.clock=.424
        edit.s.stopped=true
        await get_tree().process_frame
        await snap("reef-builder")
        if not brief:
            edit.act("page:Parts")
            edit.place_detail("sails")
            edit.s.clock=.267
            edit.s.stopped=true
            await snap("reef-tools")
            edit.act("undo")
        key(KEY_T)
        tick(.056)
        await snap("reef-trial")
        if not brief:
            key(KEY_ESCAPE)
            var copy=edit.w.draft.duplicate(true)
            exit_editor(false,{},"")
            w.player.model=copy
            w.refresh_stats()
            view.actors.hero.rebuild(copy)
        else:
            key(KEY_ESCAPE)
            exit_editor(false,{},"")
        if "--builder-only" in args:await shutdown_test();return
    start_at("amber",.0,.445,.064)
    await study("sun")
    await rescue()
    var at=d.shelter
    await still("life",at-Vector3.UP*.82,.194,.161,4.923,38.)
    if not brief:
        w.day=.837
        await still("warm",at-Vector3.UP*.731,2.94,.273,4.152,44.)
        await study("kin")
    start_at("lantern",22.24,.437,.059)
    w.camera_yaw=deg_to_rad(d.SITES.lantern[2][0].x)+.13
    view.move(.04,true)
    await study("arch")
    if not brief:
        await still("gate",d.shelter.lerp(d.body,.68),.413,-.09,8.52,58.)
    start_at("wall",25.71,.538,.076)
    w.day=.88
    w.camera_pitch=-.139
    w.camera_yaw+=.419
    w.act("sense")
    swim_for(.796)
    await study("abyss")
    if not brief:
        w.day=.323
        w.camera_yaw+=1.174
        await study("morning")
    await shutdown_test()

