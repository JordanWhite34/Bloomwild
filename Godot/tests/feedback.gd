extends "res://tests/audio_controls.gd"
# No physical devices in the test harness. Deliver full input down to the
# motor boundary and inspect strength, timing, selection and cancellation.
const Vibe=preload("res://ui/feedback.gd")

func flight():
    await entered_world
    manual_mode=true
    var saved=Wild.settings.duplicate(true)
    Wild.settings.sound=false
    Wild.settings.reduce_motion=false
    Wild.settings.vibration=.75
    audio_mix.apply_settings()
    w.started=true
    var motor=controller.pulse
    w.act("dash")
    tick(.021)
    check("keyboard leaves motor at rest",motor.device<0)
    for j in ceili((w.recovery.dash+.083)/.047):tick(.047)
    await press_btn(JOY_BUTTON_B)
    tick(.043)
    check("local dash",motor.device==pad_id and motor.rank==1 and motor.output.x>motor.output.y)
    var prior=motor.output
    w.sound("ring",1.,.64,w.player.pos)
    tick(.022)
    check("local cues only",motor.output==prior)
    for i in 3:
        for j in 7:tick(.04)
        w.Calls.sing(w,{},i,false,.52)
        tick(.017)
        check("note "+str(i),motor.rank==3 and motor.device==pad_id)
        var p=Vibe.NOTES[i]
        check("motors "+str(i),motor.output.is_equal_approx(Vector3(p.x*.75,p.y*.75,p.z)))
    w.epic.threat=w.player.pos+Vector2(-6.,.0)
    w.epic.impact(w)
    tick(.017)
    check("impact in range",motor.rank==5 and is_equal_approx(motor.output.y,.81*.75))
    var heavy=motor.output
    for j in 8:
        var accepted=motor.accept({"event":"note","key":1},Vector2.ZERO,w.clock,pad_id,.75,false)
        check("protect original strike",not accepted and motor.output==heavy)
    w.b.immunity=.0
    w.b.safe=.0
    w.b.peace=.0
    if w.at_nest():w.settle(w.nest.pos+Vector2.LEFT*7.12)
    w.damage(4.,"rush")
    tick(.017)
    check("injury priority",motor.rank==6 and motor.output.y>motor.output.x)
    await press_btn(JOY_BUTTON_START)
    await get_tree().process_frame
    check("pause",page=="pause" and motor.device==-1 and motor.output==Vector3.ZERO)
    if await move_to("options"):await press_btn(JOY_BUTTON_A)
    await get_tree().process_frame
    if await move_to("option:Sound"):await press_btn(JOY_BUTTON_A)
    await get_tree().process_frame
    if await move_to("slider:vibration"):
        for j in 15:await press_btn(JOY_BUTTON_DPAD_LEFT)
        check("silence at zero",Wild.settings.vibration==.0 and motor.device==-1)
        await press_btn(JOY_BUTTON_DPAD_RIGHT)
        check("muted preview",Wild.settings.vibration>.0 and motor.device==pad_id and motor.output.length()>0.)
        await photo("controller")
    await press_btn(JOY_BUTTON_B)
    await press_btn(JOY_BUTTON_B)
    check("preview ends",not page and motor.device==-1)
    Wild.settings.vibration=.0
    controller.feedback(self,{"event":"shake","force":.78})
    check("off even on shake",motor.device==-1)
    Wild.settings.vibration=1.
    Wild.settings.reduce_motion=true
    controller.feedback(self,{"event":"epic_impact","origin":w.player.pos})
    check("gentle",is_equal_approx(motor.output.y,.405))
    controller.connection(pad_id,false,weakref(self))
    check("disconnect",not controller.live and motor.device==-1 and page=="pause")
    go_back()
    await press_btn(JOY_BUTTON_DPAD_UP)
    controller.feedback(self,{"event":"touchdown","water":false,"fall":10.1})
    var hard=motor.output
    check("solid ground",hard.y>hard.x)
    controller.reset(self)
    check("release",motor.device==-1 and motor.output==Vector3.ZERO)
    controller.feedback(self,{"event":"touchdown","water":true,"fall":10.1})
    check("inactive",motor.output==Vector3.ZERO)
    for e in [{"event":"note","key":-1},{"event":"sound","id":"step"},{"event":"ambient"},{"event":"note","key":3}]:
        check("reject "+str(e),not motor.accept(e,Vector2.ZERO,w.clock,pad_id,.67,false))
    for f in range(13):
        var cue={"event":"touchdown","water":true,"fall":float(f)}
        motor.accept(cue,Vector2.ZERO,w.clock+f,pad_id,1.,false)
        if f<4:check("soft landing "+str(f),motor.output==Vector3.ZERO)
        if f>5:check("splash "+str(f),motor.output.x>motor.output.y and motor.output.z<Vibe.DURATION)
    Wild.settings=saved
    Wild.save_settings()
    audio_mix.apply_settings()
    await shutdown_test()

