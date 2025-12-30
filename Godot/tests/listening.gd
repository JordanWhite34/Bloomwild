extends "res://tests/gamepad.gd"
const Lurking=preload("res://simulation/prowl.gd")

func position_for(a:Dictionary,distance:float):
    var towards=Lurking.drift(w.day,w.days,a.pos)
    w.settle(a.pos+towards*distance)
    w.player.yaw=Wild.aim(-towards)
    w.camera_yaw=w.player.yaw+PI-.27
    w.camera_pitch=.084
    view.cam.manual=22.
    view.move(.04,true)
    a.yaw=w.player.yaw
    a.timer=60.
    a.mode="graze"
    a.scout=10.
    w.started=true
    w.select(a)
    w.context()

func contact()->Dictionary:
    var target={}
    var best=INF
    for a in w.animals:
        if not Lurking.eligible(a) or a.role!="wild" or a.aero:continue
        if w.fauna[a.kind].temper!="gentle" or a.size<.841:continue
        var p=a.pos
        var from=p+Lurking.drift(w.day,w.days,p)*3.79
        if Wild.soil(from)<.62 or Wild.resolve(from,.673,Wild.floor_at(from)+.2).distance_to(from)>.01:continue
        var d=p.length()+6.*absf(Wild.soil(from)-Wild.soil(p))
        for b in w.animals:
            if w.fauna[b.kind].temper=="hunter" and from.distance_squared_to(b.pos)<19.*19.:d+=400.
            if a.id!=b.id and from.distance_squared_to(b.pos)<3.81*3.81:d+=70.
        if d<best:target=a;best=d
    return target

func flight():
    await entered_world
    manual_mode=true
    Wild.settings.hud="Field"
    w.day=.385
    var a=contact()
    check("resident for field recording",not a.is_empty())
    if not a:await shutdown_test();return
    print("Subject ",a.kind," ",a.id," ",a.pos,"  wind ",Lurking.drift(w.day,w.days,a.pos))
    position_for(a,3.79)
    for i in 8:clocks()
    check("quiet at start",not w.prowl.active)
    var level=w.p.stage
    w.p.stage=2
    w.focus=a
    var hints=Wild.settings.hints
    Wild.settings.hints=true
    check("introduce prowl on the first approach",hud.field.next_tip(hud)=="prowl")
    Wild.settings.hints=false
    check("introduction follows tips option",hud.field.next_tip(hud)=="")
    Wild.settings.hints=hints
    w.p.stage=level
    var free=w.player.dna
    var call=w.Calls.trace(w.Calls.animal(w,a))
    button_state(JOY_BUTTON_LEFT_SHOULDER,true)
    check("sense with a press",controller.sense and w.scanned>.0 and not w.prowl.active)
    for i in 27:clocks()
    var quiet=w.prowl
    print("Study ",quiet.subject.get("id")," ",quiet.threat," ",quiet.progress())
    check("hold silently",quiet.active and quiet.weight>.98 and quiet.subject==a and quiet.progress()>0.)
    await photo("listen")
    check("no extraneous action strip",hud.hits.all(func(row):return row[0] not in ["bite","sing","offer","sense","technique"]))
    for i in 95:
        clocks()
        if quiet.phrase:break
    check("creature speaks",quiet.phrase and quiet.phrase.type==call.type and a.has("vocal"))
    check("unearned until voice ends",not w.p.voices.has(a.kind))
    for i in 18:clocks(.025)
    await photo("singer")
    for i in 168:
        clocks()
        if quiet.learned:break
    check("first study pays and persists",quiet.learned==a.id and w.p.voices.get(a.kind)==call and w.player.dna>=free+Lurking.REWARD)
    check("one voice available",w.p.voices.size()==1)
    for i in 14:clocks()
    await photo("remember")
    if quiet.active:
        check("answer ready",quiet.match_call(w,a))
        check("dialogue shortcut is a live button",hud.hits.any(func(row):return row[0]=="sing"))
        Wild.settings.hud="Full"
        clocks()
        await photo("remember-full")
        check("the full HUD can answer too",hud.hits.any(func(row):return row[0]=="sing"))
        Wild.settings.hud="Field"
        await press_btn(JOY_BUTTON_RIGHT_SHOULDER)
        check("shoulder answers",w.duet.get("listening",false) and not quiet.active)
        button_state(JOY_BUTTON_LEFT_SHOULDER,false)
        if w.duet:
            clocks()
            await photo("duet-bonus")
            await press_btn(JOY_BUTTON_B)
    if w.duet:w.leave_song()
    button_state(JOY_BUTTON_LEFT_SHOULDER,false)
    for i in 4:clocks()
    check("release resets",not quiet.active and not controller.sense)
    if not w.down:
        enter_editor()
        check("open the builder",is_instance_valid(edit))
        if is_instance_valid(edit):
            await get_tree().process_frame
            check("learned sample reached studio",edit.wild_calls.has(a.kind) and edit.wild_calls[a.kind].name==w.fauna[a.kind].name)
            edit.act("calls")
            # Audio plays on a real wall clock, even when a single
            # software-rendered frame takes longer than the sample.
            # Test ownership at the actual first tick after input.
            button_state(JOY_BUTTON_Y,true)
            button_state(JOY_BUTTON_Y,false)
            audio_mix.craft(edit,.016)
            check("original survives the first mixer tick",is_same(audio_mix.preview_voice,edit.calls_panel.last_heard) and not audio_mix.preview_channels.is_empty())
            check("listen to it",edit.calls_panel.source and edit.calls_panel.last_heard.type==call.type)
            await photo("wild-call")
            button_state(JOY_BUTTON_RIGHT_SHOULDER,true)
            button_state(JOY_BUTTON_RIGHT_SHOULDER,false)
            audio_mix.craft(edit,.016)
            check("animated voice owns preview",is_same(audio_mix.preview_voice,edit.s.sounding))
            check("adapt it",edit.s.sounding.second==call.second and edit.s.sounding.type==call.type)
            await photo("wild-match")
            await press_btn(JOY_BUTTON_START)
            check("apply once",edit.w.draft.get("call",{}).get("second")==call.second)
            edit.act("undo")
            check("one undo",not edit.w.draft.has("call"))
            edit.leave_editor(false)
    await shutdown_test()
