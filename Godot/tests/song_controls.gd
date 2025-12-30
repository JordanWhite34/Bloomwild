extends "res://tests/gamepad.gd"
var seen=[]
var stamp=.0
var full=false
var sonata={}
func hold(seconds:float,dir=Vector2.ZERO,controller_mode=false):
    var n=ceili(seconds/.051)
    for i in n:
        w.update(seconds/n,dir,false,false,controller.sense if controller_mode else false)
        handle_events()
        hud.tick(seconds/n)

func stage(tag:String):
    view.move(.033,true)
    hud.tick(.033)
    print(tag,"  ",w.tidebells.id,"  range ",w.tidebells.range_to,"  ",w.tidebells.conversation,"  ",w.dive.depth)
    if visual:await snap(tag)
    else:
        await get_tree().process_frame
        await get_tree().process_frame

func pose(t:float):
    var b=w.tidebells
    var site=b.SONGS.sound
    w.settle(site[1])
    w.started=true
    w.day=.433
    w.player.food=100.
    w.b.safe=400.
    b.start(w,"sound")
    b.clock=t
    b.arc=1.184
    b.position(w,.0,true)
    var y=b.rot[0]
    var toward=Wild.dir(y+1.187)
    var p=Wild.pos(b.adult)+toward*18.734
    w.settle(p)
    w.camera_yaw=Wild.aim(toward)
    w.camera_pitch=.129
    w.player.yaw=w.camera_yaw+PI
    view.cam.manual=116.
    hold(.047)

func trial():
    var b=w.tidebells
    w.dive.breath=1.
    pose(-2.349)
    hold(1.104)
    check("surfacing family",b.present and b.wake>0.)
    await stage("blow")
    if not visual or full:
        key(KEY_M)
        await get_tree().process_frame
        await get_tree().process_frame
        if not panels.layers.reefs:await button("layer:reefs")
        panels.chart_focus=w.player.pos
        panels.zoom=panels.local_zoom(2.1)
        panels.queue_redraw()
        await get_tree().process_frame
        await get_tree().process_frame
        if live("poi:bells_sound"):
            await button("poi:bells_sound")
            check("Deepbell map pin",panels.glance.get("bells")=="sound")
        else:check("Map song marker",false)
        if visual:await snap("songs-map")
        key(KEY_ESCAPE)
        await get_tree().process_frame
    pose(10.319)
    view.move(.021,true)
    button_state(JOY_BUTTON_LEFT_SHOULDER,true)
    hold(.685,Vector2.ZERO,true)
    button_state(JOY_BUTTON_LEFT_SHOULDER,false)
    hold(1.388)
    if not w.dive.active:check("pad dive",false);return
    var delta=Wild.pos(b.adult)-w.player.pos
    w.camera_pitch=-.067
    w.camera_yaw=Wild.aim(-delta)
    await stage("meeting")
    check("family and rig",b.playing and view.deepbells.actors.size()==3 and view.deepbells.visible)
    for j in 60:
        if b.conversation==b.LISTEN:break
        hold(.071)
    hold(.51)
    await stage("listen")
    check("rise first",b.note==1 and b.glow[2]>.0 and b.cursor==1)
    for j in 130:
        if b.conversation==b.ANSWER:break
        hold(.043)
    await stage("repeat")
    await press_btn(JOY_BUTTON_LEFT_SHOULDER)
    check("miss",b.cursor==0 and b.wrong>.0)
    hold(1.52)
    await press_btn(JOY_BUTTON_X)
    check("pad high",b.cursor==1)
    hold(.596)
    await stage("reply")
    hit_key(hud,"sense")
    check("click low",b.conversation==b.CADENCE)
    hold(.934)
    await stage("blessing")
    check("one song",w.p.bells==["sound"] and b.conversation==b.DANCE)
    key(KEY_M)
    await get_tree().process_frame
    await get_tree().process_frame
    check("active family on map",panels.selected_point.get("bells")=="sound" and live("surface"))
    key(KEY_ESCAPE)
    await get_tree().process_frame
    await press_btn(JOY_BUTTON_A)
    hold(2.33)
    check("surface and leave",not w.dive.active and not b.playing)

func invitation():
    var b=w.tidebells
    var e=b.breach
    check("surfacing wakes mother",e.active or e.ask>.0)
    var currency=w.player.dna
    var shots=0
    for j in 67:
        if e.active and e.ring_age<.0 and e.ring_age>=-.32:shots+=1
        hold(.32)
    check("one crest and recovery",shots==1 and e.cooldown==.0 and not e.active)
    var to=Wild.pos(b.adult)+Wild.dir(b.rot[0]+1.21)*22.7
    w.settle(to)
    hold(.11)
    await stage("ocean-call")
    check("a new invitation",e.can_call(w,b))
    var buttons={}
    for row in hud.hits:buttons[row[0]]=row[1]
    var offered=buttons.has("hail") and buttons.has("dive")
    check("separate call and dive actions",offered and not buttons.hail.intersects(buttons.dive))
    if not offered:return
    await press_btn(JOY_BUTTON_DPAD_UP)
    check("pad calls once",e.ask>.0 and not e.can_call(w,b))
    hold(3.33)
    check("second leap",e.active)
    hold(17.)
    w.settle(Wild.pos(b.adult)+Wild.dir(b.rot[0]-1.41)*21.24)
    hold(.12)
    await stage("second-call")
    hit_key(hud,"hail")
    check("mouse calls again",e.ask>.0)
    hold(3.3)
    check("third leap",e.active)
    hold(17.)
    w.settle(Wild.pos(b.adult)+Wild.dir(b.rot[0]+1.54)*19.78)
    hold(.114)
    await stage("second-dive")
    hit_key(hud,"dive")
    check("click to dive instead",w.dive.active and not e.active)
    await press_btn(JOY_BUTTON_A)
    hold(3.12)
    check("resurface without payment",not w.dive.active and w.player.dna==currency)

func borrow():
    key(KEY_V)
    await get_tree().process_frame
    if not edit:check("builder open",false);return
    var e=edit
    e.act("browse_forms")
    e.act("forms:wild")
    e.act("forms:deepbell")
    check("exposed template",e.lineups.selected=="deepbell" and "deepbell" in e.lineups.keys())
    if visual:await snap("deepbell-form")
    e.act("forms:inherit")
    check("body regions",e.modal!="frames")
    e.dismiss()
    e.act("browse_forms")
    e.act("forms:wild")
    e.act("forms:deepbell")
    e.act("forms:apply")
    check("editable deepbell",e.w.draft.foundation=="deepbell" and e.w.draft.decorations.size()==6)
    e.s.show_angle("Side")
    await get_tree().process_frame
    e.act("action:Swim")
    e.s.clock=1.779
    e.s.stopped=true
    await get_tree().process_frame
    if visual:await snap("deepbell-studio")
    check("swimming design",e.s.actor.swimming and e.s.actor.r.creeping)
    var count=w.player.owned.size()
    exit_editor(false,{},"")
    check("cancel is safe",count==w.player.owned.size() and w.player.model.get("foundation")!="deepbell")

func flight():
    await entered_world
    manual_mode=true
    full="--full" in OS.get_cmdline_user_args()
    Wild.settings.hud="Field"
    Wild.settings.hints=true
    tick(.04)
    await trial()
    if w.p.bells and not w.dive.active:await invitation()
    if w.p.bells and not w.dive.active:await borrow()
    await shutdown_test()

